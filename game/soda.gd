extends RefCounted
# The soda machine by the stairs, and what the player's hands do with a can: rip the can open, drink the soda in three gulps, head back,
# crush the can between both gloves and toss the can away. Each can is a perk that has a price (perks.gd). kit.gd calls `drink`.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Perks := preload("res://game/perks.gd")
# What's on each can, in blocks.
const ART := {
	skull = [".###.", "#.#.#", "#####", ".###.", ".#.#."],
	hands = ["#.#..", ".#.#.", "..#.#", ".#.#.", "#.#.."],
	feet = [".##..", ".##..", ".##..", "#####", "#####"],
	grip = [".###.", "#####", "####.", ".###.", ".###."],
}
const WIDE := 0.5 # of each window of the machine
# Seconds: the tab is ripped off, the can is at the player's mouth, each gulp, both gloves press on the can, the can gives way three times, the gloves open,
# one hand tosses the can, and the player has the gun back.
const OPENS := 0.42
const AT_MOUTH := 0.85
const GULPS := [0.98, 1.24, 1.5]
const PRESSED := 1.7
const BUCKLES := [2.0, 2.16, 2.34]
const OPENED := 2.46
const THROWN := 2.74
const OVER := 3.1
const LONG := [0.117, 0.078, 0.05, 0.028] # metres: the whole can, and the can after each time the can has given way
const FOLDS := 5 # rings that the can's wall folds into
const TOSSED := Vector3(-1.5, 1.9, -2.9) # m/s, as the player's eyes see the way
# The can, as the player's eyes see the can: [when, where, turned]. Between the gloves the can lies across.
const MOVES := [[0.0, Vector3(-0.2, -0.7, -0.3), Vector3(0.5, 0, 0.4)], [0.26, Vector3(-0.05, -0.13, -0.42), Vector3(0.25, 0.1, 0.06)], [0.5, Vector3(-0.05, -0.135, -0.41), Vector3(0.2, -0.1, 0.03)], [AT_MOUTH, Vector3(-0.012, -0.095, -0.215), Vector3(0.95, 0, 0)],
	[1.55, Vector3(-0.012, -0.045, -0.205), Vector3(1.75, 0, 0)], [1.88, Vector3(0, -0.11, -0.42), Vector3(0.3, 0, -PI / 2)], [OPENED, Vector3(0, -0.12, -0.4), Vector3(0.2, 0, -PI / 2)], [2.6, Vector3(-0.07, -0.1, -0.36), Vector3(1.15, 0.3, -0.5)], [THROWN, Vector3(-0.22, 0.06, -0.58), Vector3(0.6, 0.4, -0.3)]]
const BACK := [[0.0, 0.0], [0.6, 0.0], [AT_MOUTH, 0.16], [1.5, 0.42], [1.9, 0.0]] # how far your head goes

# Before all that the player's hand reaches into the machine, closes round the can that stands there, and pulls that can out (the user: the real can, no
# copy). Seconds in all, and the share of that until the hand has the can.
const PULLS := 0.75
const GRABS := 0.45
const PULLED := 0.26 # and there in MOVES the player goes on

const ROWS := [0.885, 1.095, 1.305, 1.515, 1.725] # how high the shelves of the machine are,
const IN_ROW := 5 # cans beside each other on a shelf, two deep,
const TAKES := 2 # and the shelf with the can the player takes

static var made := {} # built once

static func sold() -> Array:
	return Perks.ALL.keys().filter(func(id: String) -> bool: return Perks.ALL[id].has("price"))

# 12 cm tall, and eight-sided: four slabs through each other. crushed: how many times the can has given way.
static func can(id: String, crushed := 0) -> MeshInstance3D:
	var one := MeshInstance3D.new()
	one.mesh = look(id, crushed)
	return one

static func look(id: String, crushed := 0) -> Mesh:
	var key := id + str(crushed)
	if key not in made:
		var root := Node3D.new()
		var color := Color(Perks.ALL[id].color)
		var steel := Arena.matte(Color("b8bcc0"))
		var rng := Arena.seeded(7)
		var much := crushed / 3.0
		var short: float = LONG[crushed] / LONG[0]
		var folds: Array[Node3D] = [] # from the bottom up: each ring of the wall gets shorter, bulges, slips aside and tips
		for k in FOLDS + 1: # and the lids, with all that is between the lids
			var fold := Node3D.new()
			var wide: float = 1 + much * [0.32, 0.06, 0.36, 0.1, 0.28, 0.0][k]
			fold.position = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.008 * much
			fold.position.y = (k - (FOLDS - 1) / 2.0) * 0.1 / FOLDS * short if k < FOLDS else 0.0
			fold.basis = Basis.from_euler(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.24 * much) * Basis.from_scale(Vector3(wide, short, wide))
			root.add_child(fold)
			folds.append(fold)
		var put := func(size: Vector3, of: Material, at: Vector3) -> MeshInstance3D: # at: in a can that is whole
			var k := clampi(floori((at.y / 0.1 + 0.5) * FOLDS), 0, FOLDS - 1)
			var box := Arena.mesh_box(size, of, at - Vector3(0, (k - (FOLDS - 1) / 2.0) * 0.1 / FOLDS, 0))
			folds[k].add_child(box)
			return box
		for k in 4:
			for n in FOLDS:
				put.call(Vector3(0.062, 0.1 / FOLDS, 0.062 * 0.414), Arena.matte(color.darkened(0.25)), Vector3(0, (n - (FOLDS - 1) / 2.0) * 0.1 / FOLDS, 0)).rotation.y = k * PI / 4
			for y: float in [0.04, -0.04]:
				put.call(Vector3(0.0632, 0.006, 0.0632 * 0.414), Arena.matte(Color("14100e")), Vector3(0, y, 0)).rotation.y = k * PI / 4
			var lids := Arena.mesh_box(Vector3(0.05, 0.112, 0.05 * 0.414), steel)
			lids.rotation.y = k * PI / 4
			folds[FOLDS].add_child(lids)
		folds[FOLDS].add_child(Arena.mesh_box(Vector3(0.016, 0.004, 0.026), steel, Vector3(0, 0.0585, 0.004)))
		for side: float in [1, -1]:
			for y in 5:
				for x in 5:
					if ART[id][y][x] == "#":
						put.call(Vector3.ONE * 0.0096, Arena.glow(Color("fff4dc"), 0.35), Vector3((x - 2) * 0.0096 * side, 0.0192 - y * 0.0096, side * 0.0286))
		made[key] = Arena.merge(root).mesh
		root.free()
	return made[key]

# The cans on the shelves of one window of the machine, as big as the can in the player's hand (the user, 2026-12-31: the cans in the machine "look too big"), all in one
# draw. Only the front is painted. The can in the middle of the middle shelf is missing: that is the can the player takes.
static func stock(id: String) -> MultiMeshInstance3D:
	var key := id + " on the shelf"
	if key not in made:
		var root := Node3D.new()
		var color := Arena.matte(Color(Perks.ALL[id].color))
		for k in 4:
			for part: Array in [[Vector3(0.062, 0.1, 0.0257), color, 0.0], [Vector3(0.0632, 0.006, 0.0262), Arena.matte(Color("14100e")), 0.04], [Vector3(0.0632, 0.006, 0.0262), Arena.matte(Color("14100e")), -0.04], [Vector3(0.05, 0.112, 0.0207), Arena.matte(Color("b8bcc0")), 0.0]]:
				var box := Arena.mesh_box(part[0], part[1], Vector3(0, part[2], 0))
				box.rotation.y = k * PI / 4
				root.add_child(box)
		for y in 5:
			for x in 5:
				if ART[id][y][x] == "#":
					root.add_child(Arena.mesh_box(Vector3.ONE * 0.0096, Arena.glow(Color("fff4dc"), 0.35), Vector3((x - 2) * 0.0096, 0.0192 - y * 0.0096, 0.0286)))
		made[key] = Arena.merge(root).mesh
		root.free()
	var all := MultiMeshInstance3D.new()
	all.multimesh = Arena.many_of(made[key], ROWS.size() * IN_ROW * 2 - 1)
	all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := Arena.seeded(hash(id))
	var n := 0
	for row in ROWS.size():
		for k in IN_ROW * 2:
			if row == TAKES and k == IN_ROW / 2:
				continue
			all.multimesh.set_instance_transform(n, Transform3D(Basis(Vector3.UP, rng.randfn(0, 0.16)), place(row, k % IN_ROW, k / IN_ROW) + Vector3(rng.randf_range(-0.004, 0.004), 0, rng.randf_range(-0.006, 0.0))))
			n += 1
	return all

# Where a can stands, from the middle of a window on the floor.
static func place(row: int, k: int, behind := 0) -> Vector3:
	return Vector3((k - (IN_ROW - 1) / 2.0) * 0.083, ROWS[row] + 0.058, 0.2 - behind * 0.08)

# How many times the can has given way so many seconds into the drink, and how long the can is then. Each time takes a twentieth of a second.
static func given(t: float) -> int:
	return BUCKLES.filter(func(when: float) -> bool: return t >= when).size()

static func long(t: float) -> float:
	var n := given(t)
	return lerpf(LONG[n - 1], LONG[n], minf((t - BUCKLES[n - 1]) / 0.05, 1)) if n else LONG[0] * (1 - 0.05 * smoothstep(BUCKLES[0] - 0.1, BUCKLES[0], t))

# The can in the air, thrown by the player or by a friend: the can spins, hops and clatters.
static func flies(arena: Node3D, prop: MeshInstance3D, speed: Vector3) -> void:
	var b: RigidBody3D = arena.toss(prop, speed, "can_drop")
	b.angular_velocity = b.basis.y * 16 + Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	b.physics_material_override = PhysicsMaterial.new()
	b.physics_material_override.bounce = 0.45

# Two hands and a can. The perk is yours with the last gulp, or when something stops you before that.
static func drink(kit: RefCounted, delta: float) -> void:
	if kit.pulls < PULLS:
		pull_out(kit, delta)
		return
	var me: CharacterBody3D = kit.me
	var arena: Node3D = kit.arena
	var t: float = kit.t
	var id: String = kit.soda
	var prop: MeshInstance3D = kit.prop
	var at: Array = Armory.along(MOVES, t)
	var where: Vector3 = at[0]
	var turn: Vector3 = at[1]
	var other := int(me.graft.worn()) # with a brute's arm on, the player's right hand drinks, and the brute's arm only holds still
	var flip := Vector3(1 - 2 * other, 1, 1)
	if other:
		where *= flip
		turn *= Vector3(1, -1, -1)
	if t > PRESSED and ["shoot", "aim", "sprint", "melee"].any(func(key: String) -> bool: return Input.is_action_just_pressed(key)): # no time for that
		kit.cancel()
		me.click = me.DRAW + 0.1 if Input.is_action_just_pressed("shoot") else 0.0 # the shot comes as soon as the gun is up
		if Input.is_action_just_pressed("melee"):
			me.blows.melee()
		return
	where += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.0012 * smoothstep(BUCKLES[0] - 0.12, BUCKLES[0], t) * float(t < OPENED) # the player's arms strain
	if prop:
		prop.mesh = look(id, given(t))
		prop.position = where
		prop.rotation = turn
		prop.scale = Vector3(1, long(t) / LONG[given(t)], 1)
	for i in range(1, BACK.size()):
		if t <= BACK[i][0]:
			me.head.rotation.x += lerpf(BACK[i - 1][1], BACK[i][1], smoothstep(BACK[i - 1][0], BACK[i][0], t)) * arena.hud.movement.value
			break
	var left: Node3D = me.grabbing[1 - other]
	var right: Node3D = me.grabbing[other] # to the tab, away with the tab, and back for the other end of the can
	var press := smoothstep(PRESSED, PRESSED + 0.2, t) * (1 - smoothstep(OPENED, OPENED + 0.1, t)) # both palms flat on the ends of the can
	var half := Basis.from_euler(turn) * Vector3(0, long(t) / 2 + 0.017, 0)
	for i in 2:
		if not me.grabbing[i].has_node("busy"):
			Armory.shape(me.grabbing[i], "open", 1 - 2 * i, Vector2(0.026, 0), "busy")
		Armory.grasp(me.grabbing[i], press > 0.3)
	var firm := t > BUCKLES[0] - 0.1 and t < OPENED # the palms go exactly where the ends of the can go
	left.position = left.position.lerp(where - half if press > 0 else where + (Vector3(-0.035, -0.01, 0.025) if t < OPENED else Vector3(-0.03, -0.055, 0.03)) * flip if t < THROWN else (Vector3(-0.3, 0.02, -0.66) if t < THROWN + 0.08 else Vector3(-0.36, -0.8, -0.3)) * flip, 1 - exp(-delta * (90 if firm else 34 if t < THROWN else 13)))
	left.rotation = (Vector3(0.35, -0.35 * flip.x, -0.5 * flip.x) + Vector3(turn.x * 0.3, 0, 0)).lerp(Vector3(0.55, 0, PI / 2 * flip.x), press)
	right.position = right.position.lerp(where + half if t > PRESSED and t < OPENED else Vector3(0.36, -0.8, -0.3) * flip if t < 0.16 or t > 0.62 else where + Vector3(0.045, 0.085, 0.03) * flip if t < OPENS else Vector3(0.16, 0.0, -0.36) * flip, 1 - exp(-delta * (90 if firm else 20 if t < 0.62 or t > PRESSED and t < OPENED else 9)))
	right.rotation = Vector3(0.3, 0.5 * flip.x, 0.6 * flip.x).lerp(Vector3(0.55, 0, -PI / 2 * flip.x), press)
	if kit.once(OPENS):
		arena.play("can_tab")
		foam(me, where + Vector3(0, 0.07, 0), Color("fff4dc"), 14)
		me.wrist.speed += Vector3(0.5, 0.4, 0)
	for k in 3:
		if kit.once(GULPS[k]):
			arena.play("last_drop" if k == 2 else "drink", null, 1.07 - k * 0.14)
			me.neck.speed += Vector3(0.45, randf_range(-0.2, 0.2), 0)
			me.body.speed.y -= 0.12
			foam(me, where + Vector3(0.01, -0.03, -0.02), Color(Perks.ALL[id].color).lightened(0.3), 5)
	if kit.once(GULPS[2] + 0.12):
		give(kit)
	for k in 3:
		if kit.once(BUCKLES[k]):
			arena.play(["tin_fold", "crumple", "tin_flat"][k], null, 1.13 - k * 0.13)
			me.neck.speed += Vector3(-0.35, randf_range(-0.15, 0.15), 0)
			me.body.speed.z -= 0.12
			me.rattle(0.18 + k * 0.05)
			foam(me, where + half, Color(Perks.ALL[id].color).lightened(0.3), 12 - k * 5) # the last drops, out of the lid
	if kit.once(THROWN):
		me.neck.speed += Vector3(-0.3, 0.5, 0)
		throws(kit)

# The can flies off, however crushed the can is by then, and friends see the can fly.
static func throws(kit: RefCounted) -> void:
	var me: CharacterBody3D = kit.me
	if kit.pulls < PULLS or not is_instance_valid(kit.prop):
		return
	var speed: Vector3 = me.camera.global_basis * (TOSSED * Vector3(1 - 2 * int(me.graft.worn()), 1, 1)) + me.velocity
	kit.arena.play("toss_can")
	flies(kit.arena, kit.prop, speed)
	if kit.arena.coop:
		kit.arena.coop.net.tell("falls", ["can " + kit.soda, given(kit.t), speed])
	kit.prop.queue_free()
	kit.prop = null

static func pull_out(kit: RefCounted, delta: float) -> void:
	var me: CharacterBody3D = kit.me
	kit.pulls += delta
	kit.t = PULLED
	var u: float = clampf(kit.pulls / PULLS, 0, 1)
	var eyes: Transform3D = me.camera.global_transform
	var other := int(me.graft.worn())
	var flip := Vector3(1 - 2 * other, 1, 1)
	var at: Array = Armory.along(MOVES, PULLED)
	var home := eyes * Transform3D(Basis.from_euler(at[1] * Vector3(1, flip.x, flip.x)), at[0] * flip)
	var s := smoothstep(GRABS, 1.0, u)
	var can_at: Transform3D = kit.stood.interpolate_with(home, s)
	kit.prop.global_transform = can_at
	var big := can_at.basis.get_scale().y
	var left: Node3D = me.grabbing[1 - other]
	var grip: Vector3 = eyes.affine_inverse() * can_at.origin + Vector3(-0.035, -0.01, 0.025) * flip * lerpf(big, 1.0, s * s)
	left.position = left.position.lerp(grip, 1 - exp(-delta * (13 if u < GRABS else 40)))
	left.rotation = Vector3(0.35, -0.35 * flip.x, -0.5 * flip.x)
	var right: Node3D = me.grabbing[other]
	right.position = Vector3(0.36, -0.8, -0.3) * flip
	if u >= GRABS and kit.pulls - delta < GRABS * PULLS: # the can comes off the shelf
		me.arena.play("can_tray", kit.stood.origin)
		me.wrist.speed += Vector3(0.4, -0.5, 0)
		me.body.speed.z += 0.25

static func give(kit: RefCounted) -> void:
	if "drunk" in kit.happened:
		return
	kit.happened.drunk = true
	var me: CharacterBody3D = kit.me
	var perk: Dictionary = Perks.ALL[kit.soda]
	me.add_perk(kit.soda)
	kit.arena.hud.announce(perk.name)
	kit.arena.play("rush_soda")
	me.neck.speed += Vector3(1.0, 0, 0)
	me.rattle(0.4)
	var rush = kit.arena.burst(me.camera.global_position - me.camera.global_basis.z * 0.9 - Vector3.UP * 0.7, Color(perk.color), 40, 0.03)
	rush.shine = 0.8
	rush.direction = Vector3.UP
	rush.spread = 60
	rush.slowest = 1.0
	rush.fastest = 3.2
	rush.gravity = 1.5
	rush.shrinks = true
	rush.life = 0.9

static func foam(me: CharacterBody3D, from: Vector3, color: Color, many: int) -> void:
	var b = me.arena.burst(me.camera.global_transform * from, color, many, 0.008)
	b.direction = Vector3.UP
	b.spread = 45
	b.slowest = 0.2
	b.fastest = 1.1
	b.gravity = -5.0
	b.life = 0.45
