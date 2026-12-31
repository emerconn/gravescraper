extends RefCounted
# Limp enemies. Every body part becomes a physical object that hangs on the next part (`limp`), until the enemy stands again (`stand`, `gather`). Here too: what
# throws an enemy, the straight flight of the gravity gun (`throw_to`, `fly`), which enemies a flying enemy runs over, and how the flight ends (`crash`, `slam_into`).
# What a limp enemy does in every step is `tumble` in enemy.gd.
# Every function takes the enemy. Call the enemy's own function where enemy.gd has one of the same name (wounds.gd says why).

const Shade := preload("res://game/shade.gd")
const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const GetUp := preload("res://game/getup.gd")
const Gore := preload("res://game/gore.gd")
const TOSS_TIME := 0.5 # a throw keeps pushing this long, so the zombie gets over the edge
const FLUNG := 38.0 # how fast the gravity gun throws zombies, in m/s

static var slammed := -99 # the physics frame the last one was dragged into a wall

# The zombie's muscles let go: every body part becomes a physical object.
static func limp(e: Enemy, joined: bool) -> void:
	if e.torch:
		e.arena.hush(e.fire_cry)
	if e.parts:
		return
	if e.burrow:
		e.burrow.ends()
	if e.rope:
		e.arena.crane.off_rope(e)
	if e.clutch:
		e.clutch.let_go(false)
	if e.casting >= 0:
		e.stop_casting()
	e.hull.disabled = true
	e.dying = 0
	e.toppling = 0
	e.getting_up = 0
	if e.rouse:
		e.rouse.lets_go()
		e.rouse = null
	e.pinned = 0
	for piece in e.pieces:
		if piece.has("gone") or piece.has("fixed"):
			continue
		var node: Node3D = piece.node
		piece.rest = node.transform
		var b := RigidBody3D.new()
		b.top_level = true
		b.mass = piece.mass
		b.continuous_cd = true # or fast parts go through walls
		b.angular_damp = 0.6
		b.collision_layer = Arena.ENEMY if e.health > 0 else Arena.DEAD
		b.collision_mask = Arena.SOLID | Arena.ROOF
		if e.parts.is_empty(): # only torsos bump into each other, which is enough and much cheaper
			b.collision_layer |= Arena.BODY
			b.collision_mask |= Arena.BODY
		b.set_meta("zombie", e)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		var box := Gore.bounds(piece)
		shape.shape.size = box.size * e.size
		b.add_child(shape)
		var at: Transform3D = piece.mesh.global_transform
		b.transform = Transform3D(at.basis.orthonormalized(), at * box.get_center()) # everything before the part is in the world, or each change costs again
		b.linear_velocity = e.velocity
		b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
		piece.pivot = at * piece.hinge
		e.add_child(b)
		node.reparent(b)
		e.parts.append(b)
		piece.part = b
	if joined:
		for piece in e.pieces:
			if piece.has("on") and piece.has("part") and e.pieces[piece.on].has("part"):
				piece.link = join(e, piece.part, e.pieces[piece.on].part, piece.pivot, piece.bend)
	e.passes = -1.0
	e.limp_for = 0.0
	if e.vaults: # half over an edge, with the edge between the arms and the legs
		e.vaults = Vector3.ZERO
		slips_through(e)
	if e.stake:
		e.stake.let_go()
	if e.upset:
		e.upset.lets_go()
	if e.volts:
		e.volts.went_limp()

# Nothing solid holds the zombie for so long, and after that until the zombie is out of everything. An enemy that goes limp with one half on either side of a
# parapet hangs there by the joints for good, alive, where the player can't find the enemy, and the floor never ends. So use this function for any enemy that goes
# over an edge, and never give the enemy's parts the collisions back by the clock.
static func slips_through(e: Enemy, least := 0.0) -> void:
	e.passes = least
	for b in e.parts:
		b.collision_mask = 0

# Is the zombie clear of everything solid? Over a floor always, or the zombie would sink into the floor.
static func gets_out(e: Enemy) -> bool:
	var torso := e.parts[0]
	if not e.arena.ways.off_edge(e.position) and e.arena.ray(torso.position, torso.position + Vector3.DOWN * 2.5, Arena.SOLID | Arena.ROOF):
		return true
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Arena.SOLID | Arena.ROOF
	for piece in e.pieces:
		if not piece.has("part"):
			continue
		var b: RigidBody3D = piece.part
		ask.shape = b.get_child(0).shape
		ask.transform = b.transform.scaled_local(Vector3.ONE * 0.85) # the part may touch the wall
		if e.get_world_3d().direct_space_state.intersect_shape(ask, 1):
			return false
		if piece.has("on") and e.pieces[piece.on].has("part") and e.arena.ray(b.position, e.pieces[piece.on].part.position, ask.collision_mask): # or hang on the other side of the wall
			return false
	return true

static func is_solid_again(e: Enemy) -> void:
	e.passes = -1.0
	for b in e.parts:
		b.collision_mask |= Arena.SOLID | Arena.ROOF
	e.parts[0].collision_mask |= Arena.BODY

static func join(e: Enemy, b: RigidBody3D, to: RigidBody3D, at: Vector3, bend: float) -> Joint3D:
	var j := ConeTwistJoint3D.new()
	j.top_level = true
	j.swing_span = bend
	j.twist_span = 0.4
	# The joint's x axis runs down the limb.
	var along := (b.global_position - at).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	j.transform = Transform3D(Basis(along, side, along.cross(side)), at)
	j.node_a = NodePath("../" + to.name) # all the joints hang on this zombie
	j.node_b = NodePath("../" + b.name)
	j.set_meta("straight", to.basis.orthonormalized().inverse() * b.basis.orthonormalized() * Vector3.UP) # from here the joint counts how far the limb turns (muscles.gd)
	e.add_child(j)
	e.joints.append(j)
	return j

static func launch(e: Enemy, dir: Vector3, power: float) -> void:
	if e.clinging:
		e.arena.debt.hit(e, 1, false, dir.normalized() * power)
		return
	if e.boss or e.health <= 0 and e.rising > 0:
		return
	if e.kind == "brute" and e.health > 0 and power < 20 and not e.parts: # a brute takes a harder push
		e.stagger(dir, power)
		return
	e.unearth()
	e.limp()
	e.held = 0
	e.soft = false
	e.thrown = e.health > 0
	e.resting = 0
	end_flight(e)
	e.met = [e]
	dir.y = 0
	e.toss = dir.normalized() * power
	e.toss_time = TOSS_TIME if power > 0 else 0.0
	e.shove(e.toss + Vector3.UP * minf(power * 0.6, 9))
	e.parts[0].angular_velocity = e.random_direction() * randf_range(2, 9)
	if e.crawling and power > 5 and e.arena.has("missile"):
		e.arena.player.knacks.flung.append([e, 0.0])

# By the gravity gun: straight to each point in turn, and the zombie doesn't stop for any enemy on the way.
# solid: the last point is on a floor or a wall. Otherwise the zombie goes on if no enemy is there. eye: where the player is aiming from, to
# find a way around the obstacle the zombie floats behind.
static func throw_to(e: Enemy, points: Array, power: int, solid: bool, eye: Variant) -> void:
	e.unearth()
	e.limp()
	if not e.parts: # a parasite or a crow, all in one piece
		var time := maxf(e.position.distance_to(points[0]) / FLUNG, 0.05)
		e.launch(Vector3.FORWARD, 0)
		e.velocity = (points[0] - e.position) / time + Vector3.UP * 9 * time # makes up for falling
		e.impact = power
		return
	e.held = 0
	e.resting = 0
	e.thrown = e.health > 0
	e.impact = power
	e.soft = false
	e.ram = maxi(power / 2, 1)
	e.met = [e]
	e.lands = solid
	e.detours = 0
	if e.passes >= 0:
		is_solid_again(e)
	head_for(e, e.arena.ways.way_past(e.parts[0].position, points, solid, eye) if eye != null else points.duplicate())
	for b in e.parts:
		b.freeze = false # nailed to something
		b.collision_layer &= ~Arena.BODY # zombies behind the thrown zombie would get stuck on the parts
		b.collision_mask &= ~Arena.BODY
		if not solid and b != e.parts[0]: # off the roof: an arm that catches on a corner would hold the zombie back
			b.collision_mask = 0
		b.linear_velocity = e.toss
		b.sleeping = false
	e.parts[0].angular_velocity = e.random_direction() * randf_range(4, 12)

static func head_for(e: Enemy, points: Array) -> void:
	e.goals = points
	e.stuck = 0
	e.toss = e.parts[0].position.direction_to(e.goals[0]) * FLUNG
	e.toss_time = 0.3 # and 0.3 is more than the flight needs
	var from := e.parts[0].position
	for at: Vector3 in e.goals:
		e.toss_time += from.distance_to(at) / FLUNG
		from = at

# Some of the dead come to rest late or never, above all in a heap: the pieces tremble by a hair on ten joints, and each body wakes the bodies beside. Nobody sees that, but all lamps around drew all
# shadows anew in every frame, for as long as the dead lay there (#58). So the shadow of such a body follows only on the beat (shade.gd). Whatever throws the body gives the body a shadow as before.
static func lies_calm(e: Enemy) -> void:
	var lies: bool = e.held <= 0 and e.toss_time <= 0 and not e.goals and e.parts[0].linear_velocity.length() < 0.5
	if lies and not e.twins and e.parts.any(func(b: RigidBody3D) -> bool: return not b.sleeping and not b.freeze):
		e.twins = Shade.new(e, 0.02)
		e.add_child(e.twins)
	elif not lies:
		stirs(e)

static func stirs(e: Enemy) -> void:
	if e.twins:
		e.twins.ends()
		e.twins = null

static func end_flight(e: Enemy) -> void:
	if e.goals:
		e.goals = []
		if not e.lands and not e.goes_down and e.parts: # an arm may be in the wall by now, and the zombie would hang there by the arm. The chest is as solid as ever
			e.passes = 0.0

static func fly(e: Enemy, delta: float) -> void:
	var torso := e.parts[0]
	var way := e.toss.normalized()
	e.toss_time -= delta
	e.stuck = e.stuck + 1 if torso.linear_velocity.dot(way) < e.toss.length() * 0.25 else 0 # the zombie's own limbs can hold the zombie back for a moment
	if e.toss_time <= 0 or e.stuck > 2 or e.arena.ray(torso.position, torso.position + way * 0.6, Arena.WORLD): # something is in the way
		if not e.lands and (e.goals.size() > 1 or not e.arena.is_roof(e.goals[0])) and way.y < 0.9 and e.toss_time > 0 and e.detours < 4: # leaving, and not going up already
			e.detours += 1 # a zombie lay on the parapet once and tried forever, and the floor never ended
			var out: Vector3 = e.arena.ways.off_edge(e.position)
			head_for(e, e.arena.ways.over_top(torso.position, e.goals) if not out else [torso.position + out.normalized() * 0.8 + Vector3.UP * 0.5] + e.goals)
		else:
			crash(e, way)
			return
	var to: Vector3 = e.goals[0] - torso.position
	if to.length() < 0.25:
		if e.goals.size() == 1:
			end_flight(e)
			e.toss_time = 0
			if e.lands or e.arena.near(e.position, 1.7).any(func(other) -> bool: return other != e and other in e.met):
				crash(e, way)
			else: # nothing there, so the zombie goes on
				e.shove(way * FLUNG)
				e.speed_before = way * FLUNG
			return
		e.goals.pop_front()
		to = e.goals[0] - torso.position
	e.toss = to.limit_length(FLUNG * delta) / delta
	torso.linear_velocity = e.toss
	if randf() < 0.4:
		e.arena.burst(torso.position, Arena.BLOOD, 8, 0.08).fastest = 3

# A thrown zombie knocks down every zombie in the way, once each. With Dominoes the zombies that were hit fly on, into the next zombie.
static func run_over(e: Enemy, at: Vector3, reach: float, way: Vector3) -> void:
	for other in e.arena.near(at, reach):
		if other in e.met or other.rising > Enemy.RISE * 0.6 or other.thrown or other.clutch:
			continue
		e.met.append(other)
		e.arena.play("plough", other.position, 1.1)
		e.arena.spray(other.middle(), (way + Vector3.UP * 0.4).normalized(), 2.0)
		other.hurt(e.ram if e.ram else 60)
		if other.rising > 0: # still halfway in the grave
			continue
		if other.boss or other.kind == "brute":
			other.stagger(way, 12)
			continue
		var after = null
		if e.arena.has("dominoes"):
			after = e.arena.player.shots.nearest(other.position, 9, [other] + e.get_tree().get_nodes_in_group("enemies").filter(func(o) -> bool: return o.thrown or o.rising > 0))
		if after:
			e.arena.later.push_front([other.get_instance_id(), "throw_to", [[after.position + Vector3.UP * (0.5 if after.crawling else 1.1)], (e.ram if e.ram else 60) * 2, false]])
		else:
			e.arena.later.push_front([other.get_instance_id(), "launch", [way + e.random_direction() * 0.5, 7]])

# The end of a throw: the zombie stops dead, and whatever the zombie hit gives way.
static func crash(e: Enemy, way: Vector3) -> void:
	var torso := e.parts[0]
	var hit: Dictionary = e.arena.ray(torso.position - way * 0.5, torso.position + way * 1.5, Arena.WORLD)
	if not hit: # skimming the floor
		hit = e.arena.ray(torso.position, torso.position + Vector3.DOWN * 0.9, Arena.SOLID)
	var out: Vector3 = hit.normal if hit else Vector3.UP
	e.arena.stains.crater(hit.get("position", torso.position), out, way, not hit.is_empty())
	if hit and absf(out.y) < 0.55: # the wall remembers the body
		e.arena.holes.shot(hit.position - out * 0.05, 0.42 * e.size, way)
	if absf(out.y) < 0.55:
		e.arena.play_for_all("body_wall", hit.position, 0.87, 1)
	else:
		e.arena.play("crater", hit.get("position", torso.position), 0.91)
	end_flight(e)
	e.toss_time = 0
	if e.gear:
		e.gear.slams()
	run_over(e, torso.position + Vector3.DOWN * 0.9, 2.1, way)
	e.arena.later.append([e.get_instance_id(), "smash", [e.impact]])
	e.impact = 0
	e.ram = 0
	for b in e.parts:
		b.linear_velocity = out * randf_range(1.5, 4) + e.random_direction() * 1.5
	torso.collision_layer |= Arena.BODY
	torso.collision_mask |= Arena.BODY
	e.speed_before = torso.linear_velocity

# Dragged into a wall by a chain. Some zombies leave a crater, zombies right behind only a stain.
static func slam_into(e: Enemy, way: Vector3) -> void:
	var hit: Dictionary = e.arena.ray(e.parts[0].position - way * 0.3, e.parts[0].position + way * 1.2, Arena.WORLD)
	if not hit:
		return
	if Engine.get_physics_frames() - slammed > 7:
		slammed = Engine.get_physics_frames()
		e.arena.stains.crater(hit.position, hit.normal, way, true)
		e.arena.play_for_all("body_wall", hit.position, 0.95)
	else:
		e.arena.play("collision", hit.position, 0.9)
		e.arena.spray(hit.position + hit.normal * 0.2, (way.bounce(hit.normal) + hit.normal).normalized(), 2.5)
		for i in 3:
			e.arena.splat(hit.position + e.random_direction() * 0.4 * (Vector3.ONE - hit.normal.abs()), hit.normal, randf_range(0.6, 1.3))
	for b in e.parts:
		b.linear_velocity = hit.normal * randf_range(0.5, 2) + e.random_direction()
	e.speed_before = Vector3.ZERO

# What the wall does to the zombie. The zombie bursts a moment later, because there are rarely fewer than two zombies on the chain.
static func smash(e: Enemy, hurts: int) -> void:
	var was_alive := e.health > 0
	e.hurt(hurts)
	e.recent = 0 # or the zombie would burst right now
	if e.health > 0:
		return
	if was_alive:
		e.shove(Vector3.UP * 2)
	if not e.burst and hurts >= e.max_health * Enemy.OVERKILL:
		e.arena.later.append([e.get_instance_id(), "blow_apart", [0.65]])

# Thrown at you by another one.
static func hurl(e: Enemy, speed_now: Vector3, hurts: int) -> void:
	e.held = 0
	end_flight(e)
	e.toss_time = 0
	e.resting = 0
	e.thrown = e.health > 0
	e.hurled = hurts
	e.impact = e.max_health / 4 if e.health > 0 else 0
	for b in e.parts:
		b.linear_velocity = speed_now
		b.angular_velocity = e.random_direction() * 5
		b.sleeping = false
	e.speed_before = speed_now

static func grab(e: Enemy, at: Vector3) -> void:
	if e.boss:
		e.slow = Enemy.HELD_TIME
		return
	e.unearth()
	e.limp()
	e.touched = Enemy.HELD_TIME + 2.5
	e.follows = false
	e.held = Enemy.HELD_TIME
	e.thrown = true
	end_flight(e)
	e.ram = 0
	e.resting = 0
	e.held_at = at
	e.spin = e.random_direction() * randf_range(1.5, 8)
	e.orbit = e.random_direction() * randf_range(0.6, 2.2)
	e.orbit_axis = e.random_direction()
	e.orbit_speed = randf_range(0.6, 3) * [-1, 1].pick_random()
	e.shove(Vector3.UP * randf_range(2, 5)) # not all at once

# The opposite of limp: the parts stop being physical objects, wherever the parts are.
static func gather(e: Enemy) -> void:
	stirs(e)
	e.velocity = e.parts[0].linear_velocity
	for i: int in [Enemy.HIPS] + range(e.pieces.size()): # what others hang from comes first
		var piece := e.pieces[i]
		if piece.has("part"):
			piece.node.reparent(piece.home)
			piece.erase("part")
			piece.erase("link")
			piece.erase("muscle")
	for b in e.parts:
		b.queue_free()
	for j in e.joints:
		j.queue_free()
	e.parts.clear()
	e.joints.clear()
	e.sinews = null

static func end_rouse(e: Enemy) -> void:
	e.rouse.lets_go()
	e.rouse = null
	e.getting_up = 0
	for i in e.own:
		if i != Enemy.HIPS:
			e.pieces[i].node.position = e.pieces[i].at

# The zombie gets up (getup.gd). With a time, the body parts only swing back into place for so long.
static func stand(e: Enemy, time := 0.0) -> void:
	var floor_hit: Dictionary = e.arena.ray(e.parts[0].position, e.parts[0].position + Vector3.DOWN * 6, Arena.SOLID | Arena.ROOF) # so far down, because the zombie may hang over the edge of a hole in the ceiling
	if not floor_hit: # the zombie hangs in the edge of the floor, right under the player
		slips_through(e)
		return
	if e.arena.shell and floor_hit.collider == e.arena.shell.roof: # the zombie lies on top of the ceiling, where the player would never find the zombie
		e.arena.shell.drop(e.arena.cell_of(floor_hit.position), Vector3(0.01, -1, 0))
		e.resting = 0
		return
	e.set_hull()
	if time > 0:
		e.position = floor_hit.position
	else:
		e.rouse = GetUp.new(e, floor_hit.position)
	gather(e) # after moving, so the parts stay where the parts lie
	e.reset_physics_interpolation()
	e.velocity = Vector3.ZERO
	if time > 0:
		e.standing = e.create_tween().set_parallel()
		for piece in e.pieces:
			if not piece.has("gone"):
				e.standing.tween_property(piece.node, "transform", piece.get("rest", piece.node.transform), time)
	e.hull.disabled = false
	e.thrown = false
	e.soft = false
	e.ram = 0
	e.getting_up = maxf(time, 0.01)
	e.think = 0

# Whether a zombie that was thrown at the player meets the player.
static func hits_player(e: Enemy) -> void:
	var me = e.arena.player
	if e.parts.any(func(b: RigidBody3D) -> bool: return Vector2(b.position.x - me.position.x, b.position.z - me.position.z).length() < 0.75 and b.position.y > me.position.y - 0.2 and b.position.y < me.position.y + 2):
		if me.dodged > me.DODGE.safe:
			me.hurt(e.hurled, e.position)
			me.velocity += e.speed_before.normalized() * 8 + Vector3.UP * 3
			e.arena.play("collision")
			e.shove(e.speed_before * 0.25 + Vector3.UP * 2)
		else: # the zombie goes on without the player, towards any zombie behind the player
			e.ram = maxi(e.max_health / 2, 1)
			e.soft = true
			e.met = [e]
		e.hurled = 0

# On two feet again, whatever the zombie was doing, whatever has hold of the zombie and wherever the zombie is stuck. The caller then puts the zombie somewhere else.
static func recovers_fully(e: Enemy) -> void:
	e.limp() # which ends nearly everything there is
	if e.parts:
		gather(e)
	e.taken_over()
	for i in e.own if e.pieces.size() >= e.own else 0:
		if not e.pieces[i].has("gone"):
			e.pieces[i].node.transform = Transform3D(Basis.IDENTITY, e.pieces[i].at)
	if e.standing:
		e.standing.kill()
	if e.frozen > 0:
		e.tint()
	e.clutch = null
	e.upset = null
	e.stake = null
	e.volts = null
	e.rouse = null
	e.set_physics_process(true)
	e.glides()
	for what: String in ["frozen", "held", "toss_time", "impact", "hurled", "ram", "reeling", "pinned", "harks", "lost", "kept", "peeks", "below", "blends", "spared", "resting", "slow"]:
		e.set(what, 0)
	for what: String in ["thrown", "soft", "lurks", "dragged"]:
		e.set(what, false)
	e.sliding = Vector3.ZERO
	e.goals = []
	e.slipping = {}
	e.remove_meta("goes")
	e.vaults = Vector3.ZERO
	e.called = Vector3.INF
	e.push = Vector3.ZERO
	e.strike = 9.0
	e.think = 0.0
	e.spots.fill(Vector3.INF)
	e.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * e.size), Vector3.ZERO)
	e.collision_layer = Arena.ENEMY
	e.collision_mask = Arena.SOLID | Arena.FENCE
	e.hull.disabled = false
	e.set_hull()
