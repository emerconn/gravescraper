extends RefCounted
# A blow that hits nothing, with an enemy's whole weight behind the blow (sidestep.gd says when). The weight has to go somewhere: the enemy goes on
# the way the enemy struck, past the player, and into whatever stands there. Shamblers run on after the striking hand for a few steps and go down with
# any enemy in the way. Runners leave the floor head first, through crates and windows and over the parapet. An enemy that a shambler or runner hits gets the
# blow that was meant for the player. Brutes do the same on foot (brute.gd), and parasites and acid in flight.
# enemy.gd calls the `step` here instead of the enemy's own, through `upset`.

const Arena := preload("res://game/arena.gd")
const Brink := preload("res://game/brink.gd")
const CLAWS := [0.02, 0.17] # seconds, from when to when the enemy's hand goes past the player's eyes
const LUNGES := 1.75 # times as fast until then: the enemy lunges after that hand
const RUNS_ON := {fast = 6.4, ends = 3.4, time = 0.52} # metres a second, and seconds until the enemy's legs can't keep up
const DIVES := {fast = 10.0, up = 3.0, over = 7.6, turn = 0.15, holds = 0.55} # turn: seconds until the enemy is level in the air. holds: how long nothing slows the enemy down
const HITS := {shambles = 0.5, dives = 0.7} # the share of the hit enemy's health that the blow costs
const PUSHED := 1.35 # times as fast with the player's hand in the enemy's back (Last Dance)

var arena: Node3D
var who: CharacterBody3D
var way := Vector3.ZERO
var dives := false
var fast := 0.0
var up := 0.0
var t := 0.0
var hand := 0 # the hand the enemy struck with
var turned := 0.0
var chest := Vector3.ZERO
var met: Array[Node3D] = []
var from_side := 1.0 # of the player's view, where the enemy's hand comes from
var above := false # right over the player's head, because the player went in under the enemy
var down := INF # the enemy goes limp as soon as the enemy's turn comes, and this fast

func _init(e: CharacterBody3D, to: Vector3, level: bool, much := 1.0, over := false) -> void:
	who = e
	arena = e.arena
	way = (to * Vector3(1, 0, 1)).normalized()
	dives = level
	above = over
	turned = e.rotation.y
	hand = 1 if e.blow == 1 else 0
	if e.armless(3 + hand * 2):
		hand = 1 - hand
	var seen: Vector3 = arena.player.camera.global_transform.affine_inverse() * (e.pieces[3 + hand * 2].node.global_position)
	from_side = 1.0 if seen.x > 0 else -1.0
	fast = (DIVES.fast if dives else RUNS_ON.fast) * much
	e.upset = self
	e.reeling = 0
	e.trip = 0
	e.kept = 0
	e.strike = 9.0
	if e.casting >= 0:
		e.stop_casting()
	if e.gear:
		e.gear.spoil()
	met = [e]
	chest = e.position + Vector3.UP * 1.1 * e.size
	if dives:
		up = DIVES.up if not over else DIVES.over
		var there := Brink.ahead(e, way, 5.5)
		if there: # high enough to clear the rim
			var secs: float = maxf((there.rim - e.position).dot(there.out), 0.4) / maxf(fast * way.dot(there.out), 1.0)
			up = clampf((maxf(there.high, 1.1) + 0.55 - 1.1 + 9 * secs * secs) / secs, up, 7.6)
		arena.play("diving_cry", chest, e.throat, 0, e)
	else:
		arena.play("fast_feet", e.position, e.throat, 0, e)

func step(delta: float) -> void:
	t += delta
	who.tighten(delta)
	if down != INF: # one a step: eight at once took a whole frame
		who.position += way * maxf(down, 0) * delta
		if Brink.turn_of_mine():
			drop()
		return
	who.rotation.y = lerp_angle(turned, atan2(-way.x, -way.z), smoothstep(0, 0.1, t))
	if dives:
		dive(delta)
	else:
		run_on(delta)
	if who.upset == self and t < CLAWS[1] and not above and down == INF:
		claw(clampf(inverse_lerp(CLAWS[0], CLAWS[1], t), 0, 1))

# The enemy's hand goes right past the player's eyes, from one side to the other. The player feels the air of the hand.
func claw(u: float) -> void:
	var eye: Transform3D = arena.player.camera.global_transform
	var at := eye * Vector3(from_side * lerpf(0.6, -0.42, u), lerpf(0.24, -0.16, u), -0.34 - 0.08 * sin(u * PI))
	who.reach(3 + hand * 2, who.body.global_transform.affine_inverse() * at, Vector3(hand * 2 - 1, -0.6, 0.4), 0.9)

# --- On foot, for as long as the feet can keep up ---

func run_on(delta: float) -> void:
	var u := t / RUNS_ON.time
	var pace := lerpf(fast, RUNS_ON.ends, minf(u, 1)) * (LUNGES if t < CLAWS[1] * 0.6 else 1.0)
	who.velocity = Vector3(way.x * pace, who.velocity.y - 18 * delta, way.z * pace)
	who.move_and_slide()
	who.stride += pace * delta * 2.6
	who.push = way * pace
	who.reeling = 0.3 # the enemy leans into the run
	who.close = true
	who.walk()
	who.reeling = 0
	var fall := smoothstep(0.25, 1, u)
	who.turn(0, -0.55 - 0.5 * fall, (hand * 2 - 1) * 0.5 * (1 - u), 0, 0.4)
	who.turn(1, 0.5, 0, who.tilt, 0.3)
	for k in 2:
		if k != hand or t > CLAWS[1]:
			who.turn(3 + k * 2, 1.5 + 0.7 * sin(who.stride * 2.1 + k * 2.4), 0, (k * 2 - 1) * (0.4 + 0.4 * u), 0.4)
			who.turn(8 + k * 2, 0.3, 0, 0, 0.3)
	for e in arena.near(who.position + way * 0.45, 0.95):
		if e not in met and e.rising <= 0:
			hits(e, HITS.shambles)
			goes_down(2.6)
			return
	var there := Brink.edge(who, way, 0.75)
	if there and Brink.can(who):
		who.upset = null
		Brink.new(who, there)
		return
	if who.is_on_wall() and who.get_wall_normal().dot(way) < -0.4:
		arena.play("skull_wall", who.position + Vector3.UP, 0.84, -4)
		runs_into(arena, who, who.position + Vector3.UP * 1.3, 0.15, -way)
		goes_down(-1.0 if arena.map.get(arena.cell_of(who.position + way * 1.2), "#") != "c" else 3.2) # off a wall, but over a crate
		return
	if u >= 1:
		goes_down(2.2)

# The enemy's feet are behind the body by now. The enemy falls face down, and slides on for another metre.
func goes_down(speed: float) -> void:
	down = speed
	if who.upset != self: # the enemy died of the blow
		drop()

func drop() -> void:
	var speed := down
	who.velocity = way * speed
	who.limp()
	who.thrown = who.health > 0
	who.resting = 0
	if who.parts:
		who.shove(way * speed + Vector3.UP * 0.6)
		who.parts[0].linear_velocity += way * 1.5
		who.parts[0].angular_velocity = Vector3.UP.cross(way) * 3.5
		who.speed_before = who.parts[0].linear_velocity
	arena.play("cheek_slide", who.position)

# --- Head first ---

func dive(delta: float) -> void:
	var u := clampf(t / DIVES.turn, 0, 1)
	up -= 18 * delta
	var before := chest
	chest += (way * fast + Vector3.UP * up) * delta
	var pitch := -1.32 * smoothstep(0, 1, u)
	who.body.rotation.x = pitch
	who.position = chest - who.basis * Vector3(0, cos(pitch), sin(pitch)) * 1.1 * who.size
	who.velocity = way * fast + Vector3.UP * up
	who.turn(who.HIPS, 0.1, 0, 0, 0.4)
	who.turn(0, 0.1, 0, 0, 0.4)
	who.turn(1, 0.9, 0, 0, 0.4) # the enemy's eyes are still on where the player was
	for k in 2:
		var side := k * 2 - 1.0
		if k != hand or t > CLAWS[1]:
			who.turn(3 + k * 2, 2.7, 0, side * 0.25, 0.5)
			who.turn(8 + k * 2, 0.15, 0, 0, 0.5)
		who.turn(2 + k * 2, -0.15 + 0.5 * float(k == who.look % 2), 0, side * 0.1, 0.4)
		who.turn(7 + k * 2, -0.5, 0, 0, 0.4)
	breaks(before)
	if who.upset == self and down == INF and u >= 1 and Brink.turn_of_mine():
		lets_fly()

# What the enemy goes straight through, and what stops the enemy.
func breaks(before: Vector3) -> void:
	var ahead := chest + way * 0.9
	if arena.shell:
		arena.shell.pierce(before, ahead)
	var hit: Dictionary = arena.ray(before, ahead, Arena.WORLD)
	if not hit:
		return
	var c: Vector2i = arena.cell_of(hit.position + way * 0.1)
	if arena.map.get(c) == "c":
		arena.smash(c, way)
	elif arena.shell and arena.shell.doors.has(c):
		arena.shell.break_door(c, way)
	elif absf(hit.normal.y) < 0.5: # a wall, with the enemy's head
		runs_into(arena, who, hit.position, 0.65, hit.normal)
		goes_down(-1.5)

func lets_fly() -> void:
	who.velocity = way * fast + Vector3.UP * up
	who.limp()
	who.thrown = who.health > 0
	who.resting = 0
	if not who.parts:
		return
	who.met = met
	who.ram = maxi(int(who.max_health * HITS.dives), 1)
	who.soft = true
	who.impact = who.max_health / 4
	who.toss = way * fast
	who.toss_time = DIVES.holds
	for b: RigidBody3D in who.parts:
		b.linear_velocity = who.velocity
		b.angular_velocity = Vector3.UP.cross(way) * 0.8
	who.speed_before = who.velocity

# The same once the enemy is nothing but a body in the air (tumble in enemy.gd).
static func flies(e: CharacterBody3D) -> void:
	var torso: RigidBody3D = e.parts[0]
	var speed := torso.linear_velocity * Vector3(1, 0, 1)
	if speed.length() < 5:
		return
	var a: Node3D = e.arena
	var to := speed.normalized()
	var hit: Dictionary = a.ray(torso.position, torso.position + to * 0.95, Arena.WORLD)
	if not hit or absf(hit.normal.y) > 0.5:
		return
	var c: Vector2i = a.cell_of(hit.position + to * 0.1)
	if a.map.get(c) == "c":
		a.smash(c, to)
	elif a.shell and a.shell.doors.has(c):
		a.shell.break_door(c, to)
	elif a.is_roof(hit.position + to * 0.3): # not a parapet, which the enemy may still slide over
		e.toss_time = 0
		e.soft = false
		e.ram = 0
		e.impact = 0
		runs_into(a, e, hit.position, 0.65, hit.normal)
		e.shove(hit.normal * 1.5)
		e.speed_before = torso.linear_velocity
		return
	for b: RigidBody3D in e.parts: # the hit enemy hardly slows the flying enemy down
		b.linear_velocity = Vector3(speed.x, b.linear_velocity.y, speed.z) * 0.92

# --- What the flying enemy does to an enemy in the way, and what the crash costs the flying enemy ---

static func runs_into(arena: Node3D, who: CharacterBody3D, at: Vector3, hurts: float, normal: Vector3) -> void:
	arena.spray(at + normal * 0.1, (normal + Vector3.UP * 0.4).normalized(), 1.4 if hurts < 0.4 else 2.6)
	for k in 3 if hurts > 0.4 else 1:
		arena.splat(at + normal * 0.03 + Vector3.UP * randf_range(-0.35, 0.2) + normal.cross(Vector3.UP) * randf_range(-0.3, 0.3), normal, randf_range(0.5, 1.1))
	if hurts > 0.4:
		arena.play("skull_wall", at)
	who.hurt(int(who.max_health * hurts), hurts > 0.4)

func hits(e: CharacterBody3D, share: float) -> void:
	met.append(e)
	var at: Vector3 = e.middle()
	arena.play("wrong_chest", at)
	arena.spray(at, (way + Vector3.UP * 0.5).normalized(), 2.0)
	if e.pieces.size() >= 11 and not e.giant: # with the claws, where the claws would have gone in the player's face
		var back: Vector3 = (who.position - e.position).normalized()
		for i: int in [0, 1]:
			var piece: Dictionary = e.pieces[i]
			if not piece.has("gone"):
				e.wound(i, piece.mesh.global_basis.inverse().orthonormalized() * back * 0.12, 70)
	e.hurt(maxi(int(e.max_health * share), 1))
	if e.health <= 0 or e.parts:
		return
	if e.boss or e.kind == "brute":
		e.stagger(way, 12)
		return
	var next = null
	if arena.has("dominoes"):
		next = arena.player.shots.nearest(e.position, 9, met + arena.get_tree().get_nodes_in_group("enemies").filter(func(o) -> bool: return o.thrown or o.rising > 0))
	if next:
		arena.later.push_front([e.get_instance_id(), "throw_to", [[next.position + Vector3.UP * (0.5 if next.crawling else 1.1)], int(e.max_health * share), false]])
	elif not Brink.takes(e, way, 8):
		arena.later.push_front([e.get_instance_id(), "launch", [way, 6.5]])

# --- What the rest of the game asks of the object in `upset` ---

func pushed(to: Vector3, power: float) -> void:
	who.launch(to, power)

func hit() -> void:
	pass

func lets_go() -> void:
	who.upset = null
	who.reeling = 0
	who.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * who.size), Vector3.ZERO)
	who.spots.fill(Vector3.INF)
