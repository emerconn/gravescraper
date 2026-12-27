extends RefCounted
# The soda machine by the stairs, and what the player's hands do with a can: rip the can open, drink the soda in three gulps, head back,
# crush the can and throw the can away. Each can is a perk that has a price (perks.gd). kit.gd calls `drink`.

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
# Seconds: the tab is ripped off, the can is at the player's mouth, each gulp, the can is empty, the player crushes the can, throws the can, and has the gun back.
const OPENS := 0.42
const AT_MOUTH := 0.85
const GULPS := [0.98, 1.24, 1.5]
const CRUSHED := 2.02
const THROWN := 2.3
const OVER := 2.6
# The can, as the player's eyes see the can: [when, where, turned]
const MOVES := [[0.0, Vector3(-0.2, -0.7, -0.3), Vector3(0.5, 0, 0.4)], [0.26, Vector3(-0.05, -0.13, -0.42), Vector3(0.25, 0.1, 0.06)], [0.5, Vector3(-0.05, -0.135, -0.41), Vector3(0.2, -0.1, 0.03)], [AT_MOUTH, Vector3(-0.012, -0.095, -0.215), Vector3(0.95, 0, 0)],
	[1.55, Vector3(-0.012, -0.045, -0.205), Vector3(1.75, 0, 0)], [1.85, Vector3(-0.06, -0.12, -0.42), Vector3(0.15, 0.3, 0.1)], [CRUSHED, Vector3(-0.06, -0.13, -0.43), Vector3(0.1, 0.2, 0.15)], [2.16, Vector3(-0.2, -0.05, -0.36), Vector3(0.6, 0.4, 0.4)], [THROWN, Vector3(-0.28, 0.06, -0.62), Vector3(-0.6, 0.4, 0.2)]]
const BACK := [[0.0, 0.0], [0.6, 0.0], [AT_MOUTH, 0.16], [1.5, 0.42], [1.9, 0.0]] # how far your head goes

# Before all that the player's hand reaches into the machine, closes round the can that stands there, and pulls that can out (the user: the real can, no
# copy). Seconds in all, and the share of that until the hand has the can. In the machine the cans are big, so the can gets smaller on the way.
const PULLS := 0.75
const GRABS := 0.45
const PULLED := 0.26 # and there in MOVES the player goes on

static var made := {} # built once

static func sold() -> Array:
	return Perks.ALL.keys().filter(func(id: String) -> bool: return Perks.ALL[id].has("price"))

# 12 cm tall, and eight-sided: four slabs through each other.
static func can(id: String) -> MeshInstance3D:
	if id not in made:
		var root := Node3D.new()
		var color := Color(Perks.ALL[id].color)
		var steel := Arena.matte(Color("b8bcc0"))
		var parts := [[Vector3(0.062, 0.1, 0.062), 0.0, Arena.matte(color.darkened(0.25))], [Vector3(0.05, 0.112, 0.05), 0.0, steel], [Vector3(0.0632, 0.006, 0.0632), 0.04, Arena.matte(Color("14100e"))], [Vector3(0.0632, 0.006, 0.0632), -0.04, Arena.matte(Color("14100e"))]]
		for p: Array in parts:
			for k in 4:
				var slab := Arena.mesh_box(p[0] * Vector3(1, 1, 0.414), p[2], Vector3(0, p[1], 0))
				slab.rotation.y = k * PI / 4
				root.add_child(slab)
		root.add_child(Arena.mesh_box(Vector3(0.016, 0.004, 0.026), steel, Vector3(0, 0.0585, 0.004)))
		for side: float in [1, -1]:
			for y in 5:
				for x in 5:
					if ART[id][y][x] == "#":
						root.add_child(Arena.mesh_box(Vector3.ONE * 0.0096, Arena.glow(Color("fff4dc"), 0.35), Vector3((x - 2) * 0.0096 * side, 0.0192 - y * 0.0096, side * 0.0286)))
		made[id] = Arena.merge(root).mesh
		root.free()
	var one := MeshInstance3D.new()
	one.mesh = made[id]
	return one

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
	var other := int(me.graft.worn()) # with a zombie's arm nailed on, the player's right hand drinks, and the zombie's arm only holds still
	var flip := Vector3(1 - 2 * other, 1, 1)
	if other:
		where *= flip
		turn *= Vector3(1, -1, -1)
	if prop:
		prop.position = where
		prop.rotation = turn
	for i in range(1, BACK.size()):
		if t <= BACK[i][0]:
			me.head.rotation.x += lerpf(BACK[i - 1][1], BACK[i][1], smoothstep(BACK[i - 1][0], BACK[i][0], t)) * arena.hud.movement.value
			break
	var left: Node3D = me.grabbing[1 - other]
	left.position = left.position.lerp(where + Vector3(-0.035, -0.01, 0.025) * flip if t < THROWN else (Vector3(-0.3, 0.02, -0.66) if t < THROWN + 0.08 else Vector3(-0.36, -0.8, -0.3)) * flip, 1 - exp(-delta * (34 if t < THROWN else 13)))
	left.rotation = Vector3(0.35, -0.35 * flip.x, -0.5 * flip.x) + Vector3(turn.x * 0.3, 0, 0)
	var right: Node3D = me.grabbing[other] # to the tab, and away with the tab
	right.position = right.position.lerp(Vector3(0.36, -0.8, -0.3) * flip if t < 0.16 or t > 0.62 else where + Vector3(0.045, 0.085, 0.03) * flip if t < OPENS else Vector3(0.16, 0.0, -0.36) * flip, 1 - exp(-delta * (20 if t < 0.62 else 9)))
	right.rotation = Vector3(0.3, 0.5 * flip.x, 0.6 * flip.x)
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
	if kit.once(CRUSHED):
		arena.play("crumple")
		me.neck.speed.x -= 0.4
		me.shake = maxf(me.shake, 0.25)
	if prop and t > CRUSHED:
		var flat := smoothstep(CRUSHED, CRUSHED + 0.05, t)
		prop.scale = Vector3(1 + 0.35 * flat, 1 - 0.5 * flat, 1 + 0.15 * flat)
	if kit.once(THROWN):
		me.neck.speed += Vector3(-0.3, 0.5, 0)
		arena.play("toss_can")
		arena.toss(prop, me.camera.global_basis * (Vector3(-3.5, 2.2, -5) * flip) + me.velocity, "can_drop")
		if arena.coop:
			arena.coop.net.tell("falls", ["can " + id, 0, me.camera.global_basis * (Vector3(-3.5, 2.2, -5) * flip) + me.velocity])
		prop.queue_free()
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
	if kit.soda == "":
		return
	var me: CharacterBody3D = kit.me
	var perk: Dictionary = Perks.ALL[kit.soda]
	me.add_perk(kit.soda)
	kit.soda = ""
	kit.arena.hud.announce(perk.name)
	kit.arena.play("rush_soda")
	me.neck.speed += Vector3(1.0, 0, 0)
	me.shake = maxf(me.shake, 0.4)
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
