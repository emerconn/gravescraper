extends RefCounted
# A crossbow bolt that goes through a zombie and into the wall behind the zombie. The bolt doesn't kill (the user: the bolt should pin zombies, and the zombies
# should look like the zombies want to get off): the zombie is carried back, slammed against the wall and hangs there with both feet off the floor,
# kicking and clawing. Then the zombie takes hold of the bolt, breaks the bolt in two, pushes off what's left, and comes on with a hole
# right through the body. Without arms the zombie has to tear loose. Killed up there the zombie stays hanging.
# enemy.gd calls the `step` here instead of the enemy's own `step`, and arrow.gd begins the pinning.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const FAR := 7.5 # metres to the wall, at most
const FAST := 25.0
const LIFT := 0.26 # how high the zombie's feet hang
const KEEPS := 0.4 # of the zombie's health, at least: a bolt that pins doesn't kill
const FIGHTS := [2.8, 4.2] # seconds before the zombie thinks of the bolt
const GRABS := 1.05 # until the bolt breaks
const OFF := 0.8 # and until the zombie is free
const IN := 0.12 # how deep the bolt is in the wall
const LONG := 1.75 # times as long as a bolt in the player's quiver, or the bolt wouldn't stick out of the zombie

var arena: Node3D
var who: CharacterBody3D
var bolt: Node3D
var tip: Vector3 # where the bolt ends, in the wall
var way: Vector3 # which way the bolt flew
var out: Vector3 # away from the wall
var from: Vector3 # where the zombie stood
var turned: float
var there: Vector3 # where the zombie's feet are once the zombie hangs
var t := 0.0
var flies: float
var fights: float
var hand := -1 # which arm breaks the bolt, 3 or 5
var next_cry := 0.4
var next_drop := 0.0
var clock := randf() * 9

# The wall the zombie would be pinned to, or nothing.
static func behind(in_arena: Node3D, hit: Dictionary, dir: Vector3) -> Dictionary:
	var e = hit.collider
	if e.pieces.size() < 11 or e.health <= 0 or e.boss or e.slams or e.crawling or e.parts or e.stake or e.upset or hit.get("head", false) \
		or e.rising > 0 or e.dying > 0 or e.toppling > 0 or e.getting_up > 0 or e.frozen > 0 or e.held > 0 or e.get("mood") not in [null, "ground"] or e.has_method("floats") and e.floats() or absf(dir.y) > 0.6:
		return {}
	var flat := (dir * Vector3(1, 0, 1)).normalized()
	var chest: Vector3 = e.position + Vector3.UP * (1.08 * e.size + LIFT)
	var wall: Dictionary = in_arena.ray(chest, chest + flat * FAR, Arena.WORLD)
	if not wall or absf(wall.normal.y) > 0.3 or wall.normal.dot(-flat) < 0.35:
		return {}
	var low: Dictionary = in_arena.ray(e.position + Vector3.UP * 0.35, e.position + Vector3.UP * 0.35 + flat * FAR, Arena.WORLD)
	return wall if low and low.position.distance_to(e.position + Vector3.UP * 0.35) > wall.position.distance_to(chest) - 0.4 else {} # nothing low in between

func _init(by: Node3D, e: CharacterBody3D, wall: Dictionary, dir: Vector3) -> void:
	arena = by.arena
	who = e
	bolt = by
	way = (dir * Vector3(1, 0.35, 1)).normalized()
	out = (wall.normal * Vector3(1, 0, 1)).normalized()
	tip = wall.position + way * IN
	from = e.position
	turned = e.rotation.y
	there = Vector3(wall.position.x, e.position.y + LIFT, wall.position.z) + out * (0.19 * e.size + 0.03)
	flies = maxf(from.distance_to(there) / FAST, 0.05)
	fights = randf_range(FIGHTS[0], FIGHTS[1])
	e.stake = self
	e.velocity = Vector3.ZERO
	e.strike = 9.0
	if e.casting >= 0:
		e.stop_casting()
	bolt.stuck = true
	bolt.stuck_in = e
	bolt.add_to_group("arrows")
	bolt.get_child(0).scale.z = LONG
	hold_bolt()

# The bolt goes where the body goes, until the bolt is in the wall.
func hold_bolt() -> void:
	if is_instance_valid(bolt):
		bolt.global_transform = Transform3D(Basis.looking_at(way), tip + who.position - there if t < flies else tip)

func step(delta: float) -> void:
	var before := t
	t += delta
	clock += delta
	who.pinned = 0.5 # so everything else leaves the zombie alone
	who.jolt = who.jolt.lerp(Vector3.ZERO, 0.12)
	var hangs := t - flies
	if hangs < 0:
		fly()
		return
	if before < flies:
		slam()
	var grabs := hangs - fights
	var breaks := grabs - (GRABS if hand > 0 else 0.0)
	if grabs < 0:
		struggle(delta)
		if grabs + delta >= 0:
			choose_hand()
	elif breaks < 0:
		grab(grabs / GRABS)
	else:
		if breaks - delta < 0:
			snap()
		come_off(breaks / OFF, delta)

func fly() -> void:
	var u := t / flies
	who.position = from.lerp(there, u) + Vector3.UP * sin(u * PI) * 0.12
	who.rotation.y = lerp_angle(turned, atan2(-out.x, -out.z), u)
	hold_bolt()
	pose(0.9, 0.9, 0.35, 0.5) # folded around the bolt, everything else trails behind

func pose(arms: float, legs: float, chest: float, speed: float) -> void:
	who.pieces[who.HIPS].node.position = who.pieces[who.HIPS].node.position.lerp(Vector3(0, 0.69, 0), 0.4)
	who.turn(who.HIPS, 0.1, 0, 0, speed)
	who.turn(0, -chest, 0, 0, speed)
	who.turn(1, -0.4, 0, who.tilt, speed)
	for k in 2:
		var side := k * 2 - 1.0
		who.turn(3 + k * 2, arms * 1.5, 0, side * 0.3, speed)
		who.turn(8 + k * 2, 0.3, 0, 0, speed)
		who.turn(2 + k * 2, legs, 0, side * 0.1, speed)
		who.turn(7 + k * 2, -0.35, 0, 0, speed)

func slam() -> void:
	who.position = there
	who.rotation.y = atan2(-out.x, -out.z)
	hold_bolt()
	var at := tip - way * IN
	arena.play("pin", at)
	arena.spray(at + out * 0.2, (out + Vector3.UP * 0.3).normalized(), 2.0)
	arena.splat(at + out * 0.05, out, 1.3) # clear of what sticks out of the wall
	for k in 3:
		arena.splat(at + out * 0.05 + Vector3.DOWN * (0.35 + k * 0.3) + out.cross(Vector3.UP) * randf_range(-0.2, 0.2), out, randf_range(0.3, 0.5))
	var dust = arena.burst(at, Color("8a8278"), 22, 0.09)
	dust.direction = out
	dust.spread = 80
	dust.fastest = 4
	arena.player.shake = maxf(arena.player.shake, 0.5 * clampf(1.4 - who.position.distance_to(arena.player.position) / 12, 0, 1))
	who.jolt = Vector3(0.6, randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
	for e in arena.near(there, 1.2):
		if e != who:
			e.stagger(e.position - there, 7)

# Fits of rage with a moment's rest between the fits: the zombie kicks at the wall, claws at the player and at the bolt, and throws the head about.
func struggle(delta: float) -> void:
	var fit := pow(maxf(sin(clock * 2.3), 0.0), 0.6)
	who.position = there + out * 0.045 * fit * absf(sin(clock * 11)) + out.cross(Vector3.UP) * sin(clock * 6.1) * 0.025 * fit
	who.turn(who.HIPS, 0.12 * fit * sin(clock * 9), sin(clock * 5.3) * 0.22 * fit, sin(clock * 6.1) * 0.12 * fit, 0.4)
	who.turn(0, -0.12 - 0.3 * fit * absf(sin(clock * 5.5)) + who.jolt.x, sin(clock * 5.3) * 0.4 * fit + who.jolt.y, sin(clock * 4.1) * 0.16 * fit, 0.35)
	who.turn(1, 0.35 - fit * 0.5 * sin(clock * 8.7), sin(clock * 7.1) * 0.75 * fit, who.tilt + sin(clock * 3.3) * 0.2, 0.35)
	for k in 2:
		var side := k * 2 - 1.0
		var kick := sin(clock * 10.5 + k * PI)
		who.turn(2 + k * 2, 0.12 + (0.3 + kick * 0.6) * fit, 0, side * (0.08 + 0.12 * fit), 0.35)
		who.turn(7 + k * 2, -0.25 - (0.6 - kick * 0.6) * fit, 0, 0, 0.35)
		if (int(clock * 0.8) + k) % 2: # at the bolt
			who.reach(3 + k * 2, on_bolt(0.1) + Vector3(sin(clock * 17), sin(clock * 13), sin(clock * 15)) * 0.09 * (0.3 + fit), Vector3(side, -0.7, 0.2), 0.3)
		else: # at you
			who.turn(3 + k * 2, 1.45 + sin(clock * 9 + k) * 0.45 * fit, 0, side * (0.1 + 0.25 * sin(clock * 6.7)), 0.3)
			who.turn(8 + k * 2, 0.35 + absf(sin(clock * 9.5 + k)) * 0.7 * fit, 0, 0, 0.3)
	cry(delta, 1.0)

func cry(delta: float, pitch: float) -> void:
	next_cry -= delta
	next_drop -= delta
	if next_cry <= 0:
		next_cry = randf_range(0.8, 1.5)
		arena.play("kicking", who.position, who.throat * pitch)
	if next_drop <= 0:
		next_drop = randf_range(0.15, 0.4)
		var b = arena.burst(tip + out * 0.4, Arena.BLOOD, 4, 0.05)
		b.direction = out + Vector3.DOWN
		b.spread = 25
		b.fastest = 1.5
		arena.stains.drip(there + out * randf_range(0.1, 0.35) + out.cross(Vector3.UP) * randf_range(-0.2, 0.2), randf_range(0.15, 0.4))

# A place on the bolt, this far out of the zombie's chest, as seen from the zombie's feet.
func on_bolt(far: float) -> Vector3:
	return who.body.global_transform.affine_inverse() * (tip - way * (IN + 0.38 * who.size + far))

func choose_hand() -> void:
	var good := [3, 5].filter(func(i: int) -> bool: return not who.pieces[i].has("gone") and not who.pieces[i + who.LOWER].has("gone"))
	hand = good.pick_random() if good else -1

# One hand closes around the bolt, the other hand holds on to the wall, and the zombie pulls until something gives.
func grab(u: float) -> void:
	var pull := smoothstep(0.3, 1.0, u)
	var side := -1.0 if hand == 3 else 1.0
	var shake := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.012 * pull
	who.position = there + out * 0.03 * pull
	who.turn(who.HIPS, 0.1, 0, 0, 0.3)
	who.turn(0, -0.35 - 0.1 * pull, side * -0.35 * pull, 0, 0.25)
	who.turn(1, -0.55, side * 0.1, who.tilt + randfn(0, 0.05) * pull, 0.25) # looks at the bolt
	who.reach(hand, on_bolt(0.12) + shake + Vector3(side * 0.07, -0.05, 0) * pull, Vector3(side, -0.5, 0.1), 0.4)
	brace(8 - hand, -side, 0.3)
	for k in 2: # the heels against the wall
		who.turn(2 + k * 2, 0.45, 0, (k * 2 - 1) * 0.16, 0.2)
		who.turn(7 + k * 2, -1.05, 0, 0, 0.2)
	next_drop -= 1.0 / 60
	cry(0.0, 0.85)

# A hand flat on the wall behind the zombie.
func brace(i: int, side: float, speed: float) -> void:
	who.reach(i, who.body.global_transform.affine_inverse() * (Vector3(tip.x, there.y + 0.95 * who.size, tip.z) + who.global_basis.x * side * 0.42 * who.size + out * 0.1), Vector3(side, 0.1, -0.7), speed)

func snap() -> void:
	arena.play("kicking", who.position, who.throat * 0.73, 2)
	if hand < 0 or not is_instance_valid(bolt):
		return
	var at: Vector3 = tip - way * (IN + 0.4 * who.size)
	arena.play("split_wood", at, 1.2, 3)
	arena.burst(at, Color("8a6238"), 16, 0.035).direction = out
	var half := MeshInstance3D.new() # the one with the feathers
	half.mesh = bolt.get_child(0).mesh
	arena.game.add_child(half)
	half.global_transform = Transform3D(Basis.looking_at(way).scaled_local(Vector3(1, 1, 0.8)), at)
	arena.toss(half, out * 0.9 + who.global_basis.x * (-2.4 if hand == 3 else 2.4) + Vector3.UP * 1.8, "shaft") # flung aside, not at you
	half.queue_free()
	bolt.remove_from_group("arrows") # the bolt is done for
	bolt.set_physics_process(false)
	bolt.get_child(0).scale.z = 1.0
	bolt.get_child(0).mesh = Arena.box_mesh(Vector3(0.022, 0.022, IN + 0.4 * who.size))
	bolt.get_child(0).material_override = Arena.matte(Color("6b4a2a"))
	bolt.get_child(0).position.z = (IN + 0.4 * who.size) / 2
	bolt.create_tween().tween_callback(bolt.queue_free).set_delay(14)

func come_off(u: float, delta: float) -> void:
	var gone := smoothstep(0.1, 0.8, u)
	who.position = there + out * gone * 0.62
	who.position.y = lerpf(there.y, from.y, pow(clampf((u - 0.6) / 0.4, 0, 1), 2))
	who.turn(who.HIPS, -0.1, 0, 0, 0.25)
	who.turn(0, -0.2 - 0.35 * sin(minf(u, 1) * PI), sin(clock * 21) * 0.07, 0, 0.3)
	who.turn(1, 0.5 * sin(u * PI), sin(clock * 17) * 0.12, who.tilt, 0.3) # screams at the sky
	for k in 2:
		var side := k * 2 - 1.0
		if u < 0.55 and not who.pieces[3 + k * 2].has("gone"):
			brace(3 + k * 2, side, 0.4)
		else:
			who.turn(3 + k * 2, 0.9, 0, side * 0.7, 0.2)
			who.turn(8 + k * 2, 0.5, 0, 0, 0.2)
		who.turn(2 + k * 2, 0.15, 0, side * 0.1, 0.25)
		who.turn(7 + k * 2, -0.3, 0, 0, 0.25)
	if u * OFF - delta < 0.3 and u * OFF >= 0.3:
		make_hole()
	if u >= 1:
		who.position.y = from.y
		if hand < 0 and is_instance_valid(bolt): # the bolt stays in the wall, whole
			bolt.stuck_in = null
		ends()
		who.attack = maxf(who.attack, 0.9)
		who.stagger(out, 4.5)
		arena.play("land", who.position, 0.91)

# Right through: the player can see the wall behind the zombie.
func make_hole() -> void:
	var piece: Dictionary = who.pieces[0]
	if piece.has("gone"):
		return
	var back: Transform3D = piece.mesh.global_transform.affine_inverse()
	var through: Vector3 = back * (tip + who.position - there - way * (IN + 0.19 * who.size)) # as if the bolt had gone along with the body
	var along := (back.basis * way).normalized()
	through.y = clampf(through.y, -piece.size.y * 0.28, piece.size.y * 0.3)
	for k in 7:
		Gore.carve(piece, through + along * (k - 3) * piece.size.z / 6, 0.1)
	who.settle(0)
	arena.play("pull_free", who.position, 0.84, 3)
	arena.spray(who.position + Vector3.UP * 0.9 * who.size + out * 0.2, (out + Vector3.UP * 0.2).normalized(), 2.2)
	arena.splat(tip - way * IN + out * 0.05, out, 0.8)

# What friends see of the pinning: the bolt in the zombie's chest. The rest is in the zombie's pose.
static func show_on(e: CharacterBody3D, on: bool) -> void:
	var there_is: Node = e.pieces[0].mesh.get_node_or_null("stake")
	if there_is and not on:
		there_is.free()
	elif on and not there_is:
		var m := MeshInstance3D.new()
		m.name = "stake"
		m.mesh = e.arena.player.shots.Arrow.looking(true, Color("ff6a3a"))
		m.transform = Transform3D(Basis.looking_at(Vector3.BACK).scaled_local(Vector3(1, 1, LONG)), Vector3(0, -0.06, 0.3))
		e.pieces[0].mesh.add_child(m)

func ends() -> void:
	who.stake = null
	who.pinned = 0

# The zombie has gone limp up there. Dead, the zombie goes on hanging on the bolt; thrown or pulled off, the bolt is broken.
func let_go() -> void:
	ends()
	if not is_instance_valid(bolt):
		return
	var part: RigidBody3D = who.pieces[0].get("part")
	if who.health <= 0 and part and t >= flies and not who.thrown and not arena.city.kaboom.sweeping():
		part.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		part.freeze = true
		bolt.reparent.call_deferred(who.pieces[0].mesh)
	else:
		bolt.queue_free()
