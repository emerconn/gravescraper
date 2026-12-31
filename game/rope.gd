extends RefCounted
# One rope of HANGMAN'S ROPE (ropes.gd). A rope has two ends, and each end is somewhere else: in the player's gun, on the way through the air, in a body part, in a wall, in something loose.
# As soon as both ends are stuck the knot winds the rope in (`winds`): both ends are pulled together, the lighter end faster, until the ends meet (`meets`).
# After that the rope is a leash, a gallows, or a tripwire, and the weight of whatever goes over the edge pulls the other end along (`pull`, `bend`).
# Only the machine of the player who shot the rope pulls. A friend's machine draws the rope (`from_friend`).

const Arena := preload("res://game/arena.gd")
const Chain := preload("res://game/chain.gd")
const Ragdoll := preload("res://game/ragdoll.gd")

const POINTS := 13
const HOOK := {fast = 78.0, drops = 5.0, far = 38.0} # the harpoon: metres a second, m/s², metres
const LASTS := 45.0 # seconds that a tied rope holds
const FRAYS := {wall = 15.0, heavy = 5.0} # seconds until a living enemy, or a brute or a boss, has torn loose from something that doesn't move
const WINDS := {fastest = 24.0, gains = 48.0, most = 2.6} # m/s, m/s², and seconds until the knot gives up
const NEAR := {body = 0.75, wall = 0.6, high = 1.15} # how short the knot winds the rope: between two bodies, to a wall, and to something high up
const LEASH := {body = 2.3, wall = 3.0} # and how long the rope is once the ends have met
const HIGH := 1.7 # metres over the floor: from there on an end in a wall is a gallows
const FAR_OFF := 7.0 # metres too far, and the rope tears
const HAULS := 7.0 # m/s, while the player pulls by hand
const TOPPLES := 2.2 # m/s: a rope that pulls faster than this takes an enemy off the enemy's feet
const CHOKES := 0.16 # share of an enemy's health that a noose costs in each second
const DRAGS := 0.03 # share of an enemy's health for each metre across the floor
const JERK := 7.0 # m/s: a fall into the rope that fast may tear off what the rope is tied to
const SINKS := 5.0 # times as heavy, once an end hangs over the edge
const HEAVY := {brute = 5.0, crate = 1.9, warhead = 1.7, crawler = 0.8} # times as heavy as a walker

class End:
	var kind := "" # gun, flies, enemy, friend, thing, fixed, loose
	var who: Variant = null # the enemy, the loose thing, or what the wall belongs to
	var piece := -1
	var at := Vector3.ZERO # where the hook sits, as the body part or the thing sees the place
	var spot := Vector3.ZERO # and in the world
	var way := Vector3.FORWARD # which way the hook points. In the air and falling: how fast the hook goes
	var normal := Vector3.UP # out of the wall
	var crate := Vector2i(-1, -1) # the crate that comes loose once the rope pulls (ballast.gd)
	func moves() -> bool:
		return kind in ["enemy", "thing"] or crate.x >= 0

var arena: Node3D
var ropes: Node3D # ropes.gd
var stats: Dictionary
var id := 0
var level := 0 # how often the gun was forged
var from_friend := false
var by: Node3D # the friend whose rope this is (mate.gd)
var floor_no := 0
var ends: Array[End] = [End.new(), End.new()]
var at := PackedVector3Array() # each point now, and a step ago
var was := PackedVector3Array()
var long := 1.0 # how much rope is out
var least := 0.6
var winds := false
var wound := 0.0 # seconds the knot has been winding
var reel := 0.0 # how fast the knot winds
var fast := 0.0 # how fast the ends came together just now
var tight := 0.0 # seconds the rope has been tight without a break
var age := 0.0
var tied := -1.0 # seconds since both ends were stuck. Below 0 one end is still free
var held := 0.0 # seconds that a wall or something heavy has held an enemy
var bend := Vector3.INF # the edge that the rope runs over
var hung := false # the end up there is a gallows
var calm := 0
var spared := {} # enemy: when the rope may catch the enemy again
var ends_later := INF # seconds until a rope that has done the job falls
var burns := -1.0 # how far a fuse has burnt, 0-1
var scorched := 0.0 # seconds that a fire has been on the rope
var cut_at := -1 # the span where the rope is in two
var going := false # torn or cut: the rope falls and is gone soon
var gone_at := INF
var seen := false # something moved, so the rope has to be drawn again

func _init(all: Node3D, with: Dictionary) -> void:
	ropes = all
	arena = all.arena
	stats = with
	floor_no = maxi(arena.wave, 1)
	at.resize(POINTS)
	was.resize(POINTS)

# --- The two ends ---

func spot(i: int) -> Vector3:
	var e := ends[i]
	match e.kind:
		"gun": e.spot = ropes.muzzle(self)
		"friend": # a friend who hangs outside, or falls
			if is_instance_valid(e.who):
				e.spot = e.who.body.arms[1][1].global_position if e.who != arena.player else e.who.camera.global_position + Vector3.UP * 0.4
			else:
				lets_go(i)
		"enemy":
			if not is_there(e):
				lets_go(i)
			else:
				e.spot = mesh_of(e).global_transform * e.at
		"thing", "fixed":
			if typeof(e.who) == TYPE_OBJECT: # a freed object equals null, and a crate that broke stayed on the rope and crashed the game
				if is_there(e):
					e.spot = e.who.global_transform * e.at
				else:
					lets_go(i)
	return e.spot

func is_there(e: End) -> bool:
	if not is_instance_valid(e.who) or e.who.is_queued_for_deletion() or not e.who.is_inside_tree():
		return false
	return e.kind != "enemy" or e.piece < e.who.pieces.size() and not e.who.pieces[e.piece].has("gone") and is_instance_valid(e.who.pieces[e.piece].mesh)

func mesh_of(e: End) -> Node3D:
	return e.who.pieces[e.piece].mesh

func enemy(i: int) -> Variant:
	return ends[i].who if ends[i].kind == "enemy" and is_there(ends[i]) else null

# A living enemy at one of the ends.
func holds(who: Node3D) -> bool:
	return ends.any(func(e: End) -> bool: return e.kind == "enemy" and is_same(e.who, who))

# How heavy an end is, with a walker as 1. INF doesn't move.
func weight(i: int) -> float:
	var e := ends[i]
	if e.crate.x >= 0:
		return HEAVY.crate
	if e.kind in ["enemy", "thing"] and not is_there(e): # G is pressed before the ropes look at the ends again
		return 0.0
	match e.kind:
		"enemy":
			if e.who.boss or e.who.giant:
				return INF
			return HEAVY.brute if e.who.kind == "brute" else HEAVY.crawler if e.who.crawling else 1.0
		"thing": return e.who.get_meta("weighs", 1.0)
		"loose", "flies": return 0.0
	return INF

# Whether the end hangs outside the tower, or is on the way there because another rope pulls. So a whole chain of enemies goes over, one after another.
func sinks(i: int) -> bool:
	var e := ends[i]
	if not e.moves() or weight(i) == INF or e.crate.x >= 0:
		return false
	return ropes.sinking.get(e.who, 0.0) > ropes.clock or not arena.is_roof(e.spot) and absf(e.spot.y - Arena.floor_y(floor_no) + 18) < 20.5

# The end comes out: of the body part that is gone, of the wall that broke, or of the gun.
func lets_go(i: int) -> void:
	var e := ends[i]
	if e.kind == "loose":
		return
	e.way = (at[i * (POINTS - 1)] - was[i * (POINTS - 1)]) * 30
	e.kind = "loose"
	e.who = null
	e.crate = Vector2i(-1, -1)
	winds = false
	hung = false
	ends_soon(5.0)
	ropes.told(self)

func ends_soon(secs: float) -> void:
	going = true
	gone_at = minf(gone_at, age + secs)
	calm = 0

# Torn, cut or burnt through somewhere in the middle: both ends fall.
func snaps(how := "torn") -> void:
	if going:
		return
	var middle := at[POINTS / 2]
	ropes.sound("hemp_torn" if how != "burnt" else "charred_fibre", middle, 0.8)
	var chips = arena.burst(middle, Color("b8935a"), 26, 0.035)
	chips.fastest = 4
	chips.life = 0.7
	for i in range(1, POINTS - 1):
		was[i] -= Vector3(randfn(0, 0.05), 0.06 + randf() * 0.05, randfn(0, 0.05))
	winds = false
	ends_soon(2.2)
	cut_at = POINTS / 2
	ropes.told(self)

# --- Every step ---

func step(delta: float) -> void:
	age += delta
	ends_later -= delta
	if ends_later <= 0 and not going:
		snaps()
	if from_friend and not going and not is_instance_valid(by): # the friend is gone, and nobody would ever say that the rope is
		ends_soon(2.5)
	var a := spot(0)
	var b := spot(1)
	seen = false
	var saves := ends[0].kind == "friend" or ends[1].kind == "friend"
	if saves:
		long = a.distance_to(b)
	elif not going and not from_friend and ends[1].kind != "flies" and ends[0].kind != "flies":
		pulls(a, b, delta)
		a = ends[0].spot
		b = ends[1].spot
	elif from_friend and winds:
		long = clampf(a.distance_to(b), 0.6, long)
	hangs(a, b, delta)
	if burns >= 0 and not going:
		burns_on(delta)

# The way from one end to the other, over the edge of the floor if one end is out there.
func measure(a: Vector3, b: Vector3) -> float:
	bend = find_bend(a, b)
	return a.distance_to(b) if bend == Vector3.INF else a.distance_to(bend) + bend.distance_to(b)

func find_bend(a: Vector3, b: Vector3) -> Vector3:
	var in_a: bool = arena.is_roof(a)
	if in_a == arena.is_roof(b):
		return Vector3.INF
	var inside := a if in_a else b
	var outside := b if in_a else a
	var ground := Arena.floor_y(floor_no)
	if inside.y < ground - 0.3:
		return Vector3.INF
	var from := inside
	var to := outside
	for k in 7: # where the floor ends
		var mid := (from + to) / 2
		if arena.is_roof(mid):
			from = mid
		else:
			to = mid
	var out := ((outside - inside) * Vector3(1, 0, 1)).normalized()
	from += out * 0.72 # a parapet stands outside the floor's last cell
	var top: float = ground + Arena.PARAPET_H + 0.05
	if bend != Vector3.INF and Vector2(bend.x - from.x, bend.z - from.z).length() < 0.25:
		top = bend.y
	else: # a parapet, a gap in the parapet, or a window sill
		var over := Vector3(from.x, ground + 1.7, from.z) - out * 0.4
		var hit: Dictionary = arena.ray(over, over + Vector3.DOWN * 2, Arena.SOLID)
		top = hit.position.y + 0.05 if hit else ground + 0.05
	var part := Vector2(from.x - inside.x, from.z - inside.z).length() / maxf(Vector2(outside.x - inside.x, outside.z - inside.z).length(), 0.01)
	return Vector3(from.x, top, from.z) if lerpf(inside.y, outside.y, clampf(part, 0, 1)) < top else Vector3.INF

func pulls(a: Vector3, b: Vector3, delta: float) -> void:
	var far := measure(a, b)
	if tied < 0:
		by_hand(far, delta)
	else:
		tied += delta
		if tied > LASTS:
			snaps()
			return
		frays(delta)
		if going:
			return
	if winds:
		wound += delta
		reel = minf(reel + WINDS.gains * delta * stats.haul, WINDS.fastest * stats.haul)
		if floori(long / 1.6) > floori(maxf(minf(long, far) - reel * delta, least) / 1.6):
			ropes.sound("knot_turn", (a + b) / 2, 0.7 + reel * 0.025)
		long = maxf(minf(long, far) - reel * delta, least)
	var over := far - long
	if over <= 0:
		tight = 0
		fast = lerpf(fast, 0.0, 0.1)
		if winds and far <= least + 0.1:
			meets(a, b)
		return
	if over > FAR_OFF and tied >= 0 and not winds: # an enemy went under and came up in another place
		snaps()
		return
	tight += delta
	var heavy: Array[float] = [weight(0), weight(1)]
	for i in 2:
		if sinks(i): # whatever hangs over the edge pulls with all the weight there is
			heavy[i] *= SINKS
	var both := heavy[0] + heavy[1]
	var speed := minf(over * 13, WINDS.fastest * stats.haul + 6) if winds else minf(over * 12, 17) if tied < 0 or bend != Vector3.INF or hung else minf(over * 6, 7) # a leash holds, and doesn't throw the enemy back
	fast = maxf(fast * 0.96, speed)
	if bend != Vector3.INF and speed > 2.0 and Engine.get_physics_frames() % 7 == 0: # the rope saws over the stone
		if Engine.get_physics_frames() % 28 == 0:
			ropes.sound("hemp_holds", bend, 0.74 + speed * 0.025)
		ropes.crumbs(bend, 5)
	var parted := false
	for i in 2:
		if not ends[i].moves():
			continue
		var share := 1.0 if heavy[1 - i] == INF else 0.0 if heavy[i] == INF else heavy[1 - i] / maxf(both, 0.01)
		var to: Vector3 = (b if i == 0 else a) if bend == Vector3.INF else bend
		parted = tugs(i, to, speed * share, heavy[1 - i], delta) or parted
	if parted or going:
		return
	if winds and (far <= least + 0.45 or wound > WINDS.most):
		meets(a, b)
	elif not winds:
		strains(heavy)

# The player holds the other end in the gun, and pulls with the trigger held.
func by_hand(far: float, delta: float) -> void:
	if ropes.hauls(self):
		long = maxf(minf(long, far) - HAULS * stats.haul * delta, 1.9)
	else:
		long = clampf(far * 1.02 + 0.08, 0.5, HOOK.far + 4) # a little slack, or the rope hangs out of sight under the gun
	if far > HOOK.far + 5:
		snaps()

# What the rope does to one end. True if the end came off.
func tugs(i: int, to: Vector3, speed: float, other: float, delta: float) -> bool:
	var e := ends[i]
	var dir := e.spot.direction_to(to)
	if e.crate.x >= 0:
		ropes.tears_loose(self, i, dir)
		return false
	if e.kind == "thing":
		var b: RigidBody3D = e.who
		if speed > 0.4:
			b.sleeping = false
			var along := b.linear_velocity.dot(dir)
			if along < speed:
				b.linear_velocity += dir * minf(speed - along, 3.0) # the rope stretches, or a crate at full speed would break in the rope
			b.set_meta("roped", Engine.get_physics_frames())
			if "touched" in b: # a warhead: friends are told where the warhead goes
				b.touched = 1.0
		return false
	var who: Node3D = e.who
	if who.boss or who.giant:
		return false
	if not who.parts:
		stands(i, dir, speed, other, delta)
		return false
	return drags(i, dir, to, speed, other)

# An enemy on both feet: held back by the leash, or taken off the feet.
func stands(i: int, dir: Vector3, speed: float, other: float, delta: float) -> void:
	var who: Node3D = ends[i].who
	if who.clinging: # hangs on the outside of the wall (debt.gd), and counts there
		arena.debt.hit(who, 1, false, dir * 6)
		return
	var flat := Vector3(dir.x, 0, dir.z)
	if who.kind == "brute" and who.health > 0:
		if winds and speed > 6 and ropes.first(who, 1.2):
			who.stagger(dir, 12)
		elif not winds and other == INF and tied >= 0:
			who.move_and_collide(flat * minf(speed * delta, 0.08))
		return
	var sinking := sinks(1 - i) and tight > 0.3 # an enemy hangs out there: this enemy holds against the rope for a moment, and then goes too
	if winds and speed > TOPPLES or speed > TOPPLES * 2.2 or dir.y > 0.75 and speed > 1.2 or sinking:
		if ropes.may_fell():
			who.unearth()
			who.limp()
			who.resting = 0 # or the enemy would stand up again in the same step
			who.thrown = who.health > 0
			ropes.sound("hemp_holds", who.position)
		return
	who.move_and_collide(flat * minf(speed * delta, 0.12)) # no further than the leash
	if other == INF and who.health > 0 and who.velocity.dot(flat) < -0.4 and ropes.first(who, randf_range(1.1, 2.2)): # runs into the rope, and is yanked back
		who.stagger(flat, 7)
		ropes.sound("hemp_bites", ends[i].spot, 0.9, -3)
		if ends[i].piece == 1:
			chokes(who, 0.5)

# A limp enemy goes where the rope goes: across the floor, through the crowd, up a wall and over the edge. True if the body part came off.
func drags(i: int, dir: Vector3, to: Vector3, speed: float, other: float) -> bool:
	var e := ends[i]
	var who: Node3D = e.who
	var on: RigidBody3D = who.pieces[e.piece].part if who.pieces[e.piece].has("part") else who.parts[0]
	var torso: RigidBody3D = who.parts[0]
	if not who.yanked or Engine.get_physics_frames() % 6 == 0: # how the enemy fights against the rope (muscles.gd)
		who.yanked = [0, e.piece, not arena.ray(torso.position, torso.position + Vector3.DOWN * 1.1, Arena.SOLID)]
	who.yanked[0] = Engine.get_physics_frames()
	who.yanked[1] = e.piece
	var falls := -torso.linear_velocity.dot(dir)
	if not winds and falls > JERK and other >= HEAVY.brute and tight < 0.1 and jerks(i, falls):
		return true
	if speed < 0.25 and tight > 0.5:
		return false
	if ropes.heaved.has(who):
		return false
	var inside: bool = arena.is_roof(torso.position)
	if inside and sinks(1 - i):
		speed = maxf(speed, 4.0)
		var flat := (to - torso.position) * Vector3(1, 0, 1)
		if flat.length() < 1.7 and arena.ways.off_edge(torso.position + flat.normalized() * 1.9): # the edge is in the way
			ropes.heaves(who, bend if bend != Vector3.INF else Vector3(to.x, Arena.floor_y(floor_no) + Arena.PARAPET_H, to.z), flat.normalized())
			return false
	elif not inside and torso.position.y < Arena.floor_y(floor_no) + 2: # outside, or half on either side of the parapet, and then the enemy would hang there for good
		if who.passes < 0:
			Ragdoll.slips_through(who)
		if torso.position.y > Arena.floor_y(floor_no) + 0.9 and arena.is_roof(ends[1 - i].spot): # over the parapet and out: the rope stops the flight, and the enemy falls down along the wall, never back in
			var back := Vector3(dir.x, 0, dir.z).normalized()
			for b: RigidBody3D in who.parts:
				b.linear_velocity -= back * minf(b.linear_velocity.dot(back), 0)
			who.speed_before = torso.linear_velocity
			return false
		if bend != Vector3.INF: # and not in through the wall
			var out := (bend - ends[1 - i].spot) * Vector3(1, 0, 1)
			var past := (torso.position - bend).dot(out.normalized())
			if past < 0.1 and torso.linear_velocity.dot(out.normalized()) < 1.5:
				for b: RigidBody3D in who.parts:
					b.linear_velocity += out.normalized() * 0.6
	for b: RigidBody3D in who.parts:
		var along := b.linear_velocity.dot(dir)
		if along < speed:
			b.linear_velocity += dir * (speed - along) * (1.0 if b == on else 0.0 if hung and not winds else 0.8 if winds or speed > 4 else 0.45) # on a gallows only the neck is held, and the rest hangs from the neck
		b.sleeping = false
	who.resting = 0
	who.speed_before = torso.linear_velocity
	if who.health <= 0:
		who.touched = 2.5 # friends are told where the body goes
	if sinks(1 - i):
		ropes.sinking[who] = ropes.clock + 0.4
	if who.held > 0: # the gravity gun lets go of whatever the rope pulls
		who.held = 0
	var pace := torso.linear_velocity.length()
	if pace > 4:
		who.bowls = 0.12
		who.limp_for = 0
		who.met = ends.filter(func(o: End) -> bool: return o.kind == "enemy").map(func(o: End) -> Variant: return o.who) + who.met.slice(-12)
		if arena.is_roof(torso.position) and torso.position.y < Arena.floor_y(floor_no) + 0.8 and ropes.first(who, 0.09):
			arena.stains.drip(torso.position, 0.5)
			if who.health > 0:
				who.hurt(maxi(int(who.max_health * DRAGS * pace * 0.09), 1))
	return false

# The fall ends in the rope. The part that the rope is tied to may stay behind: a head, an arm, a leg.
func jerks(i: int, speed: float) -> bool:
	var e := ends[i]
	var who: Node3D = e.who
	ropes.sound("hemp_bites", e.spot, 0.8, 3)
	arena.spray(e.spot, Vector3.UP, 2.0)
	who.shove(who.parts[0].linear_velocity * 0.25)
	if e.piece < 1 or e.piece == who.HIPS or e.piece >= who.own or randf() > (speed - JERK) / 6 + (0.45 if e.piece == 1 else 0.15):
		chokes(who, 1.2)
		return false
	var part: int = e.piece
	who.sever(part, Vector3.UP * 3 + Vector3(randfn(0, 1), 0, randfn(0, 1)))
	who.lose(part)
	lets_go(i)
	return true

func chokes(who: Node3D, secs: float) -> void:
	if who.health > 0:
		var breath := smoothstep(0.04, 0.89, float(who.health) / maxi(who.max_health, 1))
		if breath > 0.015 and Time.get_ticks_msec() >= who.get_meta("gasp_after", 0):
			who.set_meta("gasp_after", Time.get_ticks_msec() + randi_range(690, 1080) + int(1250 * (1 - breath)))
			ropes.sound("noose_gasp", ends[0 if ends[0].who == who else 1].spot, randf_range(1.29, 1.51) - 0.57 * breath, -13 + breath * 12)
		who.hurt(maxi(int(who.max_health * CHOKES * secs * stats.get("noose", 1.0)), 1), false)

# Whether one end sits higher up than an enemy stands, so whatever is on the other end hangs in the air.
func is_high() -> bool:
	return ends.any(func(e: End) -> bool: return e.kind == "fixed" and e.crate.x < 0 and e.spot.y > Arena.floor_y(floor_no) + HIGH)

# The ends have met: two enemies break each other's bones, an enemy meets the wall. Then the rope gives, or hangs what hangs.
func meets(a: Vector3, b: Vector3) -> void:
	winds = false
	reel = 0
	var hard: bool = wound > 0.12 and fast > 6 and a.distance_to(b) < least + 1.2
	var fixed := -1
	for i in 2:
		if not ends[i].moves():
			fixed = i
	hung = is_high()
	long = maxf(measure(a, b), least) if hung else LEASH.wall if fixed >= 0 else LEASH.body
	if bend != Vector3.INF:
		long = maxf(long, 2.6)
	ropes.told(self)
	for e in ends:
		if e.kind == "thing":
			e.who.linear_velocity *= 0.3
			if "speed_was" in e.who: # the rope stops the crate, and no wall
				e.who.speed_was = e.who.linear_velocity
	ropes.sound("knot_closes", (a + b) / 2, 1.0 if hung else 0.85, 2 if hung else -1)
	if not hard:
		return
	var much := clampf(fast / 22, 0.35, 1.3)
	for i in 2:
		var who: Variant = enemy(i)
		if who == null:
			continue
		var way := (b - a).normalized() * (1 - i * 2)
		arena.spray(ends[i].spot, (way + Vector3.UP * 0.5).normalized(), 2.4)
		if fixed >= 0 and who.parts:
			Ragdoll.slam_into(who, way)
		arena.later.append([who.get_instance_id(), "smash", [int(stats.slams * much)]])
	if fixed < 0:
		arena.play_for_all("two_bodies", (a + b) / 2, 1.14 - much * 0.18, linear_to_db(much))
		arena.player.rattle(0.35 * clampf(1.4 - a.distance_to(arena.player.position) / 14, 0, 1))
	if stats.has("fuse"):
		burns = 0.0
	fast = 0

# The rope is tight and doesn't move: a noose strangles, hanging outside or in the air kills, and an enemy who stands works loose.
func strains(heavy: Array[float]) -> void:
	var heaviest := maxf(heavy[0], heavy[1])
	for i in 2:
		var who: Variant = enemy(i)
		if who == null or who.health <= 0 or heavy[i] == INF or heaviest < HEAVY.brute and bend == Vector3.INF:
			continue
		var in_air: bool = who.parts and not arena.ray(who.parts[0].position, who.parts[0].position + Vector3.DOWN * 1.1, Arena.SOLID)
		if in_air:
			who.limp_for = minf(who.limp_for, 6.0)
			if ropes.first(who, 0.5): # nine seconds by the neck, and the enemy fights to the end (muscles.gd)
				chokes(who, 0.5 * (0.7 if ends[i].piece == 1 else 0.6))
		elif ends[i].piece == 1 and tight > 0.4 and ropes.first(who, 0.5):
			chokes(who, 0.35)

# An enemy tied to something that doesn't move gets loose sooner or later, so no floor waits for an enemy on a rope.
func frays(delta: float) -> void:
	var fixed := weight(0) == INF or weight(1) == INF
	for i in 2:
		var who: Variant = enemy(i)
		if who == null or who.health <= 0:
			continue
		var big: bool = who.boss or who.giant or who.kind == "brute"
		if fixed or big:
			held += delta * (2.0 if who.final else 1.0)
			if held > (FRAYS.heavy if big and fixed else FRAYS.wall):
				snaps()
				return

# A tight rope across the crowd: walkers trip over the rope, and runners fall flat. A rope that something drags along sweeps the legs away.
func trips() -> void:
	if going or tied < 0.15 or at[0].distance_squared_to(at[-1]) < 1.5:
		return
	var points := [at[0], at[-1]] if bend == Vector3.INF and tight > 0 else [at[0], at[4], at[8], at[-1]]
	var middle := (at[0] + at[-1]) / 2
	var far := at[0].distance_to(at[-1]) / 2 + 3
	for who: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if who.position.distance_to(middle) > far or spared.get(who, 0.0) > age or who.rising > 0 or who.health <= 0 or who.giant or holds(who):
			continue
		var line: Array = Chain.spine(who)
		for k in points.size() - 1:
			var near := Geometry3D.get_closest_points_between_segments(points[k], points[k + 1], line[0], line[1])
			if near[0].distance_squared_to(near[1]) > line[2] * line[2] or near[0].y < who.position.y + 0.1:
				continue
			var goes: Vector3 = who.velocity * Vector3(1, 0, 1)
			var sweeps := (at[POINTS / 2] - was[POINTS / 2]) * 60 * Vector3(1, 0, 1)
			if goes.length() < 0.5 and sweeps.length() < 2.5:
				continue
			spared[who] = age + 1.6
			catches(who, near[0], goes, sweeps)
			break

func catches(who: Node3D, where: Vector3, goes: Vector3, sweeps: Vector3) -> void:
	was[POINTS / 2] -= goes * 0.02
	calm = 0
	if who.boss or who.kind == "brute": # walks through
		if tight > 0:
			who.stagger(-goes, 12)
			snaps()
		return
	ropes.sound("hemp_bites", where, 0.85, 3)
	if stats.has("barbs"): # wire in the rope: the rope cuts the enemies who walk into the rope
		arena.spray(where, (goes + Vector3.UP).normalized(), 2.0)
		arena.later.append([who.get_instance_id(), "halve", [where - who.position, Vector3.UP, (goes if goes else sweeps).normalized(), stats.slams, 8.0]])
	elif sweeps.length() > 2.5 or who.parts:
		arena.later.append([who.get_instance_id(), "launch", [sweeps if sweeps else goes, 6]])
	else:
		arena.spray(where, -goes.normalized(), 0.5)
		arena.later.append([who.get_instance_id(), "trip_on", [goes.normalized(), stats.damage]])

# A fuse in the rope burns from the first end to the second, and then both ends blow up.
func burns_on(delta: float) -> void:
	burns += delta / 1.5
	var here := along(clampf(burns, 0, 1))
	if floori(burns * 12) != floori((burns - delta / 1.5) * 12):
		ropes.sound("fuse_spits", here, 0.8 + burns * 0.45)
	arena.city.kaboom.flame(here, 0.12, 2)
	if Engine.get_physics_frames() % 3 == 0:
		var all = arena.burst(here, Color("ffd890"), 5, 0.03)
		all.fastest = 4
		all.life = 0.35
	if burns < 1:
		return
	for i in 2:
		arena.blast(ends[i].spot, 3.4, int(stats.slams * stats.fuse))
	snaps("burnt")

# --- What the rope looks like ---

# A place on the rope: 0 at one end, 1 at the other.
func along(part: float) -> Vector3:
	var k := part * (POINTS - 1)
	var i := mini(int(k), POINTS - 2)
	return at[i].lerp(at[i + 1], k - i)

# The first time, in a straight line.
func lay(a: Vector3, b: Vector3) -> void:
	for i in POINTS:
		at[i] = a.lerp(b, i / (POINTS - 1.0))
	was = at.duplicate()

# The points between the ends: straight while the rope is tight, and else each point falls, swings and stays with the points beside.
func hangs(a: Vector3, b: Vector3, delta: float) -> void:
	var last := POINTS - 1
	if going:
		falls(delta)
		return
	if at[0].distance_squared_to(a) < 1e-6 and at[last].distance_squared_to(b) < 1e-6 and calm > 25:
		return
	seen = true
	var before := at.duplicate()
	var far := a.distance_to(b) if bend == Vector3.INF else a.distance_to(bend) + bend.distance_to(b)
	var corner := -1
	if bend != Vector3.INF:
		corner = clampi(roundi(last * a.distance_to(bend) / maxf(far, 0.01)), 1, last - 1)
	if far >= long * 0.985: # tight, and the rope hums
		var hum := 0.03 * exp(-tight * 3) * sin(age * 90)
		for i in range(0, POINTS):
			var on := a.lerp(b, float(i) / last) if corner < 0 else a.lerp(bend, float(i) / corner) if i <= corner else bend.lerp(b, float(i - corner) / (last - corner))
			at[i] = on + Vector3.UP * hum * sin(PI * i / last)
		calm = calm + 1 if at[last / 2].distance_squared_to(before[last / 2]) < 1e-7 else 0
		was = before
		return
	var ground := Arena.floor_y(floor_no) + 0.035
	var part := long / last
	var p := at
	var down := Vector3.DOWN * 15 * delta * delta
	for i in POINTS:
		p[i] += (before[i] - was[i]) * 0.965 + down
	for times in 6:
		p[0] = a
		p[last] = b
		if corner >= 0:
			p[corner] = bend
		for k in last:
			var i := k if times % 2 else last - 1 - k
			var off := p[i + 1] - p[i]
			var d := off.length()
			if d > part:
				off *= (1 - part / d) / 2
				p[i] += off
				p[i + 1] -= off
	p[0] = a
	p[last] = b
	var moved := 0.0
	for i in range(1, last):
		if p[i].y < ground and p[i].y > ground - 0.7 and arena.is_roof(p[i]):
			p[i] = Vector3(lerpf(p[i].x, before[i].x, 0.5), ground, lerpf(p[i].z, before[i].z, 0.5)) # drags on the floor
		moved = maxf(moved, p[i].distance_squared_to(before[i]))
	at = p
	was = before
	calm = calm + 1 if moved < 5e-6 else 0

# Torn or let go of: whatever still holds an end keeps that end, and the rest falls.
func falls(delta: float) -> void:
	if calm > 25 or gone_at < age:
		return
	seen = true
	var before := at.duplicate()
	var last := POINTS - 1
	var ground := Arena.floor_y(floor_no) + 0.035
	var part := minf(long, HOOK.far) / last
	for i in POINTS:
		at[i] += (at[i] - was[i]) * 0.97 + Vector3.DOWN * 15 * delta * delta
	for times in 4:
		for i in 2:
			if ends[i].kind != "loose":
				at[i * last] = ends[i].spot
		for i in last:
			var off := at[i + 1] - at[i]
			var d := off.length()
			if d > part and i != cut_at:
				off *= (1 - part / d) / 2
				at[i] += off
				at[i + 1] -= off
	var moved := 0.0
	for i in POINTS:
		if at[i].y < ground and at[i].y > ground - 0.7 and arena.is_roof(at[i]):
			at[i] = Vector3(lerpf(at[i].x, before[i].x, 0.6), ground, lerpf(at[i].z, before[i].z, 0.6))
		moved = maxf(moved, at[i].distance_squared_to(before[i]))
	for i in 2:
		if ends[i].kind == "loose":
			ends[i].spot = at[i * last]
	was = before
	calm = calm + 1 if moved < 5e-6 else 0
