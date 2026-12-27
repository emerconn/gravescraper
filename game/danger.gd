extends RefCounted
# What's close enough to matter, and what the player can't see coming.
var level := 0.0
var target := 0.0
var scan := 0.0
var beat := 0.0
var breath := 0.0
var lying := 0.0
var steel := 0.0
var girder: Node
var quiet := 0.0
var knock := 0.0
var hush_db := 10.0

func read(arena) -> float:
	var p = arena.player
	var nearest := 0.0
	var crowd := 0.0
	var enemies: Array = arena.get_tree().get_nodes_in_group("enemies")
	for e in enemies:
		var distance: float = e.position.distance_to(p.position)
		if distance >= 16:
			continue
		var near := 1 - smoothstep(1.5, 16, distance)
		nearest = maxf(nearest, near)
		var unseen: bool = not e.sees or not p.camera.is_position_in_frustum(e.position + Vector3.UP * 1.2)
		crowd += near * (0.29 if unseen else 0.09)
	var gun: Dictionary = p.weapon()
	var empty := 0.23 if gun.stats.mag and not gun.ammo else 0.0
	var hurt := maxf(0, 1.0 - float(p.health) / p.max_health)
	var pressure := minf(0.26, enemies.size() * 0.04)
	var exposed := minf(1, nearest + pressure * 3)
	return minf(1, pressure + crowd + nearest * 0.4 + (hurt * 0.36 + empty) * exposed)

# Leave space for the last shot and the weight of the new floor.
func clear(arena) -> void:
	arena.hush(girder)
	quiet = 10.0
	level = 0
	target = 0
	steel = 0

func listen(arena, delta: float, hurt: float) -> void:
	var p = arena.player
	if p.down:
		lying -= delta
		if lying <= 0:
			lying = randf_range(1.36, 2.18)
			arena.play("on_back", null, randf_range(0.77, 1.06))
	else:
		lying = 0
	if arena.is_cleared() and arena.alive <= arena.rush.above.waiting() and not p.down:
		# A parasite can come out of the mystery box after the floor is clear.
		if level > 0:
			clear(arena)
		if quiet > 0:
			quiet -= delta
			if quiet <= 7.8 and quiet + delta > 7.8 and p.stamina >= 0.58:
				if arena.is_dark():
					arena.play("let_go")
				else:
					arena.play("exhale", null, 0.88)
			if quiet <= 2.6 and quiet + delta > 2.6 and not arena.is_dark():
				arena.play("answer", p.position + Vector3.DOWN * 4, 0.9, -1)
		hush_db = 10 + 28 * smoothstep(0, 3, quiet)
		return
	if knock > 0:
		knock -= delta
		if knock <= 0:
			arena.play("wave")
	scan -= delta
	if scan <= 0:
		scan = 0.1
		target = read(arena)
	level = move_toward(level, target, delta * (3.8 if target > level else 0.17))
	# Only what your own body has been through: being hurt, and being out of breath. Never the fight around you (the user).
	var weak := clampf(1 - float(p.health) / p.max_health / 0.6, 0, 1)
	var spent := 1.0 if p.winded else clampf(1 - p.stamina / 0.5, 0, 1)
	var pulse := maxf(hurt, 0.8 * maxf(weak, spent))
	beat -= delta
	breath -= delta
	steel -= delta
	# Hold the player's breath during a shot. Let the breath be heard again in the gap for a reload.
	var firing: bool = p.cooldown > 0 and p.reloading <= 0
	if pulse > 0.21 and beat <= 0:
		beat = randf_range(0.94, 1.06) * lerpf(1.06, 0.42, pulse)
		arena.play("heart", null, 0.86 + pulse * 0.32, lerpf(-21, -8, pulse))
	if not p.down and level > 0.38 and breath <= 0 and not firing and p.stamina >= 0.58 and p.next_breath <= -0.3 and not p.leech:
		breath = lerpf(3.6, 1.8, level) * randf_range(0.78, 1.44)
		var effort := 2.5 if p.reloading > 0 or pulse > 0.3 else 0.0
		arena.play("gasp", null, randf_range(0.77, 0.94) + 0.17 * level, lerpf(-15, -3, level) + effort)
	if target > 0.2 and steel <= 0:
		steel = randf_range(9, 17)
		var below: Vector3 = p.position + Vector3.DOWN * 3 + p.basis.x * randf_range(-3, 3)
		girder = arena.play("cable" if "girder" in arena.heard and randf() < 0.5 else "girder", below, randf_range(0.62, 0.86), 1 + 4 * target)
	hush_db = 10 + level * 14
