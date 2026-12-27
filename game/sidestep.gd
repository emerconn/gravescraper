extends RefCounted
# Dodging at the last moment. An enemy that has begun a blow can't take the blow back, so if the player is gone when the blow lands, the enemy goes on without the player
# and takes all the enemies in the way along (headlong.gd). There's nothing to see on the display for the dodge and nothing to earn: the prize is the body
# that flies, and the player chooses where the body goes by where the player stood and which way the player stepped. A dodge too early is only a dodge.
# player.gd asks `coming` before player.gd does anything else, because a dodge also shoves any enemy nearby, which would spoil the blow.

const Arena := preload("res://game/arena.gd")
const Headlong := preload("res://game/headlong.gd")
const WINDOW := 0.22 # seconds before the blow lands
const BEHIND := 0.32 # and one you can only hear
const LEAPS := 0.26 # a parasite is in the air for less than half a second
const LANDS := 0.06 # after `wind_up`, when `slam` comes (enemy.gd)
const SLIP := 0.075 # seconds in which only the player's head has moved, and the blow goes past the player's eyes
const UNDER := 0.17 # and how long an enemy takes to clear the player, if the player dodges right at the enemy
const BESIDE := 0.95 # metres from the player's middle to where the enemy goes by

static var under := false # the last one went over you

# Whatever is about to hit you: zombies in the middle of a blow, a parasite in the air, acid.
static func coming(p: CharacterBody3D) -> Array:
	var a: Node3D = p.arena
	var all := []
	for e in a.get_tree().get_nodes_in_group("enemies"):
		if e.giant or e.health <= 0 or e.rising > 0 or e.parts or e.clutch or not e.lives_here():
			continue
		if e.upset: # one that jumps at you from the edge is as good as a blow
			if "on_you" in e.upset and e.upset.mood == "lands" and e.upset.on_you and not e.upset.struck and e.upset.secs() * 0.5 - e.upset.t < WINDOW:
				all.append(e)
			continue
		var off: Vector3 = p.position - e.position
		if absf(off.y) > 2:
			continue
		if e.kind == "leech":
			if e.flying and e.leaping and off.length() < e.velocity.length() * LEAPS + e.LEAP.reach and e.velocity.dot(off) > 0:
				all.append(e)
			continue
		var left: float = e.wind_up + LANDS - e.strike
		if left > 0 and left <= (BEHIND if a.out_of_view(e.position) else WINDOW) and Vector2(off.x, off.z).length() < e.MELEE_RANGE * e.size * 1.25:
			all.append(e)
	for orb in a.get_tree().get_nodes_in_group("acid"):
		if orb.at_enemies:
			continue
		var off: Vector3 = p.position + Vector3.UP * 1.1 - orb.position
		var ahead: float = off.dot(orb.velocity.normalized())
		if ahead > -0.3 and ahead < orb.velocity.length() * WINDOW + 0.4 and (off - orb.velocity.normalized() * ahead).length() < 1.0:
			all.append(orb)
	return all

# Which way the player goes. Straight to the side the enemy would be out of the player's view before the enemy hits anybody, so the player goes back a little as well: the enemy
# crosses in front of you.
static func step_aside(p: CharacterBody3D, all: Array, move: Vector2) -> Vector2:
	if not all or absf(move.x) < 0.8:
		return move
	var from: Vector3 = p.basis.inverse() * (all[0].position - p.position)
	var aside := Vector2(signf(move.x), 1.0).normalized()
	if from.z > -0.2 or room(p, p.basis * Vector3(aside.x, 0, aside.y), 1.6) < 1.6:
		return move
	return aside

# How far the player can go in the given direction before there's something in the way.
static func room(p: CharacterBody3D, way: Vector3, most: float) -> float:
	var from := p.position + Vector3.UP * 0.7
	var hit: Dictionary = p.arena.ray(from, from + way * (most + 0.4), Arena.WORLD | Arena.FENCE)
	return most if not hit else maxf(from.distance_to(hit.position) - 0.4, 0)

# You're on your way. to: which way you went.
static func past(p: CharacterBody3D, all: Array, to: Vector3) -> void:
	under = false
	if not all:
		return
	p.slip = SLIP
	var helped: bool = "dance" in p.perks # with the player's hand in the enemy's back the enemy flies, whatever the kind
	var goes := room(p, to, 4.0)
	for threat in all:
		var way: Vector3 = (p.position - threat.position) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 0.1 else -threat.basis.z
		if threat.is_in_group("acid"):
			threat.missed = true
		elif threat.boss or threat.kind == "gargoyle" and threat.crust > 0: # nothing carries bosses or a gargoyle in a stone crust along
			pass
		elif threat.kind == "leech":
			threat.misses()
		elif threat.slams:
			threat.headlong = true # brute.gd: the brute goes after the brute's own fist
		elif threat.crawling:
			threat.launch(way, 5)
		else:
			if threat.upset: # the enemy was on the way down at the player from the wall
				threat.upset.ends()
			var dives: bool = threat.kind == "runner" or helped
			var over: bool = dives and way.dot(to) < -0.75 and goes > 1.0 # the player goes in under the enemy
			if over:
				under = true
				p.slip = UNDER
			else:
				way = clear_of(threat, p, way, to, goes, dives)
			Headlong.new(threat, way, dives, Headlong.PUSHED if helped else 1.0, over)
	feel(p, all[0], to)

# The enemy's way, turned only as little as needed to go by next to the player and not through the player, wherever the player is going and however far the player gets.
static func clear_of(threat: Node3D, p: CharacterBody3D, way: Vector3, to: Vector3, goes: float, dives: bool) -> Vector3:
	var off: Vector3 = (p.position - threat.position) * Vector3(1, 0, 1)
	var hand := 1.0 if threat.basis.x.dot(p.basis.x) * (threat.blow * 2 - 1) > 0 else -1.0
	var best := way
	var most := 0.0
	for k in 16:
		for side: float in [hand, -hand]:
			var turned := way.rotated(Vector3.UP, side * k * 0.07)
			var least := INF
			for n in 20: # the next 0.6 seconds
				var t := n * 0.03
				var you := off + to * minf(maxf(t - SLIP, 0) * 12.0 + t * 3, goes)
				least = minf(least, (turned * (Headlong.DIVES.fast * t if dives else 5.2 * t + 0.5 * minf(t / 0.1, 1)) - you).length())
			if least >= BESIDE:
				return turned
			if least > most:
				most = least
				best = turned
	return best

# An enemy that the player runs into on the way is pushed aside, once, and never ends up around the player's eyes.
const APART := 0.78

static func shoulder(p: CharacterBody3D) -> void:
	for e in p.arena.near(p.position, 1.1):
		if e.boss or e.slams or e.parts or e.upset or e.rising > 0 or e.kind == "leech" or e.pieces.size() < 11 or e.held > 0 or e.clutch:
			continue
		var off: Vector3 = (e.position - p.position) * Vector3(1, 0, 1)
		if off.length() > APART or absf(e.position.y - p.position.y) > 1:
			continue
		var side: Vector3 = off - p.dodge_way * off.dot(p.dodge_way)
		var away: Vector3 = (side.normalized() if side.length() > 0.05 else p.basis.x) + p.dodge_way * 0.4
		e.move_and_collide(away.normalized() * (APART - off.length()))
		if e.get_instance_id() not in p.jarred:
			p.jarred.append(e.get_instance_id())
			e.stagger(away, 7)
			p.arena.play("side_brush", e.middle())
			p.shake = maxf(p.shake, 0.35)

# How close the blow was. The player's head goes one way and the enemy's hand the other, the air of the blow goes past the player's ears, and a drop or two gets on
# the player's eyes. Every movement goes through the springs, so the view movement slider turns the movement down.
static func feel(p: CharacterBody3D, threat: Node3D, to: Vector3) -> void:
	var a: Node3D = p.arena
	var eye: Transform3D = p.camera.global_transform
	var seen := eye.affine_inverse() * (threat.position + Vector3.UP * 1.3)
	var side := 1.0 if seen.x > 0 else -1.0
	var step := p.basis.inverse() * to
	if absf(step.x) > 0.3:
		side = -signf(step.x)
	if under: # down, with the player's eyes on the enemy's belly
		p.peer.duck()
		p.neck.speed += Vector3(5.5, 0, side * 1.2)
		p.arms.speed += Vector3(0, -1.6, 1.2)
		p.shake = maxf(p.shake, 0.5)
		a.play("coat_over", eye * Vector3(0, 0.6, -0.4), 1.0, 0, threat)
		a.hud.eyes.land(Vector2(a.hud.eyes.wide * randf_range(0.35, 0.65), randf_range(0.05, 0.3)), randf_range(0.015, 0.03), 0.8, Vector2(0, 0.08))
		return
	p.neck.speed += Vector3(1.4, side * 0.8, side * 3.4) # away from the enemy
	p.body.speed += Vector3(-side * 1.5, -1.1, 0.7)
	p.arms.speed += Vector3(-side * 0.9, 0.5, 0.8)
	p.wrist.speed += Vector3(1.5, side * 2.2, side * 3.0)
	p.shake = maxf(p.shake, 0.45)
	var at := eye * Vector3(side * 0.3, 0.05, -0.35)
	if threat.is_in_group("acid"):
		a.play("acid_past", at)
	elif threat.kind == "leech":
		a.play("leech_past", at)
	else:
		a.play("ear_claws", at)
	var across := eye.basis * Vector3(-side, -0.35, 0.15)
	var air = a.burst(eye * Vector3(side * 0.45, 0.16, -0.5), Color("8d9296"), 9, 0.007)
	air.shine = 0
	air.direction = across
	air.spread = 14
	air.slowest = 5
	air.fastest = 9
	air.gravity = 0
	air.life = 0.16
	air.smallest = 0.4
	var sheds: Color = Color("a6ff3a") if threat.is_in_group("acid") else Color("8a0c0c")
	var drops = a.burst(eye * Vector3(side * 0.4, 0.14, -0.45), sheds, 10, 0.016)
	drops.direction = across
	drops.spread = 30
	drops.slowest = 2
	drops.fastest = 5
	drops.life = 0.3
	if not threat.is_in_group("acid"):
		for k in 2: # and what lands on the player's eyes
			a.hud.eyes.land(Vector2(a.hud.eyes.wide * (0.5 + side * randf_range(0.2, 0.42)), randf_range(0.22, 0.75)), randf_range(0.012, 0.026), 0.8, Vector2(-side, 0.3) * randf_range(0.03, 0.1))
