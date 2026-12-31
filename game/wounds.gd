extends RefCounted
# Losing pieces: what a shot, a blast or a blow takes out of an enemy, which parts come off, and what the loss does to the enemy: without a leg an enemy
# crawls, without a head or a chest an enemy is dead. The dead go on losing pieces (`maul`). gore.gd does the work on the blocks, scars.gd says what bosses lose.
# Every function takes the enemy. enemy.gd has the functions that some enemies do another way (a boss, a parasite, the heap) and calls the functions here,
# so call `e.pop(1)` and never `Wounds.pop(e, 1)` when enemy.gd has the function.

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Gore := preload("res://game/gore.gd")
const Innards := preload("res://game/innards.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Scars := preload("res://game/scars.gd")
const Tint := preload("res://game/tint.gd")
const DENT := Color(0.2, 0.06, 0.13) # what a boot leaves on a face

# Each part but the torso has this chance to come off, whole or in bits.
static func blow_apart(e: Enemy, chance: float) -> void:
	if e.boss:
		return
	e.burst = true
	e.limp(not e.shattered)
	if e.arena.torn_at == Engine.get_physics_frames(): # one bullet through four enemies: the pieces of four bodies in one step make a frame late
		e.arena.later.append([e.get_instance_id(), "scatters", [chance, e.arena.quiet, e.kick]])
	else:
		e.arena.torn_at = Engine.get_physics_frames()
		scatters(e, chance, e.arena.quiet, e.kick)
	e.pours_out(e.pieces[0].mesh.global_position, (e.away() + Vector3.UP * 0.6).normalized(), 2.5)
	e.arena.play("chest", e.position)

static func scatters(e: Enemy, chance: float, quietly: bool, thrown: Vector3) -> void:
	if e.health > 0 or e.raised or not e.parts: # raised again in the meantime
		return
	var was: bool = e.arena.quiet
	e.arena.quiet = quietly
	for i: int in [7, 8, 9, 10, 1, 2, 3, 4, 5]:
		if randf() < (chance if i < Enemy.HIPS else chance * 0.4):
			if randf() < 0.5:
				e.pop(i)
			else:
				e.sever(i, thrown + e.away() * 3 + e.random_direction() * 4 + Vector3.UP * 3)
	if chance < 1 and e.parts and randf() < 0.5: # the body tears in two as well
		e.arena.later.append([e.get_instance_id(), "tear", []])
	var torso := e.pieces[0]
	Gore.carve(torso, Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.15, 0.15)), 0.24)
	if not torso.has("dirty"):
		torso.dirty = true
		e.settle_in_turn.call_deferred(0)
	e.arena.quiet = was

static func tear(e: Enemy) -> void:
	if e.parts and e.health <= 0 and not e.raised:
		var was: bool = e.arena.quiet
		e.arena.quiet = true # the body tears another way on every player's machine
		e.slice(Plane(e.random_direction(), e.pieces[0].mesh.global_position), e.away())
		e.arena.quiet = was

# A deadly headshot. Small guns mostly leave a hole or take a slab off; the more overkill, the more likely the head is all gone.
static func ruin_head(e: Enemy, force: float) -> void:
	var head := e.pieces[1]
	if head.has("gone"):
		return
	var roll := randf() + clampf((force - 1) * 0.25, 0, 0.6)
	if roll > 1.1:
		e.pop(1)
		return
	if roll > 0.95: # clean off
		e.sever(1, e.away() * 4 + Vector3.UP * 4 + e.random_direction())
		return
	if roll > 0.4: # the top, the face, a side or the back
		var out := Vector3(randfn(0, 1), absf(randfn(0.5, 0.8)), randfn(0, 1)).normalized()
		var at: Transform3D = head.mesh.global_transform
		var off := Gore.cut(head, Plane((at.basis * out).normalized(), at * (out * randf_range(-0.04, 0.08))))
		if off:
			shatter_piece(e, off, randi_range(1, 3))
			e.pours_out(at.origin, ((at.basis * out).normalized() + e.away()).normalized(), 2.0)
			e.arena.play("head", e.position, randf_range(1.05, 1.3))
	else: # in one side and out the other
		var through: Vector3 = (head.mesh.global_basis.inverse() * e.away()).normalized()
		Gore.carve(head, through * 0.13, randf_range(0.14, 0.19))
		e.pours_out(head.mesh.global_transform * (through * 0.2), e.away(), 2.2)
		e.arena.play("crack", e.position)
	e.arena.stains.bleed(head.mesh, Vector3.ZERO, Vector3.UP, 1.5)
	if head.has("cells") and not head.has("dirty"):
		head.dirty = true
		e.settle_in_turn.call_deferred(1)

# Throws a piece as a few uneven lumps. The lumps are worked out on another thread, and fly a frame or two later.
static func shatter_piece(e: Enemy, piece: Dictionary, lumps: int) -> void:
	var from: Transform3D = piece.mesh.global_transform
	var turned := from.basis.orthonormalized()
	var off := e.away()
	var here := e.arena.get_instance_id() # this one may be gone by then
	var worn := e.skin
	Gore.later(Gore.shatter.bind(Gore.snapshot(piece, piece.get("cells", piece.solid)), lumps), func(all: Array) -> void:
		var place := instance_from_id(here)
		for lump: Array in all if place else []:
			var m := MeshInstance3D.new()
			m.mesh = Gore.mesh_of(lump[0])
			m.set_meta("own", worn)
			place.gib_body(m, from, lump[1], turned * lump[2] * randf_range(5, 14) + off * randf_range(1, 5) + Vector3.UP * randf_range(1.5, 5)))

# Bursts a part into bits.
static func pop(e: Enemy, i: int) -> void:
	var piece := e.pieces[i]
	if piece.has("gone"):
		return
	Gore.split(piece)
	for j in hanging_from(e, i):
		e.sever(j, e.away() * 3 + e.random_direction() * 3 + Vector3.UP * 3)
	shatter_piece(e, piece, randi_range(4, 9))
	e.pours_out(piece.mesh.global_position, (e.away() + Vector3.UP).normalized(), 1.8)
	e.arena.play("head" if i == 1 else "rip", e.position)
	remove_piece(e, i)

# How big a hole the shot makes. A head has less flesh than the head seems to have, with an open mouth and sockets.
static func hole_of(e: Enemy, i: int, power: int) -> float:
	if power < 3: # a harpoon (ropes.gd)
		return 0.06
	return clampf(0.14 + power * 0.0011, 0.15, 0.2 if i == 1 else 0.3) * (0.75 if e.is_limb(i) else 0.9 if i == 1 and not e.boss else 1.0) * (0.6 if e.boss else 0.8 if e.kind == "brute" else 1.0) \
		* (0.72 if e.kind == "brute" and e.lugs and e.is_arm(i) else 1.0) # the arm that drags the player is as hard as wood, or two shots cut the arm in half

static func wound(e: Enemy, i: int, at: Vector3, power: int) -> void:
	var piece := e.pieces[i]
	if piece.has("gone"):
		return
	if piece.has("gear"):
		if e.gear:
			e.gear.hit(i, at, power)
		return
	var chunks := Gore.carve(piece, at, hole_of(e, i, power)) if not e.is_tough(i) else e.scar(i, at, power)
	if e.arena.coop and not e.arena.quiet:
		e.arena.coop.wounded(e, i, at, power)
	e.knock(i, at, power)
	e.jolt += Vector3(0.1, clampf(at.x * -2 if i == 0 else [-0.5, 0.5][int(i in [5, 10])] if i in [3, 5, 8, 10] else 0.0, -0.5, 0.5), randf_range(-0.15, 0.15)) * clampf(power / 50.0, 0.4, 1.4)
	e.jolt = e.jolt.limit_length(0.9)
	e.pours_out(piece.mesh.global_transform * at, e.away(), clampf(0.25 + power * 0.008, 0.3, 1.5) if chunks or e.is_tough(i) else 0.3)
	if not piece.has("dirty"): # several pellets, one rebuild
		piece.dirty = true
		# Just after the bang, or the player wouldn't hear the gore. Big guns sound deeper.
		e.get_tree().create_timer(0.05, false).timeout.connect(e.arena.play.bind("gore", e.global_position + Vector3.UP, clampf(1.15 - power * 0.0025, 0.7, 1.15) * randf_range(0.9, 1.1)))
		if i > 0 and randf() < 0.35: # bone
			e.arena.play("crack", e.position, randf_range(1.0, 1.4))
		e.settle_in_turn.call_deferred(i)

# The player's boot in the enemy's face. No block goes (the user, 2026-12-29: chunks came off the face, and "thats not realistic from kicking"): the head snaps back, the skin
# goes dark where the boot met the face, blood runs from nose and mouth, and a tooth or two fly. Friends hear of the kick as of a wound with no power at all (`show_wound`).
static func bruise(e: Enemy, at: Vector3) -> void:
	if e.pieces.size() < 11 or e.pieces[1].has("gone"):
		return
	var piece := e.pieces[1]
	if not piece.has("gear"):
		Gore.split(piece)
		var d: Vector3i = piece.dims
		var cells: PackedByteArray = piece.cells
		var paint: PackedColorArray = piece.paint.duplicate() # until now the paint belonged to every zombie with this face
		var wide: float = piece.size.x * 0.34
		var low := Gore.cell_at(piece, at - Vector3.ONE * wide)
		var high := Gore.cell_at(piece, at + Vector3.ONE * wide)
		for x in range(low.x, high.x + 1):
			for y in range(0, high.y + 1):
				for z in range(0, high.z + 1): # from the front
					var i := Gore.index(d, Vector3i(x, y, z))
					if not cells[i]:
						continue
					var mid := Gore.center(piece, Vector3i(x, y, z))
					var far := mid.distance_to(at) / wide * randf_range(0.85, 1.15)
					if absf(mid.x) < piece.size.x * 0.17 and mid.y < 0.03 and randf() < 0.55: # out of the nose, and over the mouth and the chin
						paint[i] = Tint.dim(Gore.STAIN, randf_range(0.8, 1.5))
					elif far < 0.5: # the dent
						paint[i] = Tint.dim(Color(paint[i].lerp(DENT, 0.7), paint[i].a), 0.62)
					elif far < 1:
						paint[i] = Color(paint[i].lerp(DENT, 0.8 - 0.6 * far), paint[i].a)
					break
		piece.paint = paint
		redraw(e, 1)
	if e.arena.coop and not e.arena.quiet:
		e.arena.coop.wounded(e, 1, at, 0)
	e.knock(1, at, 55)
	e.jolt = (e.jolt + Vector3(0.25, randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))).limit_length(0.9)
	var blood: Arena.Bits.Burst = e.arena.burst(e.mouth(), Color("6a0808"), 14, 0.022) # small drops, because the big drops of a wound look like pieces of the face
	blood.direction = e.away() * 0.4 + Vector3.UP * 0.8
	blood.spread = 60
	blood.fastest = 3.4
	blood.life = 0.7
	var teeth: Arena.Bits.Burst = e.arena.burst(e.mouth(), Color("c2b48c"), 1 + randi() % 2, 0.024)
	teeth.shine = 0
	teeth.direction = e.away() * 0.4 + Vector3.UP
	teeth.spread = 45
	teeth.fastest = 3.2
	teeth.life = 0.9
	if randf() < 0.35: # the nose
		e.arena.play("nose_fold", e.mouth(), randf_range(0.8, 1.2))

static func lost_share(e: Enemy) -> float:
	return 1 - clampf(float(e.health) / e.max_health, 0, 1)

# Skin, flesh and at most the outermost blocks. Returns how many blocks look worse than before.
static func scar(e: Enemy, i: int, at: Vector3, power: int) -> int:
	var piece := e.pieces[i]
	var worse := Scars.hit(piece, e.kind, e.part_name(i), at, hole_of(e, i, power) * 1.15, lost_share(e))
	if Gore.many(piece, piece.shed) > 5 and randf() < 0.6: # a scrap of the piece flies off
		e.arena.add_gib(piece, piece.shed, e.away() * randf_range(-2.5, 1) + e.random_direction() * 2.5 + Vector3.UP * randf_range(1.5, 4))
	piece.erase("shed")
	piece.worse = piece.has("worse") or worse > 0
	return worse

# What a boss loses at a set moment. Every player's machine takes the part off alone, because the moment depends on the boss's health. quietly: long before the player came.
static func maims(e: Enemy, i: int, phase: int, quietly := false, lumps := 5) -> void:
	var piece := e.pieces[i]
	if piece.has("gone"):
		return
	var gone := piece.duplicate()
	gone.cells = Scars.loses(piece, e.kind, e.part_name(i), phase)
	if quietly:
		Scars.ages(piece, e.kind, e.part_name(i), lost_share(e))
	redraw(e, i)
	if quietly or not gone.cells.has(1):
		return
	var at: Transform3D = piece.mesh.global_transform
	var from := at * Gore.extent(piece, gone.cells).get_center()
	shatter_piece(e, gone, lumps)
	for k in 3:
		e.pours_out(from, ((from - at.origin).normalized() + e.random_direction() * 0.5 + Vector3.UP * 0.4).normalized(), 2.2)
	e.arena.stains.bleed(piece.mesh, at.affine_inverse() * from, Vector3(0, 0.6, -1), 1.8)
	e.arena.play("head", from, 0.72, 4)
	e.arena.play("crack", from, 0.8, 4)

# And in the end the whole head.
static func bursts_head(e: Enemy) -> void:
	if e.pieces[1].has("gone"):
		return
	var at: Vector3 = e.pieces[1].mesh.global_position
	for k in 5:
		e.pours_out(at, (e.random_direction() + Vector3.UP * 0.7).normalized(), 3.0)
	e.pop(1)

# The same hole, shot by a friend in the same game. Whether the zombie loses a part to the shot, or dies, the friend's machine says.
static func show_wound(e: Enemy, i: int, at: Vector3, power: int, from: Vector3) -> void:
	if i >= e.pieces.size() or e.pieces.size() < 11 or e.pieces[i].has("gone"):
		return
	var piece := e.pieces[i]
	if piece.has("gear"):
		return
	e.hit_from = from
	if power <= 0: # a boot in the face
		e.bruise(at)
		e.hit_from = null
		return
	if e.is_tough(i):
		e.scar(i, at, power)
	else:
		Gore.carve(piece, at, hole_of(e, i, power))
	if e.lives_here():
		e.knock(i, at, power)
	e.arena.spray(piece.mesh.global_transform * at, e.away(), clampf(0.25 + power * 0.008, 0.3, 1.5))
	if piece.has("torn"):
		if Gore.many(piece, piece.torn) > 4:
			e.arena.add_gib(piece, piece.torn, e.away() * randf_range(2, 5) + e.random_direction() * 1.5 + Vector3.UP * randf_range(1, 3.5))
		piece.erase("torn")
	e.arena.play("gore", e.global_position + Vector3.UP, clampf(1.15 - power * 0.0025, 0.7, 1.15))
	redraw(e, i)
	e.hit_from = null

# The part that was hit goes with the shot, hangs in the joint for a moment, and takes the rest along.
static func knock(e: Enemy, i: int, at: Vector3, power: int) -> void:
	if e.parts or i >= e.own:
		return
	var way := e.basis.inverse() * e.away()
	var much := clampf(power / 45.0, 0.45, 1.6) / (e.size * e.size)
	var axis := Vector3.UP.cross(way) if i in [0, 1, Enemy.HIPS] else way.cross(Vector3.UP) # a head goes over backwards, an arm that hangs swings up
	var home := e.in_body(e.pieces[i].home).basis.orthonormalized()
	var node: Node3D = e.pieces[i].node
	node.quaternion = (home.inverse() * Basis((axis + Vector3(0, randf_range(-0.4, 0.4), 0)).normalized(), much * (1.05 if i == 1 else 0.7 if i in [0, Enemy.HIPS] else 1.9)) * home).get_rotation_quaternion() * node.quaternion
	e.loose[i] = minf(0.6 + much * 0.3, 1)
	e.loosened = 0.5
	e.trunk.speed += axis * much * (7.0 if i in [0, 1] else 2.5)
	if i in [3, 8]: # an arm pulls the shoulder round
		e.trunk.speed.y -= way.z * much * 6
	elif i in [5, 10]:
		e.trunk.speed.y += way.z * much * 6
	elif i == 0:
		e.trunk.speed.y += clampf(at.x * 4, -1, 1) * way.z * much * 6
	elif i in [2, 4, 7, 9] and not e.crawling:
		e.give[int(i in [4, 9])] = minf(0.5 + much * 0.5, 1.2)

# The dead aren't done: shots go on tearing the bodies up and throwing the bodies about. force is the speed the shot gives the part.
static func maul(e: Enemy, hit: Dictionary, s: Dictionary, dir: Vector3, force: float) -> void:
	if not hit.has("piece") or e.rising > 0 or e.pieces[hit.piece].has("gone"):
		return
	e.touched = 2.5
	e.follows = false
	var volley := Engine.get_physics_frames() - e.died < 8 # pellets of the shot that killed the zombie
	e.wound(hit.piece, hit.on_piece, s.damage if not s.has("flies") else 10)
	if not volley:
		e.arena.play("dead_hit", hit.position, 1.19 if hit.piece == 1 else 0.89)
		e.hurt(s.damage) # only counts how much damage the body takes at once
		if e.recent >= e.max_health * Enemy.OVERKILL * 2 and not e.burst and not s.has("flies"): # mostly bodies come apart bit by bit
			e.blow_apart.call_deferred(0.5)
		if e.dying > 0: # still standing, until now
			e.limp()
			e.shove(dir * force * 0.7 + Vector3.UP * 1.5)
	if s.has("nail"):
		e.nail(dir, s.get("fuse", 0.0), s.damage)
	var b: RigidBody3D = e.pieces[hit.piece].get("part")
	if not b or b.freeze:
		return
	b.sleeping = false
	b.apply_impulse((dir * force + Vector3.UP * force * 0.35) * b.mass, hit.position - b.global_position)
	if s.has("nail"): # and the parts that hang from the nailed part hang there
		var wall: Dictionary = e.arena.ray(hit.position, hit.position + dir * 3.5, Arena.WORLD)
		if wall and absf(wall.normal.y) < 0.5:
			b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			b.freeze = true
			b.create_tween().tween_property(b, "global_position", wall.position + wall.normal * 0.14 + b.global_position - hit.position, 0.06)
			e.arena.play("spike", wall.position)

# Now and then a zombie that should have died loses both legs, or everything below the waist, and keeps coming.
static func clings_on(e: Enemy, amount: int, chance: float, waist: bool, way: Vector3) -> bool:
	if e.spared or e.clinging or amount < e.health or e.health <= 0 or e.crawling or e.parts or e.rising > 0 or e.frozen > 0 or e.boss or randf() > chance:
		return false
	e.health = maxi(e.max_health * 2 / 5, 1)
	if waist:
		e.sever(Enemy.HIPS, way * 1.5 + e.away())
		e.lose(Enemy.HIPS)
	else:
		var both := randf() < 0.6
		var one: int = [2, 4].pick_random()
		for i: int in [2, 4]:
			if both or i == one:
				var at := i + Enemy.LOWER * (randi() % 2) # at the hip or the knee
				e.sever(at, e.away() * 2 + e.random_direction() * 2 + Vector3.UP * 2)
				e.lose(at)
	e.pours_out(e.middle() + Vector3.DOWN * 0.5, e.away(), 2.0)
	return true

# Some climb out of the grave without legs to begin with.
static func start_legless(e: Enemy) -> void:
	var one: int = [2, 4].pick_random()
	for i: int in [2, 4]:
		if i == one or randf() < 0.5:
			if randf() < 0.6:
				e.vanish(e.pieces[i])
			e.vanish(e.pieces[i + Enemy.LOWER])
	e.crawling = true
	e.set_hull()

# A load of buckshot hits nine parts of four enemies at once, and each part takes a third of a millisecond. What takes longer than TURN waits for the next step, if the enemy is dead.
const TURN := 1200 # microseconds in each step

static func settle_in_turn(e: Enemy, i: int) -> void:
	var a: Arena = e.arena
	if a.settling.x != Engine.get_physics_frames():
		a.settling = Vector2i(Engine.get_physics_frames(), 0)
	if e.health <= 0 and a.settling.y > TURN and not Gore.at_once:
		a.later.append([e.get_instance_id(), "settle", [i]])
		return
	var from := Time.get_ticks_usec()
	e.settle(i)
	a.settling.y += Time.get_ticks_usec() - from

# Drops what came loose and redraws the rest.
static func settle(e: Enemy, i: int) -> void:
	var piece := e.pieces[i]
	piece.erase("dirty")
	if piece.has("gone"):
		return
	if e.is_tough(i):
		if not piece.get("worse", true): # the boss's wound was as bad there already
			piece.erase("worse")
			piece.erase("torn")
			return
		piece.erase("worse")
	var was_lost := e.is_lost(i)
	if piece.has("torn"): # what the shots knocked out flies off in one lump
		if Gore.many(piece, piece.torn) > 4:
			e.arena.add_gib(piece, piece.torn, e.away() * randf_range(2, 5) + e.random_direction() * 1.5 + Vector3.UP * randf_range(1, 3.5))
		piece.erase("torn")
	var fell := Gore.loose(piece)
	if Gore.many(piece, fell) > 3:
		e.arena.play("chunk", e.position)
		e.arena.Graft.falls(e, i, fell, (piece.mesh.global_position - e.arena.player.position).normalized() * 3 + Vector3.UP * 2)
	redraw(e, i)
	if piece.left == 0 and i > 0: # the rest of the ragdoll hangs on the torso
		for j in hanging_from(e, i):
			e.sever(j, Vector3.UP * 2)
			e.lose(j)
		remove_piece(e, i)
	for j in hanging_from(e, i): # nothing left to hang from
		if not Gore.holds(piece, piece.mesh.to_local(e.pieces[j].mesh.global_transform * e.pieces[j].hinge)) and not (e.boss and not e.is_arm(j)):
			e.sever(j, e.away() * 2 + Vector3.UP * 2)
			e.lose(j)
	if e.is_lost(i) and not was_lost and not (e.boss and e.health > 0 and not e.is_arm(i)):
		if i > 1 and Gore.many(piece, fell) <= 3 and piece.left > 0 and not e.boss: # hanging by a thread
			e.sever(i, Vector3.UP * 2)
		e.lose(i)

static func redraw(e: Enemy, i: int) -> void:
	draw_again(e, e.pieces[i])
	if i < 2 and is_instance_valid(e.rags) and e.rags.get_parent() == e.pieces[i].mesh and e.pieces[i].get("left", 1.0) < 0.72: # not much left for rags or hair to hang from
		e.rags.hide()

static func draw_again(e: Enemy, piece: Dictionary) -> void:
	piece.stale = piece.get("stale", 0) + 1 # the piece's mesh is behind until all the changes are in
	var id: int = piece.mesh.get_instance_id()
	Gore.later(Gore.arrays.bind(Gore.snapshot(piece, piece.cells)), func(made: Array) -> void:
		piece.stale -= 1
		var m: MeshInstance3D = instance_from_id(id)
		if m and piece.stale == 0: # or a newer one is coming
			m.mesh = Gore.mesh_of(made))
	for extra in piece.mesh.get_children(): # eyes, mouth
		if extra is MeshInstance3D and Gore.is_cut(piece, extra.position):
			extra.hide()
	Innards.changed(e, piece)

static func lose(e: Enemy, i: int) -> void:
	e.arena.play("crack", e.position)
	if i > 1 and e.health > 0 and e.arena.has("drinker") and not e.clutch: # zombies in the player's fist lose limbs to other attackers
		e.arena.player.mend(8)
	if i > 1 and e.arena.has("trip"):
		e.arena.player.knacks.trips(e)
	if i < 2:
		if not e.boss and e.health > 0:
			e.doomed = true
			e.hurt(e.health, i == 1)
			if i == 0:
				e.blow_apart(1)
		elif e.health <= 0 and i == 1:
			e.pop(1)
		elif e.health <= 0 and not e.burst:
			e.blow_apart(1)
	elif i in [2, 4, Enemy.HIPS, 7, 9]:
		if e.rouse: # the zombie was getting up. The parts still on the floor stay there
			e.crawling = e.crawling or not e.rouse.old_hull.is_empty()
			Ragdoll.end_rouse(e)
		if not e.crawling and not e.parts and e.health > 0 and e.rising <= 0 and not e.clutch:
			e.toppling = Enemy.TOPPLE
			e.lame_side = 1.0 if i in [4, 9] else -1.0 if i != Enemy.HIPS else [-1.0, 1.0].pick_random()
		elif not e.parts:
			e.set_hull()
		e.crawling = true

# Takes a whole part off.
static func sever(e: Enemy, i: int, speed_now: Vector3) -> void:
	var piece := e.pieces[i]
	if piece.has("gone") or piece.has("gear"): # gear falls off when the carrier dies (carrier.gd)
		return
	if not e.boss and e.kind != "brute": # the player puts on a brute's arm in one piece (graft.gd)
		var on := hanging_from(e, i)
		for k in shot_apart(piece, on.map(func(j: int) -> Dictionary: return e.pieces[j])):
			e.sever(on[k], speed_now)
	var rest := []
	for j in hanging_from(e, i):
		rest += [j] + hanging_from(e, j)
	var off = e.arena.add_gib(piece, null, speed_now, rest.map(func(j: int) -> Dictionary: return e.pieces[j]))
	if off and i != Enemy.HIPS: # which zombie the limb came from, for a necromancer
		off.set_meta("of", e)
		off.set_meta("pieces", [i] + rest)
		off.set_meta("of_kind", [e.kind, e.look])
		var limb: Node = off.get_child(1)
		for k in rest.size() + 1: # which piece each mesh of the limb is
			(limb if k == 0 else limb.get_child(k - 1 - rest.size())).set_meta("piece", ([i] + rest)[k])
		e.arena.Graft.tag(off, e, i, [piece] + rest.map(func(j: int) -> Dictionary: return e.pieces[j])) # the limb may be of use to a player
	e.arena.rest.keep(off, e, i, [piece] + rest.map(func(j: int) -> Dictionary: return e.pieces[j])) # the limb isn't gone (rest.gd)
	if off:
		Innards.ends(off.get_child(1), piece, e)
	e.arena.play("rip", e.position)
	remove_piece(e, i)

# A thigh with nothing left at the knee holds no shin. Of a piece that has come off only one lump stays, or bits hang in the air beside the limb (the user, 2026-12-31).
# Returns which of the others hang on nothing now.
static func shot_apart(piece: Dictionary, others: Array) -> Array:
	if not piece.has("cells") or piece.cells == piece.solid:
		return []
	var had: PackedByteArray = piece.cells
	var back: Transform3D = piece.mesh.global_transform.affine_inverse()
	var spots := others.map(func(o: Dictionary) -> Vector3: return back * (o.mesh.global_transform * o.hinge))
	if spots.size() != 1 or piece.root == Vector3.ZERO or not Gore.clump(piece, spots[0]):
		Gore.clump(piece)
	if piece.cells != had:
		piece.stale = maxi(piece.get("stale", 0), 1) # the mesh still shows what fell off (add_gib)
	return range(others.size()).filter(func(k: int) -> bool: return not Gore.holds(piece, spots[k]))

# The pieces attached to this one.
static func hanging_from(e: Enemy, i: int) -> Array:
	return range(1, e.own).filter(func(j: int) -> bool: return e.pieces[j].get("on", -1) == i and not e.pieces[j].has("gone") and not e.pieces[j].has("gear"))

# Takes away a piece and everything on the piece, and leaves a stump.
static func remove_piece(e: Enemy, i: int) -> void:
	var piece := e.pieces[i]
	if piece.has("on"):
		var from: Node3D = e.pieces[piece.on].mesh
		var stump := from.to_local(piece.mesh.global_transform * piece.hinge)
		e.arena.stains.bleed(from, stump, stump.normalized(), 2.5)
		if not piece.has("gone"):
			Innards.stub(e, i)
	for j in hanging_from(e, i):
		for k in hanging_from(e, j):
			e.vanish(e.pieces[k])
		e.vanish(e.pieces[j])
	e.vanish(piece)

static func vanish(e: Enemy, piece: Dictionary) -> void:
	if not piece.has("gone"):
		piece.was = piece.get("left", 1.0)
	piece.left = 0.0
	piece.gone = true
	e.torn = true
	piece.mesh.hide()
	if piece.has("part"):
		if piece.has("link"):
			e.joints.erase(piece.link)
			piece.link.queue_free()
		if piece.has("muscle"):
			e.joints.erase(piece.muscle)
			piece.muscle.queue_free()
			piece.erase("muscle")
		piece.node.reparent(piece.home) # the node still gets moved after standing up, so the node can't go with the part
		e.parts.erase(piece.part)
		piece.part.queue_free()
		piece.erase("part")
		piece.erase("link")
	if e.gear:
		e.gear.lost_home(piece)

# A leg is gone: the zombie lurches onto the stump, grabs at the air, goes down on both hands, lies there, and then looks up.
static func topple(e: Enemy, delta: float) -> void:
	var before := 1 - e.toppling / Enemy.TOPPLE
	e.toppling -= delta
	var t := 1 - maxf(e.toppling, 0) / Enemy.TOPPLE
	var sink := smoothstep(0.0, 0.3, t)
	var over := pow(clampf((t - 0.2) / 0.27, 0, 1), 2) # falls faster and faster
	var up := smoothstep(0.76, 0.98, t)
	var twitch := sin(t * 70) * 0.09 * float(t > 0.52 and t < 0.7)
	e.velocity = Vector3(0, e.velocity.y - 18 * delta, 0) - e.basis.z * (1.5 if t < 0.47 else 0.0) * e.size
	e.move_and_slide()
	e.flinch = 0
	e.jolt = e.jolt.lerp(Vector3.ZERO, 0.1)
	var pelvis: Node3D = e.pieces[Enemy.HIPS].node
	var bounce := sin(clampf((t - 0.47) / 0.12, 0, 1) * PI) * 0.07
	pelvis.position = Vector3(e.lame_side * 0.12 * sink * (1 - over), lerpf(lerpf(0.69, 0.42, sink), 0.16, over) + bounce, 0.4 * over)
	e.turn(Enemy.HIPS, lerpf(-0.2 * sink, -1.35, over), 0, -e.lame_side * (0.42 * sink * (1 - over) + 0.1), 0.6)
	e.turn(0, lerpf(0.25 * sink, lerpf(-0.12, 0.35, up), over) + e.jolt.x + bounce, e.lame_side * -0.4 * sink * (1 - over) + twitch, -e.lame_side * 0.25 * sink * (1 - over), 0.5)
	e.turn(1, lerpf(0.4, lerpf(-0.25, 1.05, up), over), twitch * 3 + (sin(t * 60) * 0.25 * up), e.tilt, 0.35)
	for k in 2:
		var side := 1.0 if k else -1.0
		var i := 3 + k * 2
		if over < 0.35: # grabs at nothing
			e.turn(i, 1.5 + sin(t * 30 + k * 2) * 0.7, 0, side * (1.1 if side == e.lame_side else 0.5), 0.35)
			e.turn(i + Enemy.LOWER, 0.5, 0, 0, 0.3)
		else: # lands on both hands, then the arms give way
			e.reach(i, Vector3(side * (0.34 + 0.12 * float(t > 0.5)), 0.03, -0.62 - 0.1 * k), Vector3(side, 0.8, 0.5), 0.55)
		e.turn(2 + k * 2, lerpf(0.5 if side != e.lame_side else 0.15, -0.25, over), 0, side * 0.12, 0.35)
		e.turn(i - 1 + Enemy.LOWER, lerpf(-1.1 if side != e.lame_side else -0.3, -0.12, over), 0, 0, 0.35)
	if before < 0.47 and t >= 0.47:
		e.set_hull()
		e.arena.play("knee_break", e.position)
		e.arena.spray(e.position + Vector3.UP * 0.25, (e.basis.x * e.lame_side + Vector3.UP * 0.7).normalized(), 1.6)
		for n in 3:
			e.arena.stains.drip(e.position + Vector3(randfn(0, 0.3), 0.3, randfn(0, 0.3)), 0.6)
	if before < 0.78 and t >= 0.78:
		e.arena.play("crawls", e.position, e.throat)
