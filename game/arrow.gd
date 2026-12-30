extends Node3D
# An arrow or a bolt: the arrow flies, drops, goes through as many enemies as the arrow can and stays stuck in whatever stops the arrow.
# Walk over an arrow to have the arrow back, once the enemy the arrow is stuck in is dead.

const Arena := preload("res://game/arena.gd")
const Stake := preload("res://game/stake.gd")
const Trail := preload("res://game/trail.gd")
const MOST := 40 # lying about at once
const DEEP := 0.24 # how far the arrow goes in
const DROP := 7.0

static var looks := {} # made once

var arena: Node3D
var gun: Dictionary # the gun that shot the arrow
var stats: Dictionary # what the arrow does, at the strength the arrow was shot with
var velocity := Vector3.ZERO
var bolt := false
var pierce := 0
var done: Array = [] # the enemies the arrow went through
var life := 5.0
var stuck := false
var stuck_in: Node3D # a zombie, or null for a wall
var lit := 5.0 # seconds a burning arrow goes on, once the arrow is stuck
var look_again := 0.4
var chain: Node3D # what the arrow pulls along, if anything (chain.gd)
var by: Node3D # the friend who shot the arrow, and then the arrow does nothing to any enemy here
var from_friend := false
var ribbon: Trail3D

static func looking(is_bolt: bool, tail: Color) -> Mesh:
	var key := [is_bolt, tail]
	if key not in looks:
		var root := Node3D.new()
		var long := 0.46 if is_bolt else 0.8
		var thick := 0.022 if is_bolt else 0.014
		root.add_child(Arena.mesh_box(Vector3(thick, thick, long), Arena.matte(Color("6b4a2a")), Vector3(0, 0, long / 2)))
		root.add_child(Arena.mesh_box(Vector3(thick * 1.9, thick * 1.9, 0.05), Arena.matte(Color("b9c0c8")), Vector3(0, 0, 0.01)))
		var tip := Arena.mesh_box(Vector3(thick * 1.7, thick * 1.7, thick * 1.7), Arena.matte(Color("dfe5ea")), Vector3(0, 0, -0.018))
		tip.rotation = Vector3(0.7, 0.7, 0)
		root.add_child(tip)
		for k in 3: # feathers
			var fin := Arena.mesh_box(Vector3(0.003, 0.04, 0.09), Arena.glow(tail, 0.6), Vector3(0, 0, long - 0.07) + Vector3(0, 0.022, 0).rotated(Vector3.BACK, k * TAU / 3))
			fin.rotation.z = k * TAU / 3
			root.add_child(fin)
		looks[key] = Arena.merge(root).mesh
		root.free()
	return looks[key]

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = looking(bolt, Color(stats.glow))
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	pierce = stats.get("pierce", 0)
	if stats.has("tnt"):
		for at: Vector2 in [Vector2(-0.024, 0.02), Vector2(0.024, 0.02), Vector2(0, -0.026)]:
			add_child(Arena.mesh_box(Vector3(0.034, 0.034, 0.15), Arena.matte(Color("b3261a")), Vector3(at.x, at.y, 0.16)))
		add_child(Arena.mesh_box(Vector3(0.088, 0.078, 0.016), Arena.matte(Color("17181b")), Vector3(0, 0, 0.16)))
	if stats.has("burns"):
		add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.1), Arena.glow(Color("ff7a1a"), 3), Vector3(0, 0, 0.08)))
	if stats.has("seeks"):
		for k in 3:
			var fin := Arena.mesh_box(Vector3(0.006, 0.1, 0.17), Arena.matte(Color("0c0c10")), Vector3(0, 0, 0.7) + Vector3(0, 0.05, 0).rotated(Vector3.BACK, k * TAU / 3))
			fin.rotation.z = k * TAU / 3
			add_child(fin)

func _physics_process(delta: float) -> void:
	if stuck:
		wait(delta)
		return
	life -= delta
	if life <= 0:
		queue_free()
		return
	velocity += arena.lean.down * DROP * delta
	if stats.has("seeks") and not chained():
		arena.player.smith.steer(self, delta)
	if stats.has("burns") and not from_friend: # friends get to see that anyway
		arena.city.kaboom.flame(position, 0.13, 3)
	var step := velocity.length() * delta
	var dir := velocity.normalized()
	var found: Dictionary = arena.player.shots.trace(dir, 99, position, step)
	for hit: Dictionary in found.dead:
		if hit.collider not in done:
			done.append(hit.collider)
			if not from_friend:
				arena.player.shots.maul([hit], stats, dir)
			# A body lying against something stops the arrow. A body that is only in the way doesn't.
			if hit.has("piece") and arena.ray(hit.position, hit.position + dir * 0.9, Arena.WORLD) and stays_in(hit, dir):
				return
	for hit: Dictionary in found.hits:
		if hit.collider in done:
			continue
		done.append(hit.collider)
		var wall := Stake.behind(arena, hit, dir) if bolt else {}
		if from_friend:
			if wall: # the enemy will be pinned with a separate arrow in a moment
				queue_free()
				return
			if hit.collider.kind == "crow":
				continue
			if pierce <= 0 and stays_in(hit, dir):
				return
			pierce -= 1
			continue
		if wall: # through the enemy and into the wall, and the enemy lives through the shot
			hit.collider.spared = maxi(int(hit.collider.max_health * Stake.KEEPS), 1)
		arena.player.shots.arrow_hits(hit, gun, stats, dir)
		hit.collider.spared = 0
		if wall and hit.collider.health > 0 and not hit.collider.parts:
			Stake.new(self, hit.collider, wall, dir)
			settled()
			return
		if hit.collider.kind == "crow": # a crow is too small to stop an arrow
			continue
		if pierce <= 0 and stays_in(hit, dir):
			return
		pierce -= 1
	if found.wall and chained() and chain.glances(self, found, dir):
		return
	if found.wall and found.what.has_meta("bell"): # off the bell, and down
		position = found.end + found.normal * 0.06
		velocity = velocity.bounce(found.normal) * 0.12
		return
	if found.wall:
		arena.play("shaft", found.end, 0.84 if bolt else 1.0, 2)
		if not from_friend and arena.worm.shot(found.what, found.end, stats.damage, dir): # the arrow is eaten
			queue_free()
			return
		if not from_friend:
			arena.burst(found.end, Color("c9b48a"), 6)
			arena.wears_down(found.what, found.end, stats.damage)
		stick({position = found.end, normal = found.normal}, dir)
		return
	if not ribbon and not chained(): # a chain glows enough
		ribbon = Trail.behind(self, Vector3.ZERO, "fire", {wide = 0.2, lasts = 0.16}) if stats.has("burns") else Trail.behind(self, Vector3.ZERO, "steel", {wide = 0.075, across = 3.0, lasts = 0.16, paint = stats.glow})
		arena.game.add_child(ribbon)
	position += dir * step
	look_at(position + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)

# The arrow is stuck in something, and won't come out alone.
func settled() -> void:
	if ribbon:
		ribbon.ends()
	life = arena.player.smith.FUSE * 1.1 if stats.has("tnt") else 40.0
	if stats.has("tnt") and not from_friend:
		arena.player.smith.lay(self, stats)

# The arrow stays in the part that was hit. If the arrow met only the room around the body, or the part has come off, the arrow stays in the nearest part.
# When nothing of the enemy is left the arrow flies on, so the player finds the arrow further back. Such arrows were gone for good once.
func stays_in(hit: Dictionary, dir: Vector3) -> bool:
	var e = hit.collider
	if e.is_queued_for_deletion():
		return false
	if not hit.has("piece") or e.pieces[hit.piece].has("gone"):
		var inside: Vector3 = hit.position + dir * DEEP
		var there: Array = range(e.pieces.size()).filter(func(i: int) -> bool: return not e.pieces[i].has("gone"))
		if not there:
			return false
		var far := func(i: int) -> float: return e.pieces[i].mesh.global_position.distance_squared_to(inside)
		hit.piece = there.reduce(func(best: int, i: int) -> int: return i if far.call(i) < far.call(best) else best)
		var middle: Vector3 = e.pieces[hit.piece].mesh.global_position
		hit.position = middle + (inside - middle).limit_length(0.1 * e.size) - dir * DEEP
	stick(hit, dir)
	return true

func stick(hit: Dictionary, dir: Vector3) -> void:
	stuck = true
	settled()
	position = hit.position + dir * DEEP * randf_range(0.7, 1.1)
	look_at(position + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
	add_to_group("arrows")
	if chained():
		chain.bites(hit)
	var all := get_tree().get_nodes_in_group("arrows")
	if all.size() > MOST:
		all[0].queue_free()
	if not hit.has("collider"):
		reparent.call_deferred(arena.level)
		return
	stuck_in = hit.collider
	reparent.call_deferred(stuck_in.pieces[hit.piece].mesh) # and the arrow goes where the body part goes

func chained() -> bool:
	return is_instance_valid(chain) and chain.broken < 0

# The player's again when the player walks over the arrow.
func wait(delta: float) -> void:
	if from_friend:
		life -= delta
		if life <= 0 or not chained() and is_instance_valid(by) and by.global_position.distance_to(global_position) < 1.6: # the friend has the arrow back
			queue_free()
		return
	if stats.has("burns") and lit > 0:
		lit -= delta
		arena.player.smith.smoulder(self, delta)
	look_again -= delta
	if look_again > 0:
		return
	look_again = 0.15
	if chained() or stats.has("tnt"):
		return
	if stuck_in and is_instance_valid(stuck_in) and stuck_in.health > 0:
		return
	var me = arena.player
	if (global_position - me.position - Vector3.UP * 0.7).length() > 2:
		return
	var mine: Dictionary = me.loadout.owned(gun.id)
	if mine and not mine.has("away") and mine.reserve < mine.stats.reserve:
		mine.reserve += 1
		arena.play("snatch", null, 1.12, -2)
		queue_free()
