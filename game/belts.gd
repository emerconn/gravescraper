extends Node3D
# What the dead soldier was hung with (carrier.gd), once the load is on the floor: belts, magazines and an open crate. Walk over the pile, and
# every gun is full. If a player shot the soldier's belts, blew the soldier apart or set fire to the soldier, the load cooks off first (Cookoff), and what's left
# is half. There's a pile like that where a boss dies: everything the boss had swallowed.
# Every machine has a separate pile, and every player can take the pile once.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Bodies := preload("res://game/bodies.gd")
const Giants := preload("res://game/giants.gd")
const HARNESS := [Vector3(0.75, 0.62, 0.5), Vector3i(18, 15, 12)] # a shell of belts around the soldier's chest
const CRATE := [Vector3(0.68, 0.6, 0.36), Vector3i(15, 13, 8)]
const BRASS := Color("d8a23a")
const COPPER := Color("b8602a")
const GREEN := Color("6dff5a")
const REACH := 1.7
const COOKS := 2.1 # seconds

var arena: Node3D
var id := 0
var share := 1.0 # of what a gun holds
var swallowed := false # by a boss, so there's more in the pile, and what else the boss ate
var taken := false
var t := 0.0
var things: Array[RigidBody3D] = []
var glint := OmniLight3D.new()

# --- What the soldier wears ---

static func harness() -> Dictionary:
	return Giants.sculpt("harness", HARNESS[0], HARNESS[1], belt_block, {stuff = 3, root = Vector3.UP})

# Two belts across the soldier, one round the waist, and nothing in between: the player can still hit the soldier there.
static func belt_block(p: Vector3, c: Vector3i, _rng: RandomNumberGenerator) -> Variant:
	var d: Vector3i = HARNESS[1]
	var side := c.x == 0 or c.x == d.x - 1
	var face := c.z == 0 or c.z == d.z - 1
	if not side and not face and c.y != d.y - 1 or side and face:
		return null
	if c.y == d.y - 1 and absf(absf(p.x) - 0.62) > 0.2: # over the soldier's shoulders
		return null
	if c.y < 3: # round the soldier's waist
		return round_of(c.y, c.x + c.z) if c.y < 2 or (c.x + c.z) % 2 else null
	if side:
		return null
	for lean: float in [1.0, -1.0]:
		var off := p.y - lean * p.x * 1.25
		if absf(off) < 0.21 and (lean > 0 or c.z == 0 or p.y < 0.9):
			return round_of(int((off + 0.21) * 7.5), c.x)
	return null

# One row of a belt: links, brass, tips.
static func round_of(row: int, along: int) -> Color:
	if along % 2:
		return Color("2b2a22")
	return COPPER if row >= 2 else BRASS if row == 1 else BRASS * 0.78

static func crate() -> Dictionary:
	return Giants.sculpt("crate", CRATE[0], CRATE[1], crate_block, {stuff = 3, root = Vector3.UP})

static func crate_block(_p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
	var d: Vector3i = CRATE[1]
	if c.y > 9: # what sticks out of the crate: rounds, all over the place
		var hump := 12.4 - absf(c.x - 7) * 0.33 - absf(c.z - 3.5) * 0.2
		return null if c.y > hump or c.x in [0, d.x - 1] else round_of(c.y - 10, c.x + c.z)
	var rim := c.y == 9 or c.y == 0
	if c.y == 9 and c.x > 0 and c.x < d.x - 1 and c.z > 0 and c.z < d.z - 1:
		return Color("14130f")
	if c.x in [3, 11]: # the crate's straps
		return Color("241d15")
	if c.z in [0, d.z - 1] and c.y in [4, 5] and c.x > 4 and c.x < 10 and (c.x + c.y) % 2: # stencilled
		return Color("d8d2b4")
	return (Color("343a20") if rim or c.x in [0, d.x - 1] else Color("4c5430")) * (0.7 if rng.randf() < 0.08 else 1.0)

# A belt that hangs from one place to another, for `Bodies.prop`: that many rounds, this far down.
static func loop(from: Vector3, to: Vector3, sags: float, many: int) -> Array:
	var all := []
	for i in many:
		var u := i / float(many - 1)
		var at := from.lerp(to, u) + Vector3.DOWN * sags * 4 * u * (1 - u)
		var along := (to - from) + Vector3.DOWN * sags * 4 * (1 - 2 * u)
		var out := Vector3(0, 0, signf(from.z + to.z) if absf(from.z + to.z) > 0.1 else -1.0) if absf(from.x - to.x) > absf(from.z - to.z) else Vector3(signf(from.x + to.x), 0, 0)
		var turn := Basis.looking_at(out, along.normalized().cross(out)).get_euler() if absf(along.normalized().dot(out)) < 0.95 else Vector3.ZERO
		var b := Basis.from_euler(turn)
		all.append([BRASS * (1.0 if i % 3 else 0.8), Vector3(0.024, 0.075, 0.024), at, turn])
		all.append([COPPER, Vector3(0.016, 0.03, 0.016), at + b * Vector3(0, 0.05, 0), turn])
		if i % 2 == 0:
			all.append(["23221c", Vector3(0.05, 0.02, 0.03), at + b * Vector3(0, -0.01, 0), turn])
	return all

# What swings from the soldier's belt, and what's round the arm: names for `Bodies.prop`, and what the parts are made of.
static func trimmings() -> Dictionary:
	return {
		loops = loop(Vector3(-0.24, 0.1, -0.2), Vector3(0.1, 0.1, -0.2), 0.27, 15) + loop(Vector3(0.27, 0.12, -0.1), Vector3(0.27, 0.12, 0.2), 0.34, 14) + loop(Vector3(-0.27, 0.12, -0.12), Vector3(-0.27, 0.12, 0.18), 0.24, 12) + loop(Vector3(-0.1, 0.1, 0.21), Vector3(0.24, 0.1, 0.21), 0.3, 13),
		sleeve = wound(0.13, 3.2, 17),
		helmet = [["474d2e", Vector3(0.46, 0.13, 0.48), Vector3(0, 0.15, 0.01)], ["4e5533", Vector3(0.4, 0.09, 0.42), Vector3(0, 0.25, 0.01)], ["3d4328", Vector3(0.28, 0.05, 0.3), Vector3(0, 0.31, 0.01)], ["3a4026", Vector3(0.5, 0.035, 0.1), Vector3(0, 0.1, -0.24), Vector3(0.25, 0, 0)],
			["20211a", Vector3(0.05, 0.05, 0.02), Vector3(0.1, 0.17, -0.235)], ["1a1712", Vector3(0.02, 0.34, 0.03), Vector3(0.215, -0.06, -0.02)], ["1a1712", Vector3(0.02, 0.34, 0.03), Vector3(-0.215, -0.06, -0.02)]],
		light = [[Arena.glow(GREEN, 4.5), Vector3(0.045, 0.24, 0.045), Vector3.ZERO], ["1c2416", Vector3(0.055, 0.05, 0.055), Vector3(0, 0.13, 0)], ["1c2416", Vector3(0.055, 0.04, 0.055), Vector3(0, -0.13, 0)]],
	}

# Round an arm that hangs down.
static func wound(wide: float, turns: float, many: int) -> Array:
	var all := []
	for i in many:
		var u := i / float(many - 1)
		var a := u * TAU * turns
		var at := Vector3(cos(a) * wide, lerpf(0.13, -0.13, u), sin(a) * wide)
		all.append([BRASS * (1.0 if i % 3 else 0.8), Vector3(0.024, 0.075, 0.024), at, Vector3(0, -a, 0)])
		all.append([COPPER, Vector3(0.016, 0.03, 0.016), at + Vector3(0, 0.05, 0), Vector3(0, -a, 0)])
	return all

static func trimming(name: String) -> MeshInstance3D:
	return Bodies.prop(name, trimmings()[name]) if name not in Bodies.props else Bodies.prop(name, [])

# --- On the floor ---

# speed: how the load was moving. Each part falls alone.
func scatter(speed: Vector3) -> void:
	add_to_group("piles")
	top_level = true
	glint.light_color = Color("ffc65a")
	glint.omni_range = 3.6
	glint.light_energy = 0.9
	glint.position = Vector3.UP * 0.5
	add_child(glint)
	var rng := RandomNumberGenerator.new()
	rng.seed = id
	var all := ["crate"] if share == 1 and not swallowed else []
	all += ["belt", "belt", "mag", "belt", "mag", "mag", "belt"].slice(0, 7 if share == 1 else 4)
	if swallowed:
		all = ["belt", "skull", "mag", "belt", "crate", "bone", "mag", "belt", "helmet", "belt", "mag", "bone", "skull", "mag"]
	for i in all.size():
		var m := MeshInstance3D.new()
		m.mesh = thing(all[i])
		m.material_override = Arena.coat if all[i] == "crate" else null
		var turned := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)
		var from := Transform3D(turned, position + Vector3(rng.randfn(0, 0.25), 0.7 + i * 0.12, rng.randfn(0, 0.25)))
		var b := body(m, from, speed * 0.5 + Vector3(rng.randfn(0, 1.3), rng.randf_range(0.5, 2.6), rng.randfn(0, 1.3)) * (1.15 if swallowed else 1.0))
		things.append(b)
	if swallowed: # and the load was in the boss for a while
		arena.play("swallowed_load", position)
		arena.only_here(func() -> void:
			arena.spray(position, Vector3.UP, 3.5)
			for i in 6:
				arena.splat(Vector3(position.x + randfn(0, 1.0), arena.floor_y(maxi(arena.wave, 1)) + 0.01, position.z + randfn(0, 1.0)), Vector3.UP, randf_range(1.0, 2.4)))

static var shapes := {}

static func thing(what: String) -> Mesh:
	if what == "crate":
		return crate().mesh
	if what == "helmet":
		return keep(trimming("helmet"))
	if what not in shapes:
		var root := Node3D.new()
		match what:
			"belt": # the belt lies in a bend
				for b: Array in loop(Vector3(-0.42, 0, 0), Vector3(0.42, 0, 0.0), 0.1, 22):
					var part := Arena.mesh_box(b[1], Arena.matte(Color(b[0])), b[2])
					part.rotation = b[3]
					root.add_child(part)
			"mag":
				root.add_child(Arena.mesh_box(Vector3(0.06, 0.24, 0.11), Arena.matte(Color("2c2e2a")), Vector3.ZERO))
				root.add_child(Arena.mesh_box(Vector3(0.066, 0.02, 0.116), Arena.matte(Color("474a42")), Vector3(0, -0.11, 0)))
				for i in 3:
					root.add_child(Arena.mesh_box(Vector3(0.03, 0.024, 0.09), Arena.matte(BRASS), Vector3(0, 0.125 + i * 0.012, 0.0)))
			"skull":
				var bone := Arena.matte(Giants.BONE)
				root.add_child(Arena.mesh_box(Vector3(0.22, 0.17, 0.25), bone, Vector3(0, 0.05, 0)))
				root.add_child(Arena.mesh_box(Vector3(0.15, 0.09, 0.14), bone, Vector3(0, -0.07, -0.05)))
				for side: float in [-1, 1]:
					root.add_child(Arena.mesh_box(Vector3(0.06, 0.06, 0.02), Arena.matte(Color("120a08")), Vector3(side * 0.055, 0.03, -0.125)))
			"bone":
				root.add_child(Arena.mesh_box(Vector3(0.05, 0.42, 0.05), Arena.matte(Giants.BONE), Vector3.ZERO))
				for up: float in [-1, 1]:
					root.add_child(Arena.mesh_box(Vector3(0.11, 0.07, 0.08), Arena.matte(Giants.BONE * 0.9), Vector3(0, up * 0.22, 0)))
		shapes[what] = Arena.merge(root).mesh
		root.free()
	return shapes[what]

# The node's mesh, without the rest of the node.
static func keep(m: MeshInstance3D) -> Mesh:
	var mesh := m.mesh
	m.free()
	return mesh

func body(m: MeshInstance3D, from: Transform3D, speed: Vector3) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.physics_interpolation_mode = Arena.GLIDES
	b.top_level = true
	b.collision_layer = 0
	b.collision_mask = Arena.SOLID
	b.angular_damp = 3.0
	b.mass = 4
	b.continuous_cd = true
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	var box := m.mesh.get_aabb()
	shape.shape.size = box.size.max(Vector3.ONE * 0.05)
	b.add_child(shape)
	m.position = -box.get_center()
	b.add_child(m)
	b.transform = from
	b.linear_velocity = speed
	b.angular_velocity = speed.cross(Vector3.UP) * 2 + Vector3(0, 2, 0)
	b.contact_monitor = true
	b.max_contacts_reported = 1
	b.body_entered.connect(func(_on: Node) -> void: arena.play("brass_pile", b.position, randf_range(0.85, 1.2), -2), CONNECT_ONE_SHOT)
	add_child(b)
	return b

func _physics_process(delta: float) -> void:
	t += delta
	glint.light_energy = 0.8 + 0.3 * sin(t * 3)
	if things and not taken:
		var middle := Vector3.ZERO
		for b in things:
			middle += b.position / things.size()
		glint.position = middle - position + Vector3.UP * 0.5
	var p = arena.player
	if taken or t < 0.5 or p.down or arena.over:
		return
	for b in things:
		if (b.position - p.position).length() < REACH:
			take()
			return

# The whole pile comes up to the player, and into every gun the player has.
func take() -> void:
	taken = true
	var p = arena.player
	if p.guns.all(p.loadout.is_full) and not p.suit:
		taken = false
		return
	arena.carriers.gone(self)
	for g: Dictionary in p.guns:
		if share == 1:
			p.loadout.fill(g)
		else:
			g.ammo = maxi(g.ammo, g.stats.mag)
			g.reserve = mini(g.reserve + int(g.stats.reserve * share), g.stats.reserve)
	if p.suit:
		p.suit.left = p.suit.LASTS
	arena.play("belt_haul")
	arena.play("full_load" if share == 1.0 else "short_belt")
	arena.hud.announce("EVERY GUN IS FULL" if share == 1 else "HALF THE AMMO WAS LEFT")
	p.body.speed += Vector3(0, -1.0, -0.3)
	p.arms.speed += Vector3(0, 0.9, 0.5)
	var comes := create_tween().set_parallel()
	for i in things.size():
		var m: MeshInstance3D = things[i].get_child(1)
		var at := m.global_transform
		var belt_part := MeshInstance3D.new()
		belt_part.mesh = m.mesh
		belt_part.material_override = m.material_override
		p.camera.add_child(belt_part)
		belt_part.global_transform = at
		things[i].queue_free()
		var there := Vector3(randf_range(-0.3, 0.3), -0.6, -0.35)
		comes.tween_property(belt_part, "position", there, 0.34 + i * 0.03).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		comes.tween_property(belt_part, "scale", Vector3.ONE * 0.5, 0.34 + i * 0.03)
		comes.tween_callback(belt_part.queue_free).set_delay(0.36 + i * 0.03)
		if i % 2 == 0:
			comes.tween_callback(arena.play.bind("brass_feeds", null, randf_range(0.9, 1.3), -2)).set_delay(0.2 + i * 0.03)
	things.clear()
	comes.chain().tween_callback(queue_free)

# A bang nearby.
func burns() -> void:
	if taken or share < 1 or swallowed:
		return
	arena.carriers.cook(id, middle_of(), null)
	share = 0.5
	for b in things.slice(4):
		b.linear_velocity = Vector3(randfn(0, 4), randf_range(3, 7), randfn(0, 4))
	things[0].linear_velocity = Vector3(randfn(0, 3), 7, randfn(0, 3))
	t = -COOKS

func middle_of() -> Vector3:
	return things.reduce(func(sum: Vector3, b: RigidBody3D) -> Vector3: return sum + b.position / things.size(), Vector3.ZERO) if things else position

# --- Two seconds of the load going off without a shooter ---

# Cartridges pop and fly in every direction. Each machine shows the cookoff from the same seed, looks after the machine's own player, and hurts the
# zombies that the machine moves.
class Cookoff extends Node3D:
	const EVERY := 0.035
	const HURTS := {enemy = 45, you = 7}
	const NEAR := 4.5
	var arena: Node3D
	var on: Node3D # the soldier who still wears the load, or null
	var rng := RandomNumberGenerator.new()
	var t := 0.0
	var next := 0.0
	var light := OmniLight3D.new()
	var ends: Callable

	func _ready() -> void:
		light.light_color = Color("ffb050")
		light.omni_range = 7
		add_child(light)
		arena.play("belt_scorch", position)

	func middle() -> Vector3:
		var chest: Variant = on.pieces[0].get("mesh") if is_instance_valid(on) and on.pieces else null
		return chest.global_position if is_instance_valid(chest) else position # the load may have blown the chest to pieces, and then the load goes off where the chest was

	func _physics_process(delta: float) -> void:
		t += delta
		position = middle()
		light.light_energy = randf_range(1, 6) * (1.0 if t < COOKS else 0.0)
		if t >= COOKS:
			set_physics_process(false)
			if ends:
				ends.call()
			queue_free()
			return
		next -= delta
		while next <= 0:
			next += EVERY * lerpf(1.4, 0.8, sin(clampf(t / COOKS, 0, 1) * PI))
			pop()

	func pop() -> void:
		var from := position + Vector3(rng.randfn(0, 0.2), rng.randfn(0.05, 0.2), rng.randfn(0, 0.2))
		var dir := Vector3(rng.randfn(0, 1), rng.randfn(0.15, 0.5), rng.randfn(0, 1)).normalized()
		if rng.randi() % 6 == 0: # every zombie or player this near gets some cartridges
			var near: Array = arena.near(position, NEAR).filter(func(e: Node3D) -> bool: return e != on) + ([arena.player] if arena.player.position.distance_to(position) < NEAR else [])
			if near:
				dir = (near.pick_random().position + Vector3(randfn(0, 0.25), randf_range(0.5, 1.5), randfn(0, 0.25)) - from).normalized()
		var hit: Dictionary = arena.ray(from + dir * 0.4, from + dir * 16, Arena.WORLD | Arena.ENEMY | Arena.PLAYER)
		var to: Vector3 = hit.position if hit else from + dir * 16
		var was: bool = arena.quiet
		arena.quiet = true
		arena.tracer(from, to, Color("ffd27a"), 0.022, 0.06)
		arena.quiet = was
		arena.only_here(func() -> void:
			var flash = arena.burst(from, Color("ffd890"), 5, 0.12)
			flash.shine = 4
			flash.life = 0.1
			flash.fastest = 2
			var brass = arena.burst(from, BRASS, 3, 0.035)
			brass.direction = Vector3.UP
			brass.spread = 50
			brass.slowest = 2
			brass.fastest = 6
			brass.life = 0.8
			if rng.randi() % 3 == 0:
				var smoke = arena.burst(from, Color("8a857c"), 3, 0.22)
				smoke.direction = Vector3.UP
				smoke.fastest = 1.6
				smoke.gravity = 0.6
				smoke.life = 1.2
				smoke.shrinks = true
			if hit:
				arena.burst(to, Color("ffc060"), 4))
		arena.sounds.cartridge(from, to, hit and hit.collider.collision_layer & Arena.WORLD, rng.randi() % 3 == 0, rng.randf_range(0.86, 1.13))
		if not hit:
			return
		var who = hit.collider.get_meta("zombie") if hit.collider.has_meta("zombie") else hit.collider
		if who == arena.player:
			arena.player.hurt(HURTS.you, from)
		elif who is Arena.Enemy and who != on and arena.is_ours(who):
			var met: Dictionary = who.struck(from, dir)
			if met:
				who.wound(met.piece, met.on_piece, HURTS.enemy)
			who.hurt(int(HURTS.enemy * sqrt(Arena.Enemy.toughness(maxi(arena.wave, 1)))))
