extends RefCounted
# How enemies die: the last moments on both feet (`last_moments`), half out of the grave, off the tower, and in the wave of a KABOOM, where an enemy burns,
# turns black and is hurled against a wall. And how a body goes away in the end (`rot_away`). `die` in enemy.gd says which of the deaths happens.
# Every function takes the enemy. Call the enemy's own function where enemy.gd has one of the same name (wounds.gd says why).

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Wounds := preload("res://game/wounds.gd")

# Dead, but still standing.
static func last_moments(e: Enemy, delta: float) -> void:
	e.dying -= delta
	var t: float = 1 - maxf(e.dying, 0) / Enemy.DEATHS[e.death]
	var off: Vector3 = e.position - e.arena.player.position
	off.y = 0
	off = off.normalized()
	e.velocity = Vector3(0, e.velocity.y - 18 * delta, 0)
	e.jolt = e.jolt.lerp(Vector3.ZERO, 0.08)
	e.drip_time -= delta
	if e.drip_time <= 0:
		e.drip_time = 0.1
		e.arena.stains.drip(e.position + Vector3(randfn(0, 0.15), 0.3, randfn(0, 0.15)), 0.4)
	match e.death:
		"torch": # runs about blindly, beating at the flames, and then the legs give way
			if is_instance_valid(e.fire_cry):
				e.fire_cry.global_position = e.middle()
			elif t >= 0.2 and t - delta / Enemy.DEATHS.torch < 0.2 and e.arena.city.kaboom.over_you:
				e.fire_cry = e.arena.play("burning", e.middle(), clampf(e.throat, 0.8, 1.05), 0, e)
			e.spun = lerpf(e.spun, randf_range(-1, 1), 0.06)
			e.rotation.y += (e.spun * 7 + sin(e.dying * 5) * 3) * delta
			e.velocity -= e.basis.z * 4.2 * (1 - t * t)
			e.stride += delta * 13
			e.walk()
			e.turn(0, 0.35 - 0.9 * smoothstep(0.7, 1, t), sin(e.stride * 1.3) * 0.5, 0, 0.35)
			e.turn(1, 0.7, sin(e.stride * 1.9) * 0.6, 0, 0.35)
			for k in 2:
				e.turn(3 + k * 2, 2.2 + sin(e.stride * 1.6 + k * 2.4) * 1.0, 0, (k * 2 - 1) * (0.7 + sin(e.stride * 1.1 + k) * 0.5), 0.4)
				e.turn(8 + k * 2, 0.9 + cos(e.stride * 1.7 + k) * 0.8, 0, 0, 0.4)
		"knees":
			var down := smoothstep(0.05, 0.5, t)
			var bend := 1.65 * down
			var pelvis: Node3D = e.pieces[Enemy.HIPS].node
			pelvis.position = pelvis.position.lerp(Vector3(0, 0.05 + Enemy.THIGH + Enemy.SHIN * maxf(cos(bend), 0.12), 0), 0.5)
			e.turn(Enemy.HIPS, -0.15 * down, 0, 0.05)
			e.turn(0, e.jolt.x - 0.2 - 0.75 * smoothstep(0.6, 1, t), e.jolt.y, e.jolt.z + 0.1)
			e.turn(1, 0.35 - 1.0 * smoothstep(0.4, 0.9, t), 0, e.tilt)
			for k in 2:
				e.turn(2 + k * 2, 0.12, 0, (k * 2 - 1) * 0.12)
				e.turn(7 + k * 2, -bend, 0, 0, 0.5)
				e.turn(3 + k * 2, 0.15 + (0.9 if e.carry == k else 0.0) * (1 - t), 0, (k * 2 - 1) * 0.15, 0.15)
				e.turn(8 + k * 2, 0.3 + (1.3 if e.carry == k else 0.0) * (1 - t), 0, 0, 0.15) # clutches the chest
		"back": # stumbles away from the shot
			e.velocity += off * 2.6 * (1 - t * 0.6)
			e.stride -= delta * 11
			e.walk()
			e.turn(0, 0.45 + e.jolt.x, e.jolt.y, e.jolt.z, 0.3)
			for k in 2:
				e.turn(3 + k * 2, 1.9 - k * 0.4, 0, (k * 2 - 1) * 0.7, 0.25)
				e.turn(8 + k * 2, 0.5, 0, 0, 0.25)
		"spin":
			e.rotation.y += e.spun * 9 * delta * (1 - t * 0.5)
			e.velocity += off * 1.2
			e.stride += delta * 7
			e.walk()
			e.turn(0, -0.3, e.spun * 0.6, e.spun * 0.35, 0.3)
			for k in 2:
				e.turn(3 + k * 2, 0.5, 0, (k * 2 - 1) * 1.1, 0.25)
		"headless": # a few more steps, grabbing at nothing
			e.velocity -= e.basis.z * 1.5 * (1 - t)
			e.stride += delta * 6
			e.walk()
			for k in 2:
				e.turn(3 + k * 2, 1.6 + sin(e.stride * 1.7 + k * 2) * 0.6, 0, (k * 2 - 1) * 0.3, 0.2)
			if randf() < 0.3:
				e.arena.stains.drip(e.position + Vector3(randfn(0, 0.4), 1, randfn(0, 0.4)), 0.35)
	e.move_and_slide()
	if e.dying <= 0:
		e.limp()
		e.shove(e.velocity + (off * 1.8 if e.death == "back" else -e.basis.z * 1.4))

# Killed halfway out of the grave: what's still in the ground stays there, and the rest is a body like any other.
# Returns false if the chest isn't out yet; then whatever does stick out bursts.
static func torn_out(e: Enemy) -> bool:
	var chest_out: bool = e.pieces[0].mesh.global_position.y > e.ground + 0.1
	for i: int in [1, 3, 5, 8, 10, Enemy.HIPS, 2, 4, 7, 9]:
		var piece := e.pieces[i]
		if piece.has("gone"):
			continue
		if piece.mesh.global_position.y < e.ground:
			Wounds.remove_piece(e, i)
		elif not chest_out:
			e.pop(i)
	if chest_out:
		e.rising = 0
	return chest_out

# The zombie is on the way down to the street. The player gets paid for the zombie, and the zombie dies, now or later: some come back (debt.gd).
static func goes_over(e: Enemy) -> void:
	e.arena.Holes.Wreck.lands(e.arena, e.position if not e.parts else e.parts[0].global_position)
	e.goes_down = not e.arena.collapse and (e.arena.debt.over(e) or e.arena.crane != null) # the zombie may be back (debt.gd). From a floor that leans the player sees zombies fall all the way
	if not e.arena.debt.caught(e): # or lands on a car
		e.arena.city.street.takes(e)
	if e.health > 0 and not e.arena.collapse:
		e.plummets = true
		e.kick = e.parts[0].linear_velocity if e.parts else e.velocity
		var had := [e.arena.cash, e.arena.score, e.arena.best, e.arena.player.edge.owed, e.arena.crane.owed if e.arena.crane else 0]
		var hangs: bool = e.arena.player.edge.how != "" # the player, from the edge: down there the player needs to see, and the player hears the zombie fall
		var evicted: bool = e.arena.has("evict") and not e.came_back and not (e.arena.crane and e.arena.crane.falling) # once each, and a corner that drops isn't your doing
		if not e.unpaid:
			if e.arena.crane:
				e.arena.crane.goes_down()
			if e.arena.job and not e.arena.job.done and e.arena.is_ours(e):
				e.arena.job.went_over(e)
			if e.arena.has("chute"):
				e.arena.player.knacks.loads()
			if evicted:
				if e.points and (not e.arena.goal or e.arena.goal.pays(e)): # what a coffin promised, but not for enemies who come without end
					if not hangs:
						e.arena.hud.announce("EVICTED")
					e.arena.earn(Enemy.EVICTION.pays, true)
				e.arena.player.mend(Enemy.EVICTION.heals)
		e.arena.only_here(e.die)
		if e.unpaid:
			e.arena.cash = had[0]
			e.arena.score = had[1]
			e.arena.best = had[2]
			e.arena.player.edge.owed = had[3]
			if e.arena.crane:
				e.arena.crane.owed = had[4]
	if not e.goes_down or not e.parts:
		e.queue_free()

# The wave gets here. The zombie catches fire, turns black and is hurled along, each zombie in a different way. Behind a wall the zombie is only knocked
# down. The wave throws bosses back, and costs a boss a third of the boss's health.
static func swept(e: Enemy, way: Vector3) -> void:
	var fire = e.arena.city.kaboom
	if e.health <= 0: # one of the dead
		for b in e.parts:
			if not b.freeze:
				b.sleeping = false
				b.apply_central_impulse((way * randf_range(7, 15) + Vector3.UP * randf_range(2, 6)) * b.mass)
		return
	fire.kindle(e, 9.0 if not e.boss else 5.0)
	fire.flame(e.middle(), 0.3 * e.size, 14)
	e.skin.emission = Color("ff4a08")
	e.skin.emission_energy_multiplier = 0.25 # hardly, so the zombie is a black shape before the fire
	e.blacken()
	if e.boss:
		e.excite(0.0) # the wave knocks the frenzy out of the boss
		e.chief.sure = true
		e.hurt(e.max_health / 3)
		e.chief.sure = false
		if e.health > 0:
			e.push = way * 15
			e.reeling = 0.9
			e.strike = 9.0
			e.attack = maxf(e.attack, 1.4)
		return
	e.sliced = true # enough happens to the zombie
	e.burst = true
	e.blown = true
	var roll := randf()
	e.kick = way * randf_range(8, 20) / e.size + Vector3.UP * randf_range(5, 10)
	var lee: Dictionary = e.arena.ways.shelter(e.position, -way, false)
	if lee and lee.position.distance_to(e.position) < 4.5: # right behind the wall
		e.kick = way * 3 + Vector3.UP * 2.5
	elif roll < 0.3: # apart at every joint
		e.shattered = true
	elif roll < 0.5 and can_torch(e): # still standing
		e.torch = true
		e.kick = Vector3.ZERO
	e.held = 0
	e.toss_time = 0
	Ragdoll.end_flight(e)
	e.hurt(e.max_health * 4)
	if e.parts and not e.torch:
		e.shove(e.kick) # the zombie may have been in the air already
		for b in e.parts:
			b.angular_velocity = e.random_direction() * (14 if e.shattered else 7)
			b.linear_velocity += e.random_direction() * (4.0 if e.shattered else 0.8)
		if e.shattered:
			e.arena.spray(e.middle(), way, 2.5)

static func blacken(e: Enemy) -> void:
	if e.arena.coop and not e.arena.quiet and not e.arena.apart:
		e.arena.coop.net.tell("charred", [e.tag])
	var chars := e.create_tween()
	chars.tween_property(e.skin, "albedo_color", Arena.CHAR.lerp(Color.WHITE, 0.3 if e.boss else 0.0), 0.45)
	if not e.boss:
		chars.tween_callback(burn_clothes.bind(e))
	chars.tween_property(e.skin, "emission_energy_multiplier", 0.05 if not e.boss else 0.0, 0.8)

# Whether the zombie can run about in flames before the zombie drops.
static func can_torch(e: Enemy) -> bool:
	return e.pieces.size() >= e.own and e.rising <= 0 and not e.parts and not e.crawling and not e.brood and not e.slams and not e.boss and not e.stake and e.frozen <= 0 and e.toppling <= 0 and e.getting_up <= 0 and not e.upset

static func burn_clothes(e: Enemy) -> void:
	if is_instance_valid(e.rags):
		e.rags.hide()
	for piece in e.pieces:
		for extra in piece.mesh.get_children():
			if extra is MeshInstance3D and extra not in e.eyes:
				extra.material_override = Arena.burnt

# Flung against a wall by the wave. The zombie leaves a hole in the wall.
static func meets_wall(e: Enemy, way: Vector3) -> void:
	e.smashed = true
	var torso := e.parts[0]
	var hit: Dictionary = e.arena.ray(torso.position - way * 0.5, torso.position + way * 1.6, Arena.WORLD)
	if not hit:
		e.arena.play("thud", e.position)
		return
	e.arena.stains.crater(hit.position, hit.normal, way, true)
	e.arena.spray(torso.position, hit.normal, 2.4)
	e.arena.city.kaboom.flame(torso.position, 0.24, 20)
	if e.arena.city.kaboom.over_you:
		e.arena.play("body_wall", hit.position, 0.82)
	e.arena.later.append([e.get_instance_id(), "pop", [[1, 3, 5].pick_random()]])

# The dead sink into the floor.
static func rot_away(e: Enemy) -> void:
	Ragdoll.stirs(e)
	e.arena.memory.bury(e)
	e.remove_from_group("bodies")
	e.set_physics_process(false)
	var sink := e.create_tween().set_parallel()
	for b in e.parts:
		b.collision_layer = 0
		b.freeze = true
		Arena.shadeless(b) # or all lamps around draw all shadows anew for as long as the body sinks: 7,000 instead of 1,000 once a whole crowd sinks (#58)
		sink.tween_property(b, "position:y", b.position.y - 0.8, 1.0)
	sink.chain().tween_callback(e.queue_free)
