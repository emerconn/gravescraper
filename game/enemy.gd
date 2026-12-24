extends CharacterBody3D
# Zombies. Walkers and runners come for you; spitters keep their distance and spit slow acid you can dodge.
# Grabbed, thrown and dead ones go limp: their body parts become a ragdoll until they get back up.
# Shots take chunks out of them (gore.gd). Losing a leg makes them crawl.
# Bosses are big, charge at you, and shrug off anything that would throw or freeze them.

const Arena := preload("res://game/arena.gd")
const Orb := preload("res://game/orb.gd")
const Gore := preload("res://game/gore.gd")
const KINDS := {
	walker = {health = 80, speed = 2.8, points = 100, skin = "6f8a58", shirt = "3a3f52"},
	runner = {health = 40, speed = 5.2, points = 120, skin = "8c8468", shirt = "5e2020"},
	spitter = {health = 60, speed = 2.6, points = 150, skin = "86a83c", shirt = "4a4a2a"},
	boss = {health = 1200, speed = 2.2, points = 1500, skin = "7a4a4a", shirt = "1a1418"},
}
const HEAD_Y := 1.25
const MELEE_RANGE := 1.9
const SHOOT_RANGE := 16.0
const RISE := 1.2 # seconds to climb out of the grave
const DEPTH := 2.0
const BOSS_SIZE := 1.6
const CHARGE_EVERY := 6.0
const FREEZE_TIME := 5.0
const HELD_TIME := 4.0
const LOSE := [0.45, 0.6, 0.75, 0.6, 0.75, 0.6] # a part is lost below this share of itself; same order as pieces
const BOSS_LEAST := 0.6 # bosses keep this much of their head and torso, but can lose arms and legs
const TOSS_TIME := 0.5 # a throw keeps pushing this long, so it gets over the edge
const GET_UP := 0.4
const BODY_TIME := 6.0 # how long the dead lie around
const FALL := 6.0 # this far below the floor counts as thrown off the roof
const OVERKILL := 1.2 # this many times its full health in a quarter second blows it apart
const LOST := 20.0 # seconds without seeing the player before it tries another grave

var arena: Node3D
var kind := "walker"
var health := 0
var max_health := 0
var size := 1.0
var damage := 12
var charge := CHARGE_EVERY
var slow := 0.0 # seconds left of each of these
var pinned := 0.0
var frozen := 0.0
var held := 0.0
var held_at := Vector3.ZERO
var push := Vector3.ZERO # which way it's pinned
var cold := 0.0 # freezes at 1
var shatter := 0
var shattered := false # breaks into loose pieces
var thrown := false
var toss := Vector3.ZERO # sideways speed of a throw
var toss_time := 0.0
var impact := 0 # damage when it hits something
var kick := Vector3.ZERO # which way an explosion throws the body
var getting_up := 0.0
var resting := 0.0
var speed_before := Vector3.ZERO
var left := BODY_TIME
var flinch := 0.0 # jerks back when hit
var recent := 0 # damage taken in a quarter second, so shotguns and miniguns count as one big hit
var recent_frame := -99
var drip_time := 0.0
# Ragdoll
var hull := CollisionShape3D.new() # used while walking
var pieces: Array[Dictionary] = [] # what the parts are made from, torso first
var parts: Array[RigidBody3D] = [] # empty unless it's limp
var joints: Array[Joint3D] = []
var spin := Vector3.ZERO # while held; everyone's is different
var orbit := Vector3.ZERO
var orbit_axis := Vector3.UP
var orbit_speed := 0.0
var speed := 0.0
var crawling := false
var skin: StandardMaterial3D
var body := Node3D.new() # sways and falls over; the collision shape doesn't
var limbs: Array[Node3D] = [] # left leg, left arm, right leg, right arm
var route: Array[Vector2i] = []
var think := randf() * 0.2
var attack := 1.0
var strafe: float = [-1.0, 1.0].pick_random()
var sees := false
var rising := RISE
var unseen := 0.0
var ground := 0.0
var stride := randf() * TAU
var groan := randf_range(0, 6)

func _ready() -> void:
	add_to_group("enemies")
	var stats: Dictionary = KINDS[kind]
	max_health = int(stats.health * toughness(arena.wave))
	health = max_health
	damage = mini(12 + arena.wave / 2, 25)
	if kind == "boss":
		size = BOSS_SIZE
		damage = 35
	body.scale = Vector3.ONE * size
	speed = stats.speed + minf(arena.wave * 0.12, 1.8)
	ground = position.y
	position.y -= DEPTH * size
	collision_layer = Arena.ENEMY
	collision_mask = Arena.WORLD | Arena.FENCE
	hull.shape = CapsuleShape3D.new()
	hull.shape.radius = 0.45
	hull.shape.height = 1.8 * size
	hull.position.y = 0.9 * size
	add_child(hull)

	skin = Arena.matte(Color(stats.skin)).duplicate() # it flashes when hit
	skin.emission_enabled = true
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0
	var shirt := Arena.matte(Color(stats.shirt))
	var trousers := Arena.matte(Color("1f1e1c"))
	add_child(body)
	var torso := Arena.mesh_box(Vector3(0.62, 0.65, 0.34), shirt, Vector3(0, 0.92, 0))
	detail(torso, Vector3(0.22, 0.25, 0.36), arena.blood, Vector3(0.12, -0.07, 0))
	body.add_child(torso)
	pieces.append({node = torso, mesh = torso, size = Vector3(0.62, 0.65, 0.34), root = Vector3.ZERO, mass = 30.0})
	var head := Arena.mesh_box(Vector3(0.4, 0.42, 0.4), skin, Vector3(0, 1.48, -0.05))
	head.rotation.z = randf_range(-0.35, 0.35)
	body.add_child(head)
	pieces.append({node = head, mesh = head, size = Vector3(0.4, 0.42, 0.4), root = Vector3(0, -0.21, 0), joint = Vector3(0, -0.22, 0), bend = 0.6, mass = 5.0})
	var eyes := Arena.glow(Color("ffd23a"), 3)
	detail(head, Vector3(0.24, 0.09, 0.03), arena.blood, Vector3(0, -0.12, -0.2))
	for side: float in [-1.0, 1.0]:
		detail(head, Vector3(0.09, 0.07, 0.03), eyes, Vector3(side * 0.1, 0.05, -0.2))
		limb(Vector3(side * 0.17, 0.62, 0), Vector3(0.22, 0.62, 0.24), trousers, Vector3(0, -0.31, 0))
		limb(Vector3(side * 0.4, 1.15, 0), Vector3(0.16, 0.16, 0.72), skin, Vector3(0, 0, -0.34))

# Too small for its shadow to be worth drawing.
func detail(on: Node3D, dimensions: Vector3, mat: Material, at: Vector3) -> void:
	var m := Arena.mesh_box(dimensions, mat, at)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)

# How much more health zombies have on each floor.
static func toughness(floor_number: int) -> float:
	return (1 + 0.18 * (mini(floor_number, 10) - 1)) * pow(1.1, maxi(floor_number - 10, 0))

func limb(joint: Vector3, dimensions: Vector3, mat: Material, offset: Vector3) -> void:
	var pivot := Node3D.new()
	pivot.position = joint
	var mesh := Arena.mesh_box(dimensions, mat, offset)
	pivot.add_child(mesh)
	body.add_child(pivot)
	limbs.append(pivot)
	pieces.append({node = pivot, mesh = mesh, size = dimensions, root = -offset, joint = Vector3.ZERO, bend = 1.3, mass = 6.0})

func shamble(moved: float) -> void:
	if sin(stride) * sin(stride + moved * 3) < 0 and rising <= 0 and position.distance_to(arena.player.position) < 14:
		arena.play("shuffle", position)
	stride += moved * 3
	flinch = move_toward(flinch, 0, 0.09)
	var swing := sin(stride)
	if crawling: # drags itself along by its arms
		limbs[1].rotation.x = 1.3 + swing * 0.5
		limbs[3].rotation.x = 1.3 - swing * 0.5
		limbs[0].rotation.x = swing * 0.1
		limbs[2].rotation.x = -swing * 0.1
		body.rotation.x = lerpf(body.rotation.x, -1.42, 0.15)
		body.rotation.z = swing * 0.12
		pieces[1].node.rotation.x = lerpf(pieces[1].node.rotation.x, 1.2, 0.15) # looks up at you
		body.position = body.position.lerp(Vector3(0, 0.22, 0.85) * size, 0.15)
		return
	limbs[0].rotation.x = swing * 0.6
	limbs[2].rotation.x = -swing * 0.6
	limbs[1].rotation.x = 0.1 + swing * 0.2
	limbs[3].rotation.x = 0.1 - swing * 0.2
	body.rotation.z = swing * 0.09
	body.rotation.x = -0.12 + flinch * 0.45 # leans towards you

func is_head(at: Vector3) -> bool:
	return not crawling and at.y - global_position.y > HEAD_Y * size

func _physics_process(delta: float) -> void:
	if position.y < ground - FALL and rising <= 0:
		if health > 0:
			arena.hud.announce("OFF THE ROOF +50")
			arena.earn(50)
			die()
		queue_free()
		return
	if parts:
		tumble(delta)
		return
	if getting_up > 0:
		getting_up -= delta
		return
	if frozen > 0:
		frozen -= delta
		if frozen <= 0:
			tint()
		elif position.distance_to(arena.player.position) < 1.5:
			hurt(1) # walk into them to break them
		return
	slow -= delta
	if pinned > 0:
		pinned -= delta
		velocity = push * 15
		move_and_slide()
		return
	var target: Vector3 = arena.player.position
	var to := target - position
	var flat := Vector3(to.x, 0, to.z)
	var dist := flat.length()
	if dist > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 10 * delta)
	groan -= delta
	if groan <= 0:
		groan = randf_range(5, 12)
		arena.play("groan", position)
	if rising > 0:
		rising -= delta
		position.y = ground - DEPTH * size * maxf(rising, 0) / RISE
		shamble(delta * 4)
		return

	think -= delta
	if think <= 0:
		think = 0.25
		route = arena.path(position, target)
		sees = arena.ray(position + Vector3.UP * 1.5, target + Vector3.UP * 1.4, Arena.WORLD).is_empty()
		if randf() < 0.1:
			strafe = -strafe

	# One stuck zombie would keep the next floor from ever appearing.
	unseen = 0.0 if sees else unseen + delta
	if unseen > LOST and not arena.over:
		unseen = 0
		rising = RISE
		velocity = Vector3.ZERO
		position = arena.pick_grave() + Vector3.DOWN * DEPTH * size
		return

	var dir := Vector3.ZERO
	var holding := kind == "spitter" and sees and dist < SHOOT_RANGE
	if arena.over:
		pass
	elif holding:
		dir = flat.normalized().cross(Vector3.UP) * strafe
		if dist < 6:
			dir -= flat.normalized()
	elif dist > MELEE_RANGE * 0.7 or not sees:
		dir = flat
		if route.size() > 2:
			dir = arena.cell_center(route[1].x, route[1].y) - position
			if Vector2(dir.x, dir.z).length() < 0.5:
				route.remove_at(0)
	dir.y = 0
	dir = dir.normalized()
	# Keep enemies from stacking on top of each other.
	for other in get_tree().get_nodes_in_group("enemies"):
		var away: Vector3 = position - other.position
		away.y = 0
		if other != self and away.length() < 1.2:
			dir += away.normalized() * (1.2 - away.length())
	var pace := speed * (0.4 if slow > 0 else 1.0) * (0.5 if crawling else 1.0)
	if kind == "boss":
		pace *= rush(delta, dist)
	var want := dir * pace
	velocity.x = move_toward(velocity.x, want.x, 30 * delta)
	velocity.z = move_toward(velocity.z, want.z, 30 * delta)
	velocity.y -= 18 * delta
	move_and_slide()
	shamble(Vector2(velocity.x, velocity.z).length() * delta)
	if crawling:
		drip_time -= delta
		if drip_time <= 0:
			drip_time = 0.22
			arena.drip(position - basis.z * -0.6, 0.35)
	if is_on_wall() and holding:
		strafe = -strafe

	if arena.over:
		return
	attack -= delta
	if holding:
		if attack <= 0:
			attack = randf_range(1.4, 2.2)
			spit()
	elif kind != "spitter" and sees and dist < MELEE_RANGE * size and absf(to.y) < 2 and attack <= 0:
		attack = 0.8
		arena.play("snarl", position)
		arena.player.hurt(maxi(damage * (1 - 0.3 * int(is_lost(3)) - 0.3 * int(is_lost(5))), 1), position)

func spit() -> void:
	var orb := Orb.new()
	orb.arena = arena
	orb.position = position + Vector3.UP * (0.6 if crawling else 1.4)
	orb.velocity = (arena.player.position + Vector3.UP * 1.2 - orb.position).normalized() * 13
	arena.game.add_child(orb)
	arena.play("orb", orb.position)

# Bosses stop, glow, then run at you.
func rush(delta: float, dist: float) -> float:
	var before := charge
	charge -= delta
	if charge > 2.1:
		return 1.0
	if before > 2.1:
		if not sees or dist < 5:
			charge = 2.5
			return 1.0
		arena.play("roar", position)
		skin.emission_energy_multiplier = 2
	if charge > 1.4:
		return 0.0
	if charge <= 0:
		charge = CHARGE_EVERY
		skin.emission_energy_multiplier = 0
	return 4.0

func hurt(amount: int, head := false) -> void:
	if Engine.get_physics_frames() - recent_frame > 15:
		recent_frame = Engine.get_physics_frames()
		recent = 0
	recent += amount
	if health <= 0:
		return
	if arena.insta > 0:
		amount = amount * 3 if kind == "boss" else health
	if frozen > 0:
		frozen = 0
		tint()
		arena.play("shatter", position)
		arena.burst(position + Vector3.UP, Color("a8f0ff"), 40)
		shattered = true
		amount = maxi(amount, max_health / 8 if kind == "boss" else health)
		health -= amount
		arena.blast(position + Vector3.UP, 3, shatter, false)
	else:
		health -= amount
	arena.burst(middle(), Color("6a0808"), 6, 0.055)
	flinch = 1.0
	if health <= 0:
		if head:
			arena.earn(50)
		die()
		if head and kind != "boss":
			pop(1)
		blow_up.call_deferred() # once every pellet has landed
	elif cold < 1:
		skin.emission_energy_multiplier = 1.5
		create_tween().tween_property(skin, "emission_energy_multiplier", 0.0, 0.15)

func die() -> void:
	health = 0
	arena.spray(middle(), away(), 1.2)
	arena.play("kill", position)
	remove_from_group("enemies")
	collision_layer = 0
	held = 0
	add_to_group("bodies")
	if rising > 0 and not torn_out(): # still in the ground
		set_physics_process(false)
		var sink := create_tween()
		sink.tween_property(self, "position:y", position.y - DEPTH, 0.6)
		sink.tween_callback(queue_free)
	else:
		limp(not shattered)
		for b in parts:
			b.collision_layer &= ~Arena.ENEMY # shots go through the dead
		if not kick:
			kick = (position - arena.player.position).normalized() * 3.5 + Vector3.UP * 1.5
		shove(kick)
	arena.enemy_died(self)

# Where to bleed from: the chest, or just above the grave if that's still in it.
func middle() -> Vector3:
	var at := position + Vector3.UP * 1.1
	if rising > 0:
		at.y = maxf(at.y, ground + 0.3)
	return at

# Killed halfway out of its grave: what's still in the ground stays there, and the rest is a body like any other.
# Returns false if the chest isn't out yet; then whatever does stick out bursts.
func torn_out() -> bool:
	var chest_out: bool = pieces[0].mesh.global_position.y > ground + 0.1
	for i in range(1, 6):
		var piece := pieces[i]
		if piece.has("gone"):
			continue
		if piece.mesh.global_position.y < ground:
			piece.left = 0.0
			remove_piece(piece)
		elif not chest_out:
			pop(i)
	if chest_out:
		rising = 0
	return chest_out

func away() -> Vector3:
	return (global_position + Vector3.UP - arena.player.camera.global_position).normalized()

# --- Losing pieces ---

func blow_up() -> void:
	if recent >= max_health * OVERKILL and rising <= 0:
		blow_apart(0.65)

# Each part but the torso has this chance to come off, whole or in bits.
func blow_apart(chance: float) -> void:
	if kind == "boss":
		return
	for i in range(1, 6):
		if randf() < chance:
			if randf() < 0.5:
				pop(i)
			else:
				sever(i, kick + away() * 3 + random_direction() * 4 + Vector3.UP * 3)
	var torso := pieces[0]
	Gore.carve(torso, Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.15, 0.15)), 0.24)
	if not torso.has("dirty"):
		torso.dirty = true
		settle.call_deferred(0)
	arena.spray(torso.mesh.global_position, (away() + Vector3.UP * 0.6).normalized(), 2.5)
	arena.play("chest", position)

# Bursts a part into bits.
func pop(i: int) -> void:
	var piece := pieces[i]
	if piece.has("gone"):
		return
	Gore.split(piece)
	var d: Vector3i = piece.dims
	for corner in 8:
		var bit := PackedByteArray()
		bit.resize(piece.cells.size())
		for n in bit.size():
			var c := Vector3i(n % d.x, n / d.x % d.y, n / (d.x * d.y))
			if int(c.x * 2 >= d.x) + 2 * int(c.y * 2 >= d.y) + 4 * int(c.z * 2 >= d.z) == corner:
				bit[n] = piece.cells[n]
		if bit.count(1):
			var out := Vector3(corner % 2, corner / 2 % 2, corner / 4) - Vector3.ONE / 2
			arena.add_gib(piece, bit, piece.mesh.global_basis.orthonormalized() * out * randf_range(4, 8) + away() * 3 + Vector3.UP * randf_range(2, 5))
	arena.spray(piece.mesh.global_position, (away() + Vector3.UP).normalized(), 1.8)
	arena.play("head" if i == 1 else "rip", position)
	piece.left = 0.0
	remove_piece(piece)

# Which body part a shot meets: the piece and where on it. Empty if it slips past them all.
func struck(from: Vector3, dir: Vector3) -> Dictionary:
	var found := {}
	var nearest := INF
	for i in pieces.size():
		if pieces[i].has("gone"):
			continue
		var at: Variant = Gore.meet(pieces[i], from, dir)
		if at == null:
			continue
		var where: Vector3 = pieces[i].mesh.global_transform * at
		if where.distance_to(from) < nearest:
			nearest = where.distance_to(from)
			found = {piece = i, on_piece = at, position = where}
	return found

func wound(i: int, at: Vector3, power: int) -> void:
	var piece := pieces[i]
	if piece.has("gone") or kind == "boss" and i < 2 and piece.get("left", 1.0) < BOSS_LEAST:
		return
	var radius := clampf(0.1 + power * 0.0012, 0.1, 0.24) * (0.75 if i > 1 else 1.0) * (0.6 if kind == "boss" else 1.0)
	var chunks := Gore.carve(piece, at, radius)
	arena.spray(piece.mesh.global_transform * at, away(), clampf(0.25 + power * 0.008, 0.3, 1.5) if chunks else 0.3)
	if not piece.has("dirty"): # several pellets, one rebuild
		piece.dirty = true
		# Just after the bang, or you wouldn't hear it. Big guns sound deeper.
		get_tree().create_timer(randf_range(0.03, 0.07), false).timeout.connect(arena.play.bind("gore", global_position + Vector3.UP, clampf(1.15 - power * 0.0025, 0.7, 1.15) * randf_range(0.9, 1.1)))
		if i > 0 and randf() < 0.35: # bone
			arena.play("crack", position, randf_range(1.0, 1.4))
		settle.call_deferred(i)

func is_lost(i: int) -> bool:
	return pieces[i].get("left", 1.0) < LOSE[i]

# Drops what came loose and redraws the rest.
func settle(i: int) -> void:
	var piece := pieces[i]
	piece.erase("dirty")
	if piece.has("gone"):
		return
	var was_lost := is_lost(i)
	var fell := Gore.loose(piece)
	if fell.count(1) > 3:
		arena.play("chunk", position)
		arena.add_gib(piece, fell, (piece.mesh.global_position - arena.player.position).normalized() * 3 + Vector3.UP * 2)
	piece.mesh.material_override = null
	piece.mesh.mesh = Gore.build(piece, piece.cells, arena.flesh, arena.bone)
	if piece.left == 0 and i > 0: # the rest of the ragdoll hangs on the torso
		remove_piece(piece)
	if is_lost(i) and not was_lost:
		if i > 1 and fell.count(1) <= 3 and piece.left > 0: # hanging by a thread
			sever(i, Vector3.UP * 2)
		lose(i)

func lose(i: int) -> void:
	arena.play("crack", position)
	if i < 2:
		if kind != "boss" and health > 0:
			hurt(health, i == 1)
			if i == 0:
				blow_apart(1)
	elif i in [2, 4]:
		crawling = true
		if not parts:
			set_hull()

# Takes a whole part off.
func sever(i: int, speed_now: Vector3) -> void:
	var piece := pieces[i]
	if piece.has("gone"):
		return
	Gore.split(piece)
	arena.add_gib(piece, piece.cells, speed_now)
	arena.play("rip", position)
	piece.left = 0.0
	remove_piece(piece)

func remove_piece(piece: Dictionary) -> void:
	piece.gone = true
	piece.mesh.hide()
	var torso: Node3D = pieces[0].mesh
	var stump := torso.to_local(piece.mesh.global_transform * piece.root)
	arena.bleed(torso, stump, stump.normalized(), 2.5)
	if piece.has("part"):
		if piece.has("link"):
			joints.erase(piece.link)
			piece.link.queue_free()
		piece.node.reparent(body) # it still gets moved after standing up, so it can't go with the part
		parts.erase(piece.part)
		piece.part.queue_free()
		piece.erase("part")
		piece.erase("link")

# Crawlers lie flat.
func set_hull() -> void:
	if crawling:
		hull.shape.radius = 0.35 * size
		hull.shape.height = 1.7 * size
		hull.rotation.x = PI / 2
		hull.position.y = 0.36 * size

# --- What special guns do to it ---

func tint() -> void:
	cold = 0.0
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0

# Out of the ground right away, so it can be moved.
func unearth() -> void:
	if rising > 0:
		rising = 0
		position.y = ground

# Lets go of its muscles: every body part becomes a physical object.
func limp(joined := true) -> void:
	if parts:
		return
	hull.disabled = true
	getting_up = 0
	pinned = 0
	for piece in pieces:
		if piece.has("gone"):
			continue
		var node: Node3D = piece.node
		piece.rest = node.transform
		var b := RigidBody3D.new()
		b.top_level = true
		b.mass = piece.mass
		b.continuous_cd = true # or fast ones go through walls
		b.angular_damp = 0.6
		b.collision_layer = Arena.ENEMY
		b.collision_mask = Arena.WORLD
		if parts.is_empty(): # only torsos bump into each other, which is enough and much cheaper
			b.collision_layer |= Arena.BODY
			b.collision_mask |= Arena.BODY
		b.set_meta("zombie", self)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		var box := Gore.bounds(piece)
		shape.shape.size = box.size * size
		b.add_child(shape)
		add_child(b)
		b.global_transform = Transform3D(node.global_basis.orthonormalized(), piece.mesh.global_transform * box.get_center())
		b.linear_velocity = velocity
		b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
		if joined and parts:
			piece.link = join(b, node.global_transform * piece.joint, piece.bend)
		node.reparent(b)
		parts.append(b)
		piece.part = b

func join(b: RigidBody3D, at: Vector3, bend: float) -> Joint3D:
	var j := ConeTwistJoint3D.new()
	j.top_level = true
	j.swing_span = bend
	j.twist_span = 0.4
	add_child(j)
	# The joint's x axis runs down the limb.
	var along := (b.global_position - at).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	j.global_transform = Transform3D(Basis(along, side, along.cross(side)), at)
	j.node_a = j.get_path_to(parts[0])
	j.node_b = j.get_path_to(b)
	joints.append(j)
	return j

func shove(speed_now: Vector3) -> void:
	for b in parts:
		b.linear_velocity = speed_now * randf_range(0.85, 1.15)
		b.sleeping = false

func random_direction() -> Vector3:
	return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()

func launch(dir: Vector3, power: float) -> void:
	if kind == "boss" or health <= 0 and rising > 0:
		return
	unearth()
	limp()
	held = 0
	thrown = health > 0
	resting = 0
	dir.y = 0
	toss = dir.normalized() * power
	toss_time = TOSS_TIME if power > 0 else 0.0
	shove(toss + Vector3.UP * minf(power * 0.6, 9))
	parts[0].angular_velocity = random_direction() * randf_range(2, 9)

func grab(at: Vector3) -> void:
	if kind == "boss":
		slow = HELD_TIME
		return
	unearth()
	limp()
	held = HELD_TIME
	thrown = true
	resting = 0
	held_at = at
	spin = random_direction() * randf_range(1.5, 8)
	orbit = random_direction() * randf_range(0.6, 2.2)
	orbit_axis = random_direction()
	orbit_speed = randf_range(0.6, 3) * [-1, 1].pick_random()
	shove(Vector3.UP * randf_range(2, 5)) # not all at once

func tumble(delta: float) -> void:
	var torso := parts[0]
	position = torso.position + Vector3.DOWN * 0.9 * size
	if health <= 0:
		left -= delta
		drip_time -= delta
		if drip_time <= 0 and left > BODY_TIME - 2.5: # a trail, then a pool
			drip_time = 0.12
			arena.drip(torso.position + Vector3(randfn(0, 0.25), 0, randfn(0, 0.25)), 0.5)
		if left <= 0:
			rot_away()
	if held > 0:
		held -= delta
		orbit = orbit.rotated(orbit_axis, orbit_speed * delta)
		var pull := ((held_at + orbit - torso.position) * 5).limit_length(16)
		torso.linear_velocity = torso.linear_velocity.lerp(pull, 1 - exp(-6 * delta))
		torso.angular_velocity = torso.angular_velocity.lerp(spin, 1 - exp(-8 * delta))
		return
	if toss_time > 0:
		toss_time -= delta
		torso.linear_velocity = Vector3(toss.x, torso.linear_velocity.y, toss.z)
		speed_before = toss
		return
	var stopped := (speed_before - torso.linear_velocity).length() > 7
	if stopped or speed_before.y < -2.5 and torso.linear_velocity.y > -0.5:
		arena.play("thud", position)
	speed_before = torso.linear_velocity
	if health <= 0:
		return
	resting = resting + delta if torso.linear_velocity.length() < 1.2 else 0.0
	if impact and (stopped or resting > 0.2):
		var landed := impact
		impact = 0
		hurt(landed)
		return
	if resting < 0.35:
		return
	# Landed on the edge: over it goes.
	var out := position - position.clamp(Vector3(2, -INF, 2), Vector3((Arena.COLS - 1) * Arena.CELL, INF, (Arena.ROWS - 1) * Arena.CELL))
	if out:
		shove(out.normalized() * 4 + Vector3.UP * 3)
		resting = 0
		return
	stand()

# Its body parts swing back into place while it gets to its feet.
func stand() -> void:
	var floor_hit: Dictionary = arena.ray(parts[0].position, parts[0].position + Vector3.DOWN * 3, Arena.WORLD)
	if not floor_hit:
		return
	position = floor_hit.position
	velocity = Vector3.ZERO
	body.rotation = Vector3(-1.42, 0, 0) if crawling else Vector3.ZERO
	body.position = Vector3(0, 0.22, 0.85) if crawling else Vector3.ZERO
	set_hull()
	var rise := create_tween().set_parallel()
	for piece in pieces:
		if piece.has("gone"):
			continue
		piece.node.reparent(body)
		rise.tween_property(piece.node, "transform", piece.rest, GET_UP)
		piece.erase("part")
		piece.erase("link")
	for b in parts:
		b.queue_free()
	for j in joints:
		j.queue_free()
	parts.clear()
	joints.clear()
	hull.disabled = false
	thrown = false
	getting_up = GET_UP
	think = 0

# The dead sink into the floor.
func rot_away() -> void:
	remove_from_group("bodies")
	set_physics_process(false)
	var sink := create_tween().set_parallel()
	for b in parts:
		b.freeze = true
		sink.tween_property(b, "position:y", b.position.y - 0.8, 1.0)
	sink.chain().tween_callback(queue_free)

func nail(dir: Vector3, fuse: float, power: int) -> void:
	slow = 2.5
	dir.y = 0
	push = dir.normalized()
	if health > 0 and rising <= 0 and not parts and kind != "boss" and arena.ray(position + Vector3.UP * 0.9, position + Vector3.UP * 0.9 + push * 3, Arena.WORLD):
		pinned = 2.0
	if fuse:
		create_tween().tween_callback(func() -> void: arena.blast(position + Vector3.UP, fuse, power)).set_delay(1.0)

func chill(amount: float, hit: int, power: int) -> void:
	if frozen > 0 or health <= 0:
		return
	hurt(hit)
	if health <= 0:
		return
	shatter = power
	slow = 1.0
	cold += amount * (0.15 if kind == "boss" else 1.0)
	skin.emission = Color("7adfff")
	skin.emission_energy_multiplier = minf(cold, 1)
	if cold >= 1 and rising <= 0 and not parts:
		frozen = FREEZE_TIME
		arena.play("freeze", position)
