extends "res://game/enemy.gd"
# Every body of 300 kilos: the brute, and the walk, the turns and the blows the brute shares with two of the bosses (ram.gd, hurler.gd).
# The brute gets going slowly, and can't stop or turn at once. Dodge a charge and the brute goes on into the wall, or hangs over the edge, where
# a push sends the brute down. A blow that misses takes the brute along. Once badly hurt the brute goes down on one knee, beats the chest, and from then
# on the brute comes at the player on the knuckles.

const WALKS := {push = 3.4, brake = 3.8, turn = 1.8} # metres a second the brute gains and loses in a second, and radians the brute turns
const RUNS := {push = 5.0, brake = 3.6, turn = 1.5}
const CYCLE := 3.2 # metres that two steps take the brute on the knuckles
const SWING := 0.7 # share of that a foot is in the air
const CRASH := 2.8 # running into a wall faster than this knocks the brute silly
const DAZED := 1.3
const TEETER := 1.5 # seconds the brute hangs over the edge
const MISSED := 0.9 # seconds to find balance after a blow that hits nothing
const HEADLONG := 13.0 # how fast the brute goes after the fist when the player slips past the fist at the last moment
const AHEAD := 0.65 # the brute only hits what's in front of the brute: the cosine of how far to the side the player can be
const KNEEL := 0.6 # the brute's rage: down on one knee, up again, and beating the chest
const RISEN := 0.85
const TANTRUM := 1.9
const LEAP := {crouch = 0.6, air = 0.85, over = 1.5, high = 4.2, reach = 12.0, hurts = 30} # a boss jumps on you
const FLOORED := 1.2 # seconds the brute lies flat before the brute even tries to get up
const GUARD := {time = 1.6, rest = 2.2} # an arm in front of the brute's head, and how long until the next time

var going := Vector3.ZERO # how fast the brute means to go; every step adds and takes some
var wild := 0.0 # 1 when the brute runs on the knuckles
var charging := false
var kneeling := 0.0
var winded := 0.0 # seconds until the brute can breathe again: the player came at the brute's chest, boots first
var teeter := 0.0
var floored := 0.0 # seconds left of lying there, with the legs in the air
var seized := -1 # which part of the brute the claw of the iron coffin has (vise.gd), or none
var seized_at := Vector3.ZERO # and where that claw is
var pull_to := Vector3.ZERO # where the brute is made to stand meanwhile
var over := Vector3.ZERO # which way the edge is
var guard := -9.0 # seconds left of holding an arm up; below 0, seconds since the brute did
var guarding := 0 # with which
var lifting := false # the hurler has full hands
var here_was := Vector3.ZERO
var sag := Arena.Player.Spring.new(130, 12) # the knees give
var swings := [Arena.Player.Spring.new(26, 2.8), Arena.Player.Spring.new(26, 2.8)] # the arms: forwards, and out to the side
var dust := Color.WHITE
# What only the bosses of this weight do (ram.gd, hurler.gd)
var act := "walk" # what the boss is doing, and since when
var t := 0.0
var from_at := Vector3.ZERO # of a jump
var to_at := Vector3.ZERO
var landing: MeshInstance3D
var ending := -1.0 # seconds since the boss died
var headlong := false # the player slipped past the fist at the last moment, so the brute goes after the fist at full weight (sidestep.gd)
var rider: RefCounted # ride.gd, while a player sits on the brute's back
var lugs: RefCounted # brute_haul.gd, while the brute has the player by the leg
var ridden := -1 # the friend who sits there, by number
var shook := -99999 # when the brute last lost a rider, in thousandths of a second
var outline := AnimatableBody3D.new() # what shots meet first, because the brute leans and swings far out of the hull

func _ready() -> void:
	super()
	trunk.stiff = 90
	trunk.damp = 9
	outline.sync_to_physics = false
	outline.collision_layer = 0
	outline.collision_mask = 0
	outline.set_meta("zombie", self)
	outline.set_meta("outline", true)
	var room := CollisionShape3D.new()
	room.shape = BoxShape3D.new()
	room.shape.size = Vector3(1.3, 1.95, 1.6) * size
	room.position.y = room.shape.size.y / 2
	outline.add_child(room)
	add_child(outline)
	dust = Color(arena.Floors.theme(arena.tower_seed, maxi(arena.wave, 1)).ground).lightened(0.3)

func _physics_process(delta: float) -> void:
	if ending >= 0:
		var before := ending
		ending += delta
		if parts:
			falls(delta)
		else:
			last_steps(before, delta)
		return
	if parts and floored > 0 and health > 0:
		lies(delta)
	if act != "walk": # the boss finishes the act first, before going under to come up nearer to the player
		unseen = minf(unseen, LOST - 2 * delta)
	super(delta)
	if reeling > 0 and push.length() > CRASH and is_on_wall(): # the brute was still going
		var into := push
		var out := (get_wall_normal() * Vector3(1, 0, 1)).normalized()
		if out:
			push = push.slide(out)
		charging = rage > 0 or headlong
		bump(into)
	if headlong:
		ploughs()
	set_layers()

# On the knuckles most of the brute's hull is empty, so then only the outline stops shots.
func set_layers() -> void:
	var there := health > 0 and parts.is_empty()
	var layer := Arena.ENEMY if there else 0
	if outline.collision_layer != layer:
		outline.collision_layer = layer
	layer = 0 if wild > 0.5 or rider else Arena.ENEMY # and the rider shoots past the neck
	if there and collision_layer != layer:
		collision_layer = layer
	if ending >= 0: # shots still tear at the dying boss, and go through
		collision_layer = Arena.DEAD if not parts else 0

func shows() -> Array:
	return [int(wild > 0.5), arena.coop.net.me + 1 if rider and not rider.over else 0]

func show_as(a: int, b: int, delta: float) -> void:
	if kind == "brute":
		ridden = b - 1
		if arena.coop.mates.has(ridden):
			arena.coop.mates[ridden].mount = self
	if chief:
		chief.step(delta)
	wild = a
	set_layers()

# The boss has decided, and won't stop (ram.gd).
func rams() -> bool:
	return false

# Crates don't stop the brute.
func breaks_through() -> bool:
	return rage > TANTRUM or headlong

func heavy(what: String) -> float:
	return lerpf(WALKS[what], RUNS[what], wild)

# --- Where the brute goes ---

# Straight at the player when nothing is in between. The brute looks where the brute walks, not at the player round a corner.
func find_way(target: Vector3) -> void:
	super(target)
	if sees and not crawling and is_open(target):
		route.clear()

func is_open(target: Vector3) -> bool:
	var aside := (target - position).cross(Vector3.UP).normalized() * 0.5
	for side: float in [-1, 0, 1]: # a post fits between two rays
		var from := position + aside * side + Vector3.UP * 0.7
		var to := target + aside * side + Vector3.UP * 0.7
		if arena.rig and not arena.rig.is_even(position + aside * side, target + aside * side): # the rays go over a shaft, and off a walkway
			return false
		var hit: Dictionary = arena.ray(from, to, Arena.SOLID | Arena.FENCE)
		for k in 6: # the brute may go through crates
			if hit and breaks_through() and crate_at(hit.position - hit.normal * 0.1):
				from = hit.position - hit.normal * 0.1
				hit = arena.ray(from, to, Arena.SOLID | Arena.FENCE)
		if hit:
			return false
	return true

func crate_at(at: Vector3) -> bool:
	return arena.map.get(arena.cell_of(at)) == "c"

func face(way: Vector3, delta: float) -> void:
	if crawling:
		super(way, delta)
		return
	off = angle_difference(rotation.y, atan2(-way.x, -way.z))
	var most := heavy("turn") * (0.35 if strike < wind_up + STRIKE else 1.0) * (1.0 if going.length() > 2.5 or wild < 0.5 else 1.6)
	turning = move_toward(turning, clampf(off * 4, -most, most), 8 * delta)
	rotation.y += turning * delta

func drive(want: Vector3, delta: float) -> void:
	if crawling:
		super(want, delta)
		return
	charging = (rage > TANTRUM and route.is_empty() and sees or rams()) and going.length() > CRASH
	want *= clampf(0.3 + 0.7 * want.normalized().dot(-basis.z), 0.05, 1) # the brute can't walk sideways
	if strike < wind_up + STRIKE:
		want *= 0.1 if not charging else 1.0 # plants both feet, or runs into the blow
	going = going.move_toward(want, (heavy("push") if want.length() > going.length() else heavy("brake")) * delta)
	if arena.rig and not charging:
		going = arena.rig.keeps_on(self, going)
	var was := going
	velocity = Vector3(0, velocity.y - 18 * delta, 0) + going * surge()
	move_and_slide()
	if is_on_wall():
		bump(was)
	carry_off()
	shoulder()

# Falls forward onto each step, and nearly stops as the leg takes the weight.
func surge() -> float:
	return lerpf((0.5 + cos(gait - 0.2) ** 2) / 0.866, 1.0, 1.0 if charging else wild)

# Into something solid.
func bump(was: Vector3) -> void:
	var out := (get_wall_normal() * Vector3(1, 0, 1)).normalized()
	if not out: # in the middle of something solid the engine names no way out
		return
	var hard := -was.dot(out)
	var solid := position - out * 0.8
	if breaks_through() and hard > 0.3 and crate_at(solid):
		arena.smash(arena.cell_of(solid), -out)
		going = was * 0.75
		if headlong and reeling > 0:
			push = was * 0.85
		trunk.speed += Vector3(-5, 0, randf_range(-3, 3))
		arena.player.shake = maxf(arena.player.shake, 1.1 * clampf(1.3 - position.distance_to(arena.player.position) / 10, 0, 1))
		return
	going = going.slide(out)
	if hard < (1.5 if wild > 0.5 else 2.4):
		return
	var at := position - out * 0.5 * size
	arena.player.shake = maxf(arena.player.shake, 1.2 * clampf(1.3 - position.distance_to(arena.player.position) / 10, 0, 1))
	trunk.speed += Vector3(-6, 0, randf_range(-4, 4))
	for arm in swings:
		arm.speed.x += 7
	if not charging or hard < CRASH: # only a shoulder
		arena.play("shoulder", at, 0.84)
		puff(at + Vector3.UP * 1.2, 0.7)
		return
	attack = maxf(attack, 1.0)
	strike = 9.0
	charging = false
	going = Vector3.ZERO
	if not boss and arena.map.get(arena.cell_of(position - out), " ") == " ":
		teeter = TEETER
		over = -out
		reeling = 0
		arena.play("teeter", at)
		return
	arena.play("wreck", at)
	arena.holes.shot(position - out * 1.05 + Vector3.UP * 1.3 * size, 0.85, -out) # and leaves a dent in the wall
	for high: float in [0.4, 1.3, 2.0]:
		puff(at + Vector3.UP * high, 1.6)
	var chips: Arena.Bits.Burst = arena.burst(at + Vector3.UP * 1.3, dust.darkened(0.2), 40, 0.11)
	chips.direction = out + Vector3.UP * 0.5
	chips.spread = 65
	chips.fastest = 7
	chips.life = 1.0
	struck_wall(at, out)

func struck_wall(_at: Vector3, out: Vector3) -> void:
	stumble(out * 3.0, DAZED)

func stumble(way: Vector3, secs: float) -> void:
	push = way
	reeling = secs
	strike = 9.0
	going = Vector3.ZERO
	turning = 0

# The brute never walks through the player. The blow is what hurts; carry_off only carries the player along. The iron coffin stands like a wall.
func carry_off() -> void:
	var me = arena.player
	var to: Vector3 = (me.position - position) * Vector3(1, 0, 1)
	var into := going.dot(to.normalized())
	if to.length() > 0.95 * size + (0.55 if me.suit else 0.0) or into <= 0 or absf(me.position.y - position.y) > 2:
		return
	going -= to.normalized() * into
	if me.suit:
		if into > CRASH and me.suit.worn():
			me.suit.clang(self, to.normalized(), into * 1.6)
			me.velocity += to.normalized() * into * 0.7
			stumble(to.normalized() * -3.0, DAZED)
		return
	if into < CRASH or me.dodged < me.DODGE.safe:
		return
	me.velocity += to.normalized() * into * 1.6 + Vector3.UP * 2.2
	me.shake = maxf(me.shake, 1.2)
	trunk.speed.x -= 4
	arena.play("ram")

# Every enemy in the brute's way.
func shoulder() -> void:
	if going.length() < 0.8 or Engine.get_physics_frames() % 5:
		return
	var way := going.normalized()
	for e in arena.near(position + way * 0.7 * size, 1.25 * size):
		if e == self or e.slams or e.boss or e.rising > 0 or e.parts or e.upset or e.volts or e.reeling > 0 or e.getting_up > 0 or e.frozen > 0:
			continue
		var side := 1.0 if (e.position - position).dot(basis.x) > 0 else -1.0
		var wilds: bool = rage > 0 or charging # then the brute doesn't care where the shoved enemies go
		if not wilds and Brink.edge(e, way * 0.4 + basis.x * side): # to the side that has some roof left
			side = -side
		trunk.speed.y += side * 4
		swings[int(side > 0)].speed += Vector3(9, 0, side * 3)
		arena.play("shoulder", e.position)
		var off_to := (way + basis.x * side * 0.8).normalized()
		if (wild > 0.5 or charging) and going.length() > CRASH and [2.5, 5.0].all(func(far: float) -> bool: return arena.map.get(arena.cell_of(e.position + off_to * far), " ") != " "): # not off the roof, pushing enemies off is the player's job
			e.launch(off_to, 8)
			return # one at a time: a body that goes limp is a lot of work
		elif wilds or not Brink.edge(e, way * 0.4 + basis.x * side):
			e.stagger(way * 0.4 + basis.x * side, 6)

# Hanging over the edge, any push is enough.
func launch(dir: Vector3, power: float) -> void:
	if teeter <= 0 or boss:
		super(dir, power)
		return
	teeter = 0
	super(over, 20)
	var chest_high := position + Vector3.UP * 0.9
	var walled: bool = not arena.ray(chest_high, chest_high + over * 1.8, Arena.WORLD).is_empty()
	toss = over * (6.5 if walled else 3.5) # over the parapet, or down a gap and not across the gap
	shove(toss + Vector3.UP * (6.8 if walled else 3.0))
	Ragdoll.slips_through(self, 0.35) # the brute is leaning into the parapet, which would hold the brute back

# Four tons with jets came at the brute: the brute's feet leave the floor and the brute comes down flat on the back (mech.gd). Enemies behind the brute fall too.
func bowled(way: Vector3) -> void:
	if teeter > 0 or boss:
		launch(way, 20)
		return
	way = (way * Vector3(1, 0, 1)).normalized()
	unearth()
	limp()
	Ragdoll.end_flight(self)
	held = 0
	soft = false
	toss_time = 0
	resting = 0
	thrown = health > 0
	met = [self]
	bowls = 0.8
	floored = FLOORED
	charging = false
	kneeling = 0
	going = Vector3.ZERO
	shove(way * 4.2 + Vector3.UP * 2.8)
	var over := Vector3.UP.cross(way) * 4.4 # the brute's head goes first
	for b in parts:
		b.angular_velocity = over
		b.linear_velocity += over.cross(b.position - parts[0].position)
	arena.play("brute_cut", position)

# On the back like a beetle: arms and legs beat the air, and the chest heaves.
func lies(delta: float) -> void:
	if resting <= 0:
		return
	if floored == FLOORED: # the chest empties as the weight settles on the brute's back
		arena.play("brute_flat", parts[0].position)
	floored -= delta
	if Engine.get_physics_frames() % 11 == 0:
		var b: RigidBody3D = parts[randi_range(1, parts.size() - 1)]
		b.apply_central_impulse((Vector3.UP * randf_range(1.5, 3.2) + random_direction()) * b.mass)
		if randf() < 0.25:
			arena.play("brute_empty", position + Vector3.UP * 0.4, throat * 1.52)
	resting = minf(resting, 0.3)

func stagger(way: Vector3, power: float) -> void:
	if teeter > 0:
		launch(way, power)
		return
	super(way, power)
	if reeling > 0:
		push *= 0.5
		going = Vector3.ZERO

# Down on a knee for two seconds, with no air left. The knee doesn't make the brute any wilder.
func buckles() -> void:
	if kind == "brute" and not crawling and health > 0 and not parts:
		winded = 2.4
		strike = 9.0
		attack = maxf(attack, 2.6)
		guard = 0

func hurt(amount: int, head := false) -> void:
	super(amount if not rider or not head else int(amount * rider.SKULL), head)
	if head and health > 0 and kind == "brute" and rage <= 0 and guard < -GUARD.rest and not crawling:
		guarding = 1 if armless(3) else randi() % 2 if not armless(5) else 0
		guard = GUARD.time

# --- The brute's rage ---

# With an arm or the head in that claw: the brute pulls back, and hammers on the steel.
func pulls(delta: float) -> void:
	strike = 9.0
	attack = maxf(attack, 1.2)
	guard = 0
	kneeling = 0
	face(arena.player.position - position, delta * 3)
	var to := (pull_to - position) * Vector3(1, 0, 1)
	going = going.move_toward((to * 5).limit_length(4), 30 * delta)
	velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
	move_and_slide()
	if Engine.get_physics_frames() % 17 == 0:
		trunk.speed += Vector3(randf_range(2, 6), randf_range(-6, 6), randf_range(-4, 4))
	stride += going.length() * delta * 1.2 + delta
	walk()

# Not at what's beside or behind the brute.
func fights() -> bool:
	return super() and (crawling or absf(off) < 1.0)

func reach_out() -> float:
	return super() + (going.length() * wind_up * 0.4 if charging else 0.0)

# Whether the brute is too busy to do anything else: hanging over the edge, or down on one knee and then beating the chest.
func temper(delta: float) -> bool:
	guard -= delta
	if kind != "brute" or crawling:
		return false
	if seized >= 0:
		pulls(delta)
		return true
	if teeter > 0:
		teeter -= delta
		velocity = Vector3(0, velocity.y - 18 * delta, 0)
		move_and_slide()
		walk()
		if teeter <= 0:
			stumble(-over * 2.2, 0.8)
		return true
	if winded > 0:
		winded -= delta
		var was := kneeling
		kneeling = move_toward(kneeling, float(winded > 0.45), delta * (7 if winded > 0.45 else 3))
		if was < 0.9 and kneeling >= 0.9:
			arena.play("heavy_knee", position)
			puff(position, 1.4)
			sag.speed.y -= 1.5
		going = going.move_toward(Vector3.ZERO, 8 * delta)
		velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
		move_and_slide()
		stride += delta
		walk()
		return true
	var before := rage
	if rage <= 0:
		kneeling = 0
		if health > max_health * BRUTE.rage and not armless(3) and not armless(5):
			return false
		skin.emission_energy_multiplier = 0
		wind_up = BRUTE.wind_up * 0.65
		strike = 9.0
		guard = 0
		usual_eyes()
	rage += delta
	if rage > TANTRUM:
		return false
	kneeling = move_toward(kneeling, float(rage < KNEEL), delta * (6 if rage < KNEEL else 5))
	going = going.move_toward(Vector3.ZERO, 6 * delta)
	velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
	move_and_slide()
	if before < 0.17 and rage >= 0.17: # the knee comes down
		arena.play("kneel", position, 0.78)
		puff(position, 1.4)
		sag.speed.y -= 1.5
	if before < KNEEL and rage >= KNEEL:
		arena.play("defiance", position, 1.0 if boss else 1.17)
	stride += delta
	walk()
	if rage < RISEN:
		return true
	for k in 2: # one fist, then the other
		var side := 1.0 if k else -1.0
		var beat := (rage - RISEN) * 19 + k * PI
		var hit := maxf(sin(beat), 0)
		turn(3 + k * 2, 0.9, 0, side * lerpf(1.0, -0.1, hit), 0.5)
		turn(8 + k * 2, 1.9, 0, 0, 0.5)
		if not armless(3 + k * 2) and hit > 0.97 and sin(beat - delta * 19) <= 0.97:
			arena.play("pound", position, 0.89 if k else 1.04)
			trunk.speed += Vector3(1.6, side * -2.5, 0)
	return true

# A blow that shakes the floor and sends the player flying, if the player is still there. If not, the brute goes after the brute's own fist.
func slam(dist: float) -> void:
	var me = arena.player
	if arena.coop and lives_here(): # the blow shakes the floor for everybody, and hits every player who stands there
		arena.coop.net.tell("slam", [tag, blow])
	var ahead := position - basis.z * 1.3
	var strong := strength()
	arena.play("fists" if blow == 2 else "slam", ahead)
	puff(ahead, 1.8)
	if blow == 2:
		arena.dig(ahead, 0.7)
	me.shake = maxf(me.shake, 1.1 * clampf(1.3 - dist / 7, 0, 1))
	rattle(ahead, 3.5, 1.6)
	if dist > MELEE_RANGE * size * 1.2 or absf(me.position.y - position.y) > 2 or (position - me.position).normalized().dot(basis.z) < (0.2 if boss else AHEAD) \
			or me.dodged < me.DODGE.safe: # stepped aside
		if not boss:
			stumble(going - basis.z * (3.0 if not headlong else HEADLONG), MISSED if not headlong else MISSED * 1.5)
		return
	going = Vector3.ZERO # the hit stopped the brute
	me.hurt(maxi(int(damage * strong), 1), position)
	me.velocity += ((me.position - position) * Vector3(1, 0, 1)).normalized() * 10 * strong + Vector3.UP * 3.6

# After the brute's own fist, over every enemy who stands there. Enemies in the way get what was meant for the player.
func ploughs() -> void:
	if strike < wind_up + STRIKE and reeling <= 0: # the fist is still coming down
		return
	if reeling <= 0 or push.length() < 1.2 or parts or teeter > 0:
		headlong = false
		return
	var way := push.normalized()
	for e in arena.near(position + way * 0.8 * size, 1.25 * size):
		if e == self or e.boss or e.slams or e.rising > 0 or e.thrown and e.parts:
			continue
		trunk.speed.x -= 4
		arena.play("brute_through", e.position)
		arena.spray(e.middle(), (way + Vector3.UP * 0.6).normalized(), 2.6)
		if e.pieces.size() >= 11:
			e.wound(0, Vector3(0, 0, -0.12), 160)
		e.hurt(e.max_health)
		if e.health > 0 and not e.parts:
			arena.later.push_front([e.get_instance_id(), "launch", [way + basis.x * randf_range(-0.4, 0.4), 13]])
		elif e.parts:
			e.shove(way * 10 + Vector3.UP * 5)
		return # one a step

# --- How the brute moves ---

func shamble(moved: float) -> void:
	if crawling:
		super(moved)
		return
	stride += maxf(moved * TAU / (lerpf(two_steps(), lerpf(1.6, CYCLE, clampf(going.length() / 4, 0, 1)), wild)), absf(turning) * 0.05)
	jolt = jolt.lerp(Vector3.ZERO, 0.1)
	walk()

func strays(k: int) -> bool:
	return spots[k].distance_to(position + basis.x * (k * 2 - 1) * 0.23 * size) > 0.34 * size

func on_knuckles() -> bool:
	return rider.gallops() if rider else rage > TANTRUM and not lugs

# As in enemy.gd, with far more weight in the walk.
func walk() -> void:
	close = true
	var delta := keep_step(5.5, 9.0)
	var here := basis.inverse() * Vector3(velocity.x, 0, velocity.z)
	var gained := ((here - here_was) / delta).limit_length(25)
	here_was = here
	var reel := clampf(reeling * 2.2, 0, 1)
	var armed := not (armless(3) and armless(5))
	wild = move_toward(wild, float(on_knuckles() and armed and strike > wind_up + STRIKE and reeling <= 0 and teeter <= 0), delta * 4.5)

	var phi := gait / TAU
	var go := clampf(flow.length() / 1.3, 0.25, 1)
	var s := sin(gait)
	var onto := cos(gait + 0.55) # the leg that carries the brute: 1 right, -1 left
	var swing := lerpf(airy(), SWING, wild)
	var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var into := body.global_transform.affine_inverse()
	for k in 2:
		var side := k * 2 - 1.0
		var at := tread(k, phi + lerpf(swing / 2 + k * 0.5, 0.2 + k * 0.92, wild), swing, Vector3(side * 0.23, 0, lerpf(0.0, 0.3, wild)), lerpf(0.42, 0.5, wild), lerpf(0.17, 0.24, wild))
		ankles[k] = on_sole(k, into * at)
	if kneeling > 0:
		ankles[0] = ankles[0].lerp(Vector3(-0.2, 0.1, 0.44), smoothstep(0, 1, kneeling))
		ankles[1] = ankles[1].lerp(Vector3(0.26, 0, -0.26), smoothstep(0, 1, kneeling))

	# Where the hips and the chest want to be.
	var breath := sin(clock * 2.1)
	var seat := Vector3(onto * 0.11 * go, 0.69 - 0.025 * go + breath * 0.006, 0.05 * go).lerp(Vector3(0, 0.5 + 0.06 * cos(TAU * (phi - 0.2)), 0.32), wild)
	var lean := Vector3(-0.2 - hunch * 0.35 - 0.12 * go + breath * 0.025, s * 0.3 * go + clampf(off, -0.8, 0.8) * 0.35, -onto * 0.17 * go).lerp(Vector3(-1.28 + 0.18 * cos(TAU * (phi - 0.75)), clampf(off, -0.5, 0.5) * 0.4, -turning * 0.12), wild)
	if not armed and rage > TANTRUM:
		lean.x -= 0.5
	if kneeling > 0:
		seat = seat.lerp(Vector3(-0.03, 0.37, 0.05), kneeling)
		lean = lean.lerp(Vector3(-0.75 + breath * 0.05, 0.25, 0.12), kneeling)
	elif rage > 0 and rage < TANTRUM: # chest out
		lean = Vector3(0.3, 0, 0)
	var bent := bearing(seat, lean, go)
	seat = bent[0]
	lean = bent[1]
	if guard > 0 and wild < 0.5: # the shoulder of the guarding arm comes forwards, and the head goes behind the arm
		lean += Vector3(-0.15, (guarding * 2 - 1) * 0.6, 0)
	for k in 2: # a leg that was hit
		give[k] = maxf(give[k] - delta * 1.6, 0)
		seat.y -= 0.18 * give[k]
		lean.z += (1 - k * 2) * 0.3 * give[k]
	if reeling > 0:
		var tip := basis.inverse() * push.normalized()
		var dizzy := sin(clock * 9) * 0.12 * reel
		lean += Vector3(tip.z * (0.55 if tip.z > 0 else 0.75) * reel, dizzy, -tip.x * 0.4 * reel + dizzy)
		seat.y -= 0.1 * reel
	if teeter > 0:
		var t := 1 - teeter / TEETER
		lean = Vector3(-1.1 + sin(clock * 8) * 0.2 - 0.1 * t, sin(clock * 6) * 0.25, sin(clock * 5) * 0.2)
		seat += Vector3(sin(clock * 7) * 0.06, 0.03, -0.27)
	var hits := strike < wind_up + STRIKE
	if hits:
		lean = heave(lean)
		seat += Vector3(0, -0.17, -0.06) * down() + Vector3(0, -0.03, 0.09) * smoothstep(0, wind_up * 0.6, strike) * (1 - down())

	trunk.stiff = lerpf(90, 420, wild)
	trunk.damp = lerpf(9, 32, wild)
	if hits and down() > 0: # thrown into the blow
		trunk.at = trunk.at.lerp(lean, 0.45)
		trunk.speed = Vector3.ZERO
	trunk.step(lean, delta)
	sag.step(Vector3.ZERO, delta)
	seat.y += clampf(sag.at.y, -0.16, 0.04)
	for k in 2: # no higher than a planted leg is long
		var far := Vector2(ankles[k].x - (k * 2 - 1) * 0.16 - seat.x, ankles[k].z - seat.z)
		seat.y = minf(seat.y, ankles[k].y + 0.05 + sqrt(maxf(0.4 - far.length_squared(), 0.03)))
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(seat, 0.5)
	var chest := Quaternion.from_euler(trunk.at + jolt * 0.6)
	var hips := Quaternion.from_euler(Vector3(trunk.at.x * lerpf(0.3, 0.55, wild), -s * 0.18 * go * (1 - wild), trunk.at.z * 0.3 + cos(gait) * 0.07 * go * (1 - wild)))
	pelvis.quaternion = pelvis.quaternion.slerp(hips, 0.6)
	for k in 2:
		reach(2 + k * 2, ankles[k], Vector3((k * 2 - 1) * 0.4, 0, -1), firm)
	firm = minf(firm + 0.07, 1)
	if lifting:
		return
	bring(0, pelvis.quaternion.inverse() * chest, 0.6)
	var sight := Quaternion.from_euler(Vector3(minf(trunk.at.x * 0.25, 0) - kneeling * 0.5 + (0.45 if rage > KNEEL and rage < TANTRUM else 0.0), clampf(off, -1.1, 1.1) + sin(clock * 0.7) * 0.1 * (1 - go), tilt * 0.5 + trunk.at.z * 0.4 - (guarding * 2 - 1) * 0.35 * float(guard > 0)))
	bring(1, chest.inverse() * sight, 0.2)

	for k in 2:
		carry_arm(k, chest, s * go, gained, delta, into, phi)

# How a boss holds hips and chest, whatever the boss is doing.
func bearing(seat: Vector3, lean: Vector3, _go: float) -> Array:
	return rider.bears(seat, lean) if rider else lugs.bears(seat, lean) if lugs else [seat, lean]

# And whether the boss has a use for this arm.
func uses_arm(k: int, _chest: Quaternion, into: Transform3D) -> bool:
	if rider:
		return rider.reaches(k, into)
	if lugs:
		return lugs.reaches(k, into)
	if seized < 0:
		return false
	var side := k * 2 - 1.0
	var held_there := seized == 8 + k * 2
	if seized == 1 and k == 1: # or the player wouldn't see the brute's face
		return false
	var beat := absf(sin(clock * 7 + k)) * 0.35
	reach(3 + k * 2, into * seized_at + (Vector3.ZERO if held_there else Vector3(side * 0.3, 0.1 + beat, 0.1)), Vector3(side, 0.4, 0.3), 0.6 if held_there else 0.35)
	return true

# Dead weight on a rope, unless the brute uses the arm.
func carry_arm(k: int, chest: Quaternion, s: float, gained: Vector3, delta: float, into: Transform3D, phi: float) -> void:
	var side := k * 2 - 1.0
	var i := 3 + k * 2
	var arm: Object = swings[k]
	arm.speed += Vector3(gained.z * 0.75, 0, gained.x * 0.5) * delta
	arm.step(Vector3(side * s * 0.42 - 0.08, 0, side * 0.3), delta)
	arm.at = arm.at.clamp(Vector3(-1.5, 0, -0.9), Vector3(1.9, 0, 0.9))
	if uses_arm(k, chest, into):
		return
	if strike < wind_up + STRIKE and (blow == 2 or blow == k):
		strike_with(k, chest)
	elif wild > 0.4 and not (rage > 0 and rage < TANTRUM):
		var at := into * tread(2 + k, phi + 0.68 - k * 0.09, 0.68, Vector3(side * 0.4, 0, -0.3), 0.5, 0.3)
		reach(i, at + Vector3.UP * 0.13, Vector3(side * 0.9, 0.2, 0.7), 0.7)
	elif teeter > 0: # round and round
		bring(i, chest.inverse() * Quaternion.from_euler(Vector3(clock * 13 + k * 2.2, 0, side * 0.7)), 0.6)
		turn(i + LOWER, 0.2, 0, 0, 0.4)
	elif guard > 0 and k == guarding:
		reach(i, in_body(pieces[1].node).origin + Vector3(-side * 0.1, 0.24, -0.34), Vector3(side, -0.8, -0.3), 0.3)
	elif kneeling > 0.3 and k == 0: # the arm props the brute up
		reach(i, Vector3(-0.34, 0.13, -0.5), Vector3(-1, 0.3, 0.5), 0.35)
	else:
		hang(k, chest, arm)

func hang(k: int, chest: Quaternion, arm: Object) -> void:
	bring(3 + k * 2, chest.inverse() * Quaternion.from_euler(Vector3(arm.at.x, 0, arm.at.z)), 0.45)
	turn(8 + k * 2, clampf(0.4 - arm.speed.x * 0.09, 0.06, 1.3), 0, 0, 0.3)

# --- Blows: the fist drags back and goes up, hangs there, and brings everything down with the fist ---

func down() -> float: # 0 while the fist draws back, 1 when the fist is on the floor
	var t := clampf((strike - wind_up + 0.12) / 0.18, 0, 1)
	return t * t

func heave(lean: Vector3) -> Vector3:
	if strike < 0.03 and blow != 2 and armless(3 + blow * 2): # not with a stump
		blow = 1 - blow
	var twist := 0.0 if blow == 2 else 0.75 if blow else -0.75 # the side the brute hits with goes back, then all the way round
	var back := smoothstep(0, wind_up * 0.8, strike)
	var up := smoothstep(wind_up + 0.32, wind_up + STRIKE, strike) # the brute hauls the body up again
	return lean.lerp(Vector3(0.36, -twist, twist * 0.25), back).lerp(Vector3(-1.12, twist * 0.8, 0), down()).lerp(lean, up * 0.8)

func strike_with(k: int, chest: Quaternion) -> void:
	var side := k * 2 - 1.0
	var i := 3 + k * 2
	if down() > 0:
		reach(i, Vector3(side * (0.2 if blow == 2 else 0.02), 0.13, -0.95), Vector3(side, 0.5, 0.2), 0.35 + down() * 0.5)
		return
	var t := smoothstep(0, wind_up * 0.85, strike)
	var round := lerpf(0.1, 2.9, t) if blow == 2 else lerpf(0.0, -3.3, t) # both to the front, one behind the brute's back and over the top
	bring(i, chest.inverse() * Quaternion.from_euler(Vector3(round, 0, side * lerpf(0.3, 0.12, t))), 0.35)
	turn(i + LOWER, 0.25 + 0.7 * t, 0, 0, 0.25)

# --- What the brute does to the floor ---

func foot_down(n: int) -> void:
	var hard := lerpf(clampf(0.5 + flow.length() * 0.4, 0.5, 1.1), 1.4, wild)
	var side := n % 2 * 2 - 1.0
	sag.speed.y -= 1.7 * hard * (1 - wild * 0.7)
	trunk.speed += Vector3(-1.3, 0, side * 0.7) * hard
	for arm in swings:
		arm.speed += Vector3(0.9, 0, 0) * hard
	var far := position.distance_to(arena.player.position)
	if rising > 0 or far > 14 or is_limb_gone(n):
		return
	if n % 2 == 0 or n < 2 and wild < 0.5: # on the knuckles two limbs come down almost at once
		arena.play("knuckle" if n > 1 else "tread" if boss else "stomp", spots[n], 0.94 if boss else 1.0, minf(hard - 1, 0) * 8)
	arena.player.shake = maxf(arena.player.shake, 0.72 * hard * clampf(1.15 - far / 12, 0, 1) * (1.0 if not rider else 0.45))
	puff(spots[n], hard)
	rattle(spots[n], 2.4, hard)

func is_limb_gone(n: int) -> bool:
	return n > 1 and armless(3 + (n - 2) * 2)

func puff(at: Vector3, much: float) -> void:
	var p: Arena.Bits.Burst = arena.burst(at + Vector3.UP * 0.08, dust, int(16 * much), 0.13)
	p.direction = Vector3.UP
	p.spread = 88
	p.slowest = 0.7
	p.fastest = 2.6 * much
	p.damping = 3.0
	p.gravity = -0.6
	p.smallest = 0.4
	p.life = 0.8
	p.shrinks = true
	var grit: Arena.Bits.Burst = arena.burst(at + Vector3.UP * 0.05, dust.darkened(0.35), int(7 * much), 0.06)
	grit.direction = Vector3.UP
	grit.spread = 50
	grit.slowest = 1.2
	grit.fastest = 3.4 * much

# The brute's own body, when the body falls.
func drops(at: Vector3) -> void:
	puff(at, 2.5)
	rattle(at, 4, 1.5)
	arena.player.shake = maxf(arena.player.shake, 1.0 * clampf(1.2 - at.distance_to(arena.player.position) / 12, 0, 1))

# Whatever lies about jumps.
func rattle(at: Vector3, reach_of: float, hard: float) -> void:
	for g: RigidBody3D in get_tree().get_nodes_in_group("gibs"):
		if g.position.distance_to(at) < reach_of:
			g.apply_impulse(Vector3(randfn(0, 0.3), randf_range(0.8, 1.7), randfn(0, 0.3)) * hard * g.mass, Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)))
	for e in arena.near(at, reach_of, "bodies"):
		for b: RigidBody3D in e.parts:
			b.apply_central_impulse(Vector3.UP * randf_range(0.3, 1.0) * hard * b.mass)

# --- What bosses of this weight share ---

func calm() -> bool:
	return act == "walk" and winded <= 0 and seized < 0 and super()

func taken_over() -> void:
	act = "walk"
	ridden = -1
	if boss:
		collision_mask = Arena.WORLD | Arena.FENCE
		chief.open = 1.0

func begin(what: String, from := 0.0) -> void:
	act = what
	t = from
	strike = 9.0

func done() -> void:
	begin("walk")
	attack = maxf(attack, 0.5)
	chief.open = 1.0
	think = 0

func stand_still(delta: float, much := 6.0) -> void:
	going = going.move_toward(Vector3.ZERO, much * delta)
	velocity = Vector3(going.x, velocity.y - 18 * delta, going.z)
	move_and_slide()
	stride += maxf(going.length() * delta * 1.2, absf(turning) * 0.05)
	walk()

func now(before: float, when: float) -> bool:
	return before < when and t >= when

# Down on the haunches, and through the air to where the player is.
func leap(before: float, delta: float) -> void:
	if t < LEAP.crouch:
		face(arena.player.position - position, delta * 1.6)
		stand_still(delta, 12)
		if before < delta * 1.5:
			does("snorts", position)
		return
	if now(before, LEAP.crouch):
		var me = arena.player
		from_at = position
		to_at = lands_near(me.position + (me.velocity * Vector3(1, 0, 1) * 0.4).limit_length(3))
		does("jumps", from_at, to_at, LEAP.air)
	var u := clampf((t - LEAP.crouch) / LEAP.air, 0, 1)
	if u < 1:
		position = from_at.lerp(to_at, u) + Vector3.UP * 4 * LEAP.high * u * (1 - u)
		velocity = (to_at - from_at) / LEAP.air
		spots.fill(Vector3.INF)
		airborne(u)
		return
	if before < LEAP.crouch + LEAP.air:
		position = to_at
		velocity = Vector3.ZERO
		going = Vector3.ZERO
		sag.speed.y -= 3
		does("lands", to_at, Vector3.ZERO, LEAP.reach)
	stand_still(delta, 12)
	if t > LEAP.crouch + LEAP.over:
		done()

func airborne(u: float) -> void:
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.6, 0), 0.3)
	turn(HIPS, -0.5 + u * 0.3, 0, 0, 0.3)
	turn(0, -0.3 - u * 0.5, 0, 0, 0.3)
	turn(1, 0.7, 0, 0, 0.3)
	for k in 2:
		var side := k * 2 - 1.0
		turn(3 + k * 2, lerpf(2.6, 1.3, smoothstep(0.6, 1, u)), 0, side * 0.35, 0.3)
		turn(8 + k * 2, 0.5, 0, 0, 0.3)
		turn(2 + k * 2, 0.9 - u * 0.4, 0, side * 0.3, 0.3)
		turn(7 + k * 2, -1.5 + u, 0, 0, 0.3)

# The middle of the nearest cell the boss can stand in.
func open_near(at: Vector3) -> Vector3:
	var best: Vector3 = position
	var least := INF
	for c: Vector2i in arena.map:
		if arena.map[c] in ".SHP":
			var middle: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * ground
			if middle.distance_squared_to(at) < least:
				least = middle.distance_squared_to(at)
				best = middle
	return best

# And the nearest place the boss gets to by jumping, which is in front of a wall when the wall is too close to the player.
func lands_near(at: Vector3) -> Vector3:
	for k in 7:
		var there := open_near(at.lerp(position, k / 7.0))
		if gets_over(there):
			return there
	return position

# Whether the jumping boss is above every wall between here and there, with both shoulders.
func gets_over(to: Vector3) -> bool:
	var aside := (to - position).cross(Vector3.UP).normalized() * 0.6
	for k in range(1, 24):
		var u := k / 24.0
		if 4 * LEAP.high * u * (1 - u) < Arena.WALL_H:
			for side: float in [-1, 0, 1]:
				if arena.map.get(arena.cell_of(position.lerp(to, u) + aside * side)) == "#":
					return false
	return true

func crouched(seat: Vector3, lean: Vector3) -> Array:
	var low := smoothstep(0, LEAP.crouch, t) if t < LEAP.crouch else 1 - smoothstep(LEAP.crouch + LEAP.air + 0.1, LEAP.crouch + LEAP.over, t)
	return [seat + Vector3.DOWN * 0.2 * low, lean.lerp(Vector3(-0.85, 0, 0), low)]

func deed(what: String, at: Vector3, to: Vector3, much: float) -> void:
	match what:
		"jumps":
			arena.play("steel_leap", at)
			puff(at, 2.2)
			mark_landing(to, much)
		"lands":
			if is_instance_valid(landing):
				landing.queue_free()
			chief.ring(at, much)
			Boss.Wreck.pit(arena, at, 1.6)
			var off: Vector3 = arena.player.position - at
			if off.length() < 2.7:
				chief.strikes(LEAP.hurts, at, (off * Vector3(1, 0, 1)).normalized() * 9 + Vector3.UP * 4, true)
		_:
			super(what, at, to, much)

# The floor gets dark where the boss is going to come down.
func mark_landing(at: Vector3, takes: float) -> void:
	landing = MeshInstance3D.new()
	landing.mesh = Arena.box_mesh(Vector3(1, 0.02, 1))
	landing.material_override = arena.pit
	landing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	landing.position = at + Vector3.UP * 0.03
	landing.scale = Vector3(0.8, 1, 0.8)
	arena.game.add_child(landing)
	var grows := landing.create_tween()
	grows.tween_property(landing, "scale", Vector3(3.6, 1, 3.6), takes)
	grows.parallel().tween_property(landing, "rotation:y", 1.2, takes)
	grows.tween_callback(landing.queue_free)

# The boss is dead, but not done: last_steps goes on from here, and the next floor waits for the boss.
func bow_out() -> void:
	health = 0
	seized = -1
	ending = 0.0
	remove_from_group("enemies")
	add_to_group("bowing")
	collision_mask = Arena.WORLD | Arena.FENCE
	died = Engine.get_physics_frames()
	set_layers()
	begin("walk")
	rage = 0.0
	kneeling = 0.0
	wild = 0.0
	reeling = 0.0

func last_steps(_before: float, _delta: float) -> void:
	falls_down(Vector3.ZERO)

func lingers() -> bool:
	return not boss and super()

func falls_down(speed_now: Vector3, over := false) -> void:
	remove_from_group("bowing")
	add_to_group("bodies")
	collision_layer = 0
	limp()
	shove(speed_now)
	for b in parts:
		b.collision_layer = Arena.DEAD
		if over: # nothing holds the body back
			b.collision_mask = 0

# All the way down to the street. The player hears the body arrive.
func falls(delta: float) -> void:
	position = parts[0].position + Vector3.DOWN * 0.9 * size
	if position.y > ground - 4:
		super._physics_process(delta)
		return
	remove_from_group("bodies")
	if position.y < arena.city.STREET + 6 or parts[0].linear_velocity.length() < 0.5:
		arena.play("street_quake")
		arena.player.shake = maxf(arena.player.shake, 0.5)
		queue_free()
