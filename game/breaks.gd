extends RefCounted
# What breaks: a crate or a piece of wall flies apart, what lay on the crate comes down, and an explosion goes off. Only what this game shows and does:
# arena.smash and arena.explode tell the friends first, and every friend's game does the same.

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Floors := preload("res://game/floors.gd")
const Bits := preload("res://game/bits.gd")
const Rites := preload("res://game/rites.gd")
const Chain := preload("res://game/chain.gd")

const BULLETS := ["meat", "masonry", "airburst"] # explosions of single bullets, by the sounds of the explosions. A bullet takes a few blocks out of a wall (`bullet` in holes.gd), and no more than that

var arena: Arena

func _init(from: Arena) -> void:
	arena = from

func break_crate(at: Vector2i, way: Vector3) -> void:
	frees(at, way)
	var middle := arena.cell_center(at.x, at.y)
	var crates: Dictionary = arena.level.get_meta("crates", {}) # {} if the floor isn't dressed yet
	crumble(crates.get(at, []), middle, way, arena.level.position.y, arena.blaze.dark(at))
	crates[at] = []
	middle.y += arena.level.position.y
	arena.play("charred_wood" if at in arena.blaze.cells else "splinter", middle)
	let_fall(AABB(middle - Vector3(Arena.CELL / 2, 0, Arena.CELL / 2), Vector3(Arena.CELL, Arena.CRATE_H, Arena.CELL)), way)

# The way is open where the crate stood, for a crate that broke and for a crate that a rope took away (ballast.gd).
func frees(at: Vector2i, way: Vector3) -> void:
	arena.holes.clears(at, way if way else Vector3.UP)
	arena.map[at] = "."
	arena.grid.set_point_solid(at, false)
	if arena.rig:
		arena.rig.open(at)
	var middle := arena.cell_center(at.x, at.y)
	for shape: CollisionShape3D in arena.level.get_node("solid%d" % Arena.WORLD).get_children():
		if shape.position.is_equal_approx(middle + Vector3.UP * Arena.CRATE_H / 2):
			shape.disabled = true

# The given boxes (from Dressing) stop being drawn in place and fly apart. ground: how high the floor under the boxes is.
func crumble(boxes: Array, middle: Vector3, way: Vector3, ground: float, dark := 1.0) -> void: # dark: less than 1 for what has burnt
	var broken := []
	var lit := [] # the boxes that glow
	for b: Array in boxes:
		var use := Arena.ink(b[2])
		(lit if use[0] == b[2] else broken).append([b[0].scaled_local(b[1]), b[2], use[1]])
		b[1] = Vector3.ZERO # the box may not be drawn yet
		if b.size() > 3:
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), middle))
	broken.sort_custom(func(a: Array, b: Array) -> bool: return a[0].basis.determinant() > b[0].basis.determinant())
	var flying := lit + broken.slice(0, maxi(10 - lit.size(), 4))
	for k in flying.size(): # what glows, whole, then lumps of the biggest parts, and splinters of all parts
		var b: Array = flying[k]
		var size: Vector3 = b[0].basis.get_scale()
		var from: Vector3 = b[0].origin + Vector3.UP * ground
		var look: Material = b[1]
		if k < lit.size():
			arena.burst(from, look.albedo_color, 24)
		else:
			from += b[0].basis * Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))
			size = (size * randf_range(0.5, 0.9)).clamp(Vector3.ONE * 0.05, Vector3(randf_range(0.2, 0.55), randf_range(0.14, 0.34), randf_range(0.2, 0.55)))
			look = Arena.matte((b[2] * [0.65, 0.8, 0.95, 1.1].pick_random() * dark).clamp())
		arena.gib_body(Arena.mesh_box(size, look), Transform3D(b[0].basis.orthonormalized(), from), AABB(-size / 2, size),
			way * randf_range(2, 9) + (from - middle) * randf_range(1, 4) + Vector3.UP * randf_range(1.5, 5), look)
	for k in mini(broken.size(), 3):
		for big: bool in [false, true]:
			var chips := arena.burst(middle + Vector3.UP * (0.3 + k * 0.3), broken[k][2], 16 if big else 30, 0.2 if big else 0.07)
			chips.direction = way + Vector3.UP * 0.6
			chips.spread = 75
			chips.slowest = 1.5
			chips.fastest = 9
			chips.life = 1.1
			chips.smallest = 0.35

# What was on a crate that broke: the stains go with the crate, and whatever lay on, leant on or stuck in the crate comes down.
# ways: where another wall can still hold up a zombie who's nailed there, and skip: what doesn't count, because the wall or crate is going.
func let_fall(crate: AABB, way: Vector3, bodies := true, down_to := crate.position.y, ways: Array = Floors.WAYS, skip := []) -> void:
	arena.stains.sheds(crate, way)
	arena.clots.soon()
	arena.brass.drops(crate)
	var past: Array[RID] = []
	past.assign(skip)
	var about := PhysicsShapeQueryParameters3D.new()
	about.shape = BoxShape3D.new()
	about.shape.size = crate.size + Vector3.ONE * 0.4
	about.transform.origin = crate.get_center()
	about.collision_mask = Arena.BODY | Arena.DEAD
	for hit in arena.get_world_3d().direct_space_state.intersect_shape(about, 200) if bodies else []:
		var b := hit.collider as RigidBody3D
		if not b: # an enemy who dies standing
			continue
		if b.freeze: # nailed to the crate, unless a necromancer is putting the body back together, or the body is nailed to what's next to the crate
			var whose: Enemy = b.get_meta("zombie") if b.has_meta("zombie") else null # a loose arm on the way back to a zombie
			if arena.get_tree().get_nodes_in_group("enemies").any(func(e: Enemy) -> bool: return e is Rites and whose in e.revivals) \
				or ways.any(func(w: Vector2i) -> bool: return not arena.ray(b.position, b.position + Vector3(w.x, 0, w.y) * 0.5, Arena.WORLD, past).is_empty()):
				continue
			b.freeze = false
		b.sleeping = false # bodies that lie still don't notice that the crate is gone
		b.apply_central_impulse((way + Vector3.UP * 2) * b.mass)
	for pile in arena.get_tree().get_nodes_in_group("piles"): # ammo has no layer, so the question above doesn't find ammo
		for b: RigidBody3D in pile.things:
			b.sleeping = b.sleeping and not crate.grow(0.3).has_point(b.position)
	for arrow in arena.get_tree().get_nodes_in_group("arrows"):
		var tip: Vector3 = arrow.global_position
		if arrow.stuck_in or crate.intersects_segment(tip, tip + arrow.global_basis.z * 0.3) == null:
			continue
		drops(arrow, down_to)

# An arrow has nothing to stick in any more.
func drops(arrow: Node3D, down_to: float) -> void:
	if arrow.chained():
		arrow.chain.snap(0 if arrow == arrow.chain.ends[0] else Chain.POINTS)
	var fall := arrow.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var time := sqrt(maxf(arrow.global_position.y - down_to, 0) / 4.9)
	fall.tween_property(arrow, "global_position:y", down_to + 0.03, time)
	fall.tween_property(arrow, "rotation:x", 0.0, time)

# Fireball, flash, sparks, smoke, a scorch mark and a shake.
func show_blast(at: Vector3, reach: float, sound: String) -> void:
	if sound not in BULLETS:
		arena.holes.hits(at, reach * 0.45)
	arena.holes.tears(at, reach)
	arena.blaze.heat(at, reach * 0.9, 0.45 if reach > 3 else 0.12)
	arena.horde.blast(at, reach)
	arena.freefall.blast(at, reach)
	arena.mist.sweep(at, reach * 1.3)
	arena.flutter.blast(at, reach)
	arena.album.bang(at, reach)
	arena.clots.blast = Vector4(at.x, at.y, at.z, reach * 1.2)
	arena.player.edge.blast(at, reach)
	if sound:
		arena.play(sound, at)
	elif reach > 3:
		arena.play("boom", at)
	else: # just after the gun that fired the shot, or the gun drowns the blast out
		arena.get_tree().create_timer(0.05, false).timeout.connect(arena.play.bind("blast", at))
	var big := clampf(reach / 3, 0.6, 1.8)
	# A white heart, a ball that goes from yellow to red to soot as the ball rises, black smoke that the fire lights from inside, and streaks.
	var core := arena.burst(at, Color("fff0c8"), 7, 0.75 * big)
	core.shine = 5
	core.life = 0.13
	core.fastest = 3
	var fire := arena.burst(at, Color("ff7a20"), 24 if reach < 3 else 72, 0.5 * big)
	fire.burns = true
	fire.shine = 3.0
	fire.life = 0.55 if reach < 3 else 0.95
	fire.slowest = 0.5 * reach
	fire.fastest = 2.9 * reach
	fire.damping = 3.8 * reach
	fire.gravity = 2.5
	var smoke := arena.burst(at + Vector3.UP * 0.15 * reach, Color("241f1c"), 14 if reach < 3 else 40, 0.55 * big)
	smoke.smoke = true
	smoke.shine = 0.1 if reach < 3 else 0.3
	smoke.life = 1.1 if reach < 3 else 2.4
	smoke.direction = Vector3.UP
	smoke.spread = 75
	smoke.slowest = 0.5 * reach
	smoke.fastest = 2.0 * reach
	smoke.damping = 2.6 * reach
	smoke.gravity = 1.8
	for p: Bits.Burst in [fire, core, smoke]:
		p.smallest = 0.3
		p.shrinks = true
	core.gravity = 0.0
	var sparks := arena.burst(at, Color("ffb050"), 40, 0.04)
	sparks.shine = 4
	sparks.slowest = 4 * big
	sparks.fastest = 17 * big
	sparks.damping = 5
	sparks.life = 0.8
	arena.bits.flare(at, Color("ff8a30"), 5.0, reach * 0.5, 0.35 if reach < 3 else 0.7)
	if arena.get_tree().get_node_count_in_group("flashes") < 4: # lights cost a lot
		var light := OmniLight3D.new()
		light.position = at + Vector3.UP * 0.4
		light.light_color = Color("ff9a40")
		light.light_energy = 9 * arena.hud.Settings.flashes()
		light.omni_range = reach * 3.5
		light.add_to_group("flashes")
		arena.game.add_child(light)
		var dim := light.create_tween()
		dim.tween_property(light, "light_energy", 0.0, 0.28)
		dim.tween_callback(light.queue_free)
	var ground := arena.ray(at + Vector3.UP * 0.2, at + Vector3.DOWN * reach, Arena.WORLD)
	if ground:
		for i in 4:
			arena.splat(ground.position + Vector3(randfn(0, 0.25), 0, randfn(0, 0.25)) * big, ground.normal, 1.3 * big, Arena.SOOT, 1)
	arena.player.shake = maxf(arena.player.shake, big * clampf(1.3 - at.distance_to(arena.player.position) / 14, 0, 1))
