extends RefCounted
# No floor may go on because there's an enemy left that the player can't find (the user, 2026-12-26: "there is one enemy that i cannot
# find anywhere"). Every kind of enemy has a separate way out of a place the enemy is stuck in (LOST in enemy.gd and the like), and each
# way has had a hole: an enemy that was limp never got to the way out. So this file doesn't ask what an enemy is doing. One or two are left, and for
# LONG seconds the player has seen no enemy, hurt none and had none near: then each comes out of a grave before the player's eyes, from
# whatever the enemy was in. An enemy the player hasn't met LONG seconds after that, and that isn't any nearer, is gone, and the floor ends.
# Enemies that are meant to be slow are in `counts` and `is_busy`: anything new of that kind needs a line there.

const Arena := preload("res://game/arena.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const FEW := 2
const LONG := 25.0 # seconds
const SEES := 18.0 # metres. Further off in the dark the player may well look at an enemy and not notice the enemy
const NEAR := 6.0 # and an enemy so near counts whichever way the player looks
const LEAST := 5.0 # metres from the player to that grave
const LOOKS := 15 # steps from one look to the next
const STOPPED := 100.0 # an arena.timer longer than this means a test or a film has stopped the clock

var arena: Node3D
var alone := 0.0 # seconds since the player last met an enemy
var had := {} # how much health each had at the last look
var own := 0 # and the player
var sent := {} # enemies this has brought already, and how far from the player each was then

func _init(from: Node3D) -> void:
	arena = from

func step(delta: float) -> void:
	if not counts():
		met()
		return
	if on_your_feet():
		alone += delta
	if Engine.get_physics_frames() % LOOKS:
		return
	var left: Array = arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.health > 0 and not e.is_queued_for_deletion())
	if left.size() + arena.to_spawn > FEW or left.is_empty() and arena.to_spawn <= 0 or arena.player.health < own or left.any(is_busy) or left.any(is_met):
		met()
	own = arena.player.health
	had.clear()
	for e: Node3D in left:
		had[e.get_instance_id()] = e.health
	if alone < LONG or not on_your_feet():
		return
	alone = 0.0
	if arena.to_spawn > 0: # enemies still to come, and nothing lets the enemies in
		arena.rush.left_in = maxi(arena.rush.left_in, arena.to_spawn)
	for e: Node3D in left:
		var id := e.get_instance_id()
		var far: float = e.position.distance_to(arena.player.position)
		if id not in sent:
			brings(e)
			sent[id] = e.position.distance_to(arena.player.position)
			continue
		if far < sent[id] - 2: # the enemy is only slow
			sent[id] = far
			continue
		print("The %s was nowhere to be found, so the floor ends without that enemy" % e.kind)
		if arena.coop and not arena.coop.mine(e):
			arena.coop.take(e)
		e.queue_free() # `uncount` in arena.gd does the rest

func met() -> void:
	alone = 0.0
	sent.clear()

# Whether nothing else decides when this floor is over.
func counts() -> bool:
	return arena.wave > 0 and not arena.next and not arena.over and arena.timer < STOPPED and (not arena.coop or arena.coop.leads()) \
		and not arena.is_dark() and not (arena.goal and not arena.goal.done) and arena.debt.phase == "" and arena.stage.now() not in ["kaboom", "heap", "limbs"] \
		and not (arena.crane and (not arena.crane.is_out() or arena.crane.falling)) and arena.get_tree().get_node_count_in_group("bowing") == 0

# A boss, the rest of the dead, the last enemy while the last enemy screams, and an enemy in the player's fist.
func is_busy(e: Node3D) -> bool:
	return e.boss or e.giant or e.swallows > 0 or e.clutch and arena.player.holds.on.values().has(e.clutch)

# The player, or a friend, can look for enemies and isn't in the middle of something worse.
func on_your_feet() -> bool:
	var p = arena.player
	if arena.coop:
		var there: Dictionary = arena.coop.standing()
		if not there.has(arena.coop.net.me):
			return not there.is_empty()
	return not p.down and p.last.how == "" and p.edge.how == "" and p.flight.how == "" and p.fall.how == ""

func is_met(e: Node3D) -> bool:
	if e.health < had.get(e.get_instance_id(), e.health):
		return true
	var at: Array = [e.position + Vector3.UP * 0.5, e.middle()] if not e.parts else [e.parts[0].position, e.parts[1].position]
	var cam: Camera3D = arena.player.camera
	if arena.coop:
		for id: int in arena.coop.standing(): # where a friend looks nobody here knows, so the distance is the same for all sides
			if id != arena.coop.net.me and at.any(sees.bind(arena.coop.eyes_of(id), (SEES + NEAR) / 2)):
				return true
		if arena.coop.busy:
			return false
	var came: bool = e.get_instance_id() in sent # and spits from the grave. The player only has to turn round
	return at.any(func(p: Vector3) -> bool: return sees(p, cam.global_position, SEES if came or cam.is_position_in_frustum(p) else NEAR))

func sees(at: Vector3, eyes: Vector3, far: float) -> bool:
	return at.distance_to(eyes) < far and arena.ray(eyes, at, Arena.WORLD | Arena.ROOF).is_empty()

# From whatever the enemy is doing, and wherever the enemy is.
func brings(e: Node3D) -> void:
	if arena.coop and not arena.coop.mine(e):
		arena.coop.take(e)
	var at := grave()
	e.storms = true # straight to the player, and no chanting on the way
	match e.kind:
		"crow": # out of the sky
			e.held = 0
			e.arrive()
		"leech":
			e.taken_over()
			for what: String in ["flying", "leaping", "missed", "winding", "dazed", "eats", "held", "rising", "unseen"]:
				e.set(what, 0)
			e.prey = null
			e.host = null
			e.velocity = Vector3.ZERO
			e.ground = at.y
			e.position = at + Vector3.UP * 0.3
			arena.dig(at, 0.8)
		"gargoyle": # the way the gargoyle came the first time
			Ragdoll.recovers_fully(e)
			e.rising = 0.0
			var perch: Vector3 = e.pick_perch() if not e.crawling else Vector3.INF
			if perch == Vector3.INF:
				e.be("ground")
				e.goes_under(at)
			else:
				e.position = perch + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 26 + Vector3.UP * 6
				e.fly_to(perch)
		_:
			Ragdoll.recovers_fully(e)
			if e.kind == "floater":
				e.air = 0.0
				e.fuse = 0.0
			elif e.kind == "brute":
				e.teeter = 0.0
				e.floored = 0.0
				e.kneeling = 0.0
				e.going = Vector3.ZERO
			e.goes_under(at)

# A grave the player looks at, or at least a grave with nothing between the grave and the player. If there's none, the grave with the shortest way.
func grave() -> Vector3:
	var p = arena.player
	var here: Vector3 = p.position
	var cam: Camera3D = p.camera
	if arena.coop:
		var there: Dictionary = arena.coop.standing()
		if there and not there.has(arena.coop.net.me):
			here = there.values()[0]
	var all: Array = arena.spawns.filter(func(s: Vector3) -> bool: return s.distance_to(here) > LEAST)
	if not all:
		return arena.ways.pick_grave(here) if arena.spawns else here
	arena.ways.by_way(all, here)
	if here == p.position:
		var open: Array = all.filter(func(s: Vector3) -> bool: return sees(s + Vector3.UP * 0.7, cam.global_position, SEES))
		for s: Vector3 in open:
			if cam.is_position_in_frustum(s + Vector3.UP):
				return s
		if open:
			return open[0]
	return all[0]
