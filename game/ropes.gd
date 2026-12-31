extends Node3D
# HANGMAN'S ROPE (`arena.ropes`): every rope there is, the harpoon in the air, what the trigger does while one end is still in the gun, and how the ropes are drawn.
# The first shot sticks one end in whatever the shot hits. With one end stuck a tap shoots the other end, and holding the trigger pulls the enemy to the player.
# What a rope does once both ends are stuck is in rope.gd, a crate on a rope in ballast.gd, and a player who hangs on the rope in lifeline.gd.

const Arena := preload("res://game/arena.gd")
const Rope := preload("res://game/rope.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const Lifeline := preload("res://game/lifeline.gd")
const Ballast := preload("res://game/ballast.gd")
const MOST := 6 # ropes at once. The oldest goes
const TAP := 0.2 # seconds: a shorter press shoots the second end, a longer press pulls
const YANKS := 5.0 # seconds until the gallows wheel turns again
const CATCH := 1.3 # metres: that near a friend who falls gets hold of the rope
const HEMP := [Color("d8b57a"), Color("a27a46")]
const THICK := 0.066
const COPIES := (Rope.POINTS - 1) * (MOST + 3)
const HOOKS := (MOST + 3) * 2

var arena: Node3D
var all: Array[Rope] = []
var held: Rope # the rope that the player's gun holds
var line: Lifeline # the rope that holds the player who fell
var gun := {} # and the gun that holds the rope
var held_down := 0.0 # seconds that the trigger is down
var fresh := false # the trigger is still down from the first shot
var hauled := -9 # the last step in which the player pulled
var friends := 0 # how many friends know the player's ropes
var tells := INF # and seconds until a new friend hears about the ropes
var next_id := 1
var lines := MultiMeshInstance3D.new()
var hooks := MultiMeshInstance3D.new()
var loops := MultiMeshInstance3D.new() # the rope round a neck, a chest or a leg
var turns := {} # enemy: when a rope may do something small to the enemy again
var sinking := {} # enemy: until when the enemy is on the way over the edge
var heaved := {} # enemy: [the edge, which way is out, seconds], while the rope heaves the enemy over
var felled := -9 # the step in which a rope took the last enemy off the enemy's feet
var clock := 0.0
var yanked := 0.0 # seconds until the gallows wheel turns again
var ticks := 0.0
var spun := 0.0 # how far the drum on the gun has turned
var drawn := 0 # how many copies the last picture used
var whose := {} # copies: which piece of which rope each copy was a step ago

func _ready() -> void:
	line = Lifeline.new(arena)
	for one: Array in [[lines, strand(), COPIES], [hooks, harpoon(), HOOKS], [loops, loop(), HOOKS]]:
		one[0].multimesh = copies_of(one[1], one[2], one[0] == lines)
		one[0].multimesh.visible_instance_count = 0
		one[0].custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
		one[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		one[0].hide()
		add_child(one[0])

static func copies_of(mesh: Mesh, many: int, coloured: bool) -> MultiMesh:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = coloured
	copies.mesh = mesh
	copies.instance_count = many
	copies.set_instance_transform(0, Transform3D()) # or the game waits for the graphics chip as soon as the ropes glide (notes/glide.md)
	return copies

# A piece of rope and a harpoon, for the warm-up.
static func sample() -> Node3D:
	var root := Node3D.new()
	for rope: bool in [true, false]:
		var one := MultiMeshInstance3D.new()
		one.multimesh = copies_of(strand() if rope else harpoon(), 1, rope)
		one.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
		if rope:
			one.multimesh.set_instance_color(0, Color.WHITE)
		root.add_child(one)
	return root

# A piece of rope, one metre long: short blocks, each turned a little further, so the strands wind round.
static func strand() -> Mesh:
	var root := Node3D.new()
	for k in 9:
		var one := Arena.mesh_box(Vector3(THICK, THICK * 0.86, 0.125), Arena.matte(HEMP[k % 2]), Vector3(0, 0, (k + 0.5) / 9 - 0.5))
		one.rotation.z = k * 0.42
		root.add_child(one)
	var mesh := Arena.merge(root).mesh
	root.free()
	return mesh

# The harpoon points to -z: a shaft, a tip, two barbs and the knot.
static func harpoon() -> Mesh:
	var root := Node3D.new()
	var brass := Arena.matte(Color("b8892f"))
	var steel := Arena.matte(Color("8d959c"))
	root.add_child(Arena.mesh_box(Vector3(0.026, 0.026, 0.24), steel, Vector3(0, 0, -0.02)))
	root.add_child(Arena.mesh_box(Vector3(0.044, 0.044, 0.06), brass, Vector3(0, 0, 0.06)))
	root.add_child(Arena.mesh_box(Vector3(0.018, 0.05, 0.07), steel, Vector3(0, 0, -0.15)))
	for side: float in [-1.0, 1.0]:
		var barb := Arena.mesh_box(Vector3(0.016, 0.02, 0.1), steel, Vector3(side * 0.034, 0, -0.1))
		barb.rotation.y = side * 0.5
		root.add_child(barb)
	for k in 3:
		var knot := Arena.mesh_box(Vector3(0.085, 0.085, 0.034), Arena.matte(HEMP[k % 2]), Vector3(0, 0, 0.09 + k * 0.032))
		knot.rotation.z = k * 0.6
		root.add_child(knot)
	var mesh := Arena.merge(root).mesh
	root.free()
	return mesh

# The rope twice round something, one metre wide and as thick as rope once `noose` has made the loop as wide as the body part. At z = 0.5 the hangman's knot.
static func loop() -> Mesh:
	var root := Node3D.new()
	for k in 32:
		var side := k % 16 / 4
		var along := (k % 4 + 0.5) / 4 - 0.5
		var one := Arena.mesh_box(Vector3(0.27, 0.05, 0.15), Arena.matte(HEMP[(k + k / 16) % 2]), Basis(Vector3.UP, side * PI / 2) * Vector3(along, 0, 0.5) + Vector3.UP * (k / 16 * 0.056 - 0.028))
		one.rotation.y = side * PI / 2
		root.add_child(one)
	for k in 5:
		var coil := Arena.mesh_box(Vector3(0.3, 0.034, 0.3), Arena.matte(HEMP[k % 2]), Vector3(0, 0.02 + k * 0.036, 0.62))
		coil.rotation.y = k * 0.35
		root.add_child(coil)
	var mesh := Arena.merge(root).mesh
	root.free()
	return mesh

# Where the loop sits: round the neck, or round the chest or a limb, right where the harpoon went in, with the knot on the side that the rope leaves.
func noose(rope: Rope, i: int) -> Transform3D:
	var e: Rope.End = rope.ends[i]
	var piece: Dictionary = e.who.pieces[e.piece]
	var mesh: Node3D = piece.mesh
	var box: AABB = Arena.Gore.bounds(piece)
	var at := box.get_center()
	var wide := Vector2(box.size.x, box.size.z) + Vector2.ONE * 0.05
	if e.piece == 1:
		at.y = box.position.y
		wide *= 0.86
	else:
		at.y = clampf(e.at.y, box.position.y + 0.08, maxf(box.end.y - 0.08, box.position.y + 0.08))
	var to := e.at if e.piece == 1 else mesh.global_basis.inverse() * (rope.at[1] - rope.at[0] if i == 0 else rope.at[-2] - rope.at[-1])
	return mesh.global_transform * Transform3D(Basis.from_scale(Vector3(wide.x, 1, wide.y)) * Basis(Vector3.UP, roundf(atan2(to.x, to.z) / (PI / 2)) * PI / 2), at)

func sound(what: String, at: Variant = null, pitch := 1.0, louder := 0.0) -> void:
	arena.player.smith.sound(what, at, pitch, louder)

func crumbs(at: Vector3, many: int) -> void:
	var dust = arena.burst(at, Color("6a6a62"), many, 0.05)
	dust.fastest = 3
	dust.life = 0.8

# Whether the turn of this enemy has come again, and the next turn is so many seconds later.
func first(who: Node3D, pause: float) -> bool:
	if turns.get(who, 0.0) > clock:
		return false
	turns[who] = clock + pause
	return true

# Eleven body parts turn into bodies when an enemy goes limp, so one enemy in each step.
func may_fell() -> bool:
	if felled == Engine.get_physics_frames():
		return false
	felled = Engine.get_physics_frames()
	return true

# Whether the player still has the very gun in hand that holds the rope.
func in_hand() -> bool:
	var g: Dictionary = arena.player.weapon()
	return is_same(g, gun) and not g.has("away")

# --- The gun ---

# Where the rope comes out of the gun, or out of a friend's gun.
func muzzle(rope: Rope) -> Vector3:
	if rope.from_friend:
		return rope.by.muzzle.global_position if is_instance_valid(rope.by) else rope.at[-1]
	return arena.player.flash_mesh.global_position

# A rope in the head ends in the hangman's knot under one ear, so the rope goes up beside the head, and not through the skull.
func under_the_ear(e: Rope.End) -> void:
	if e.piece == 1:
		var box: AABB = Arena.Gore.bounds(e.who.pieces[1])
		e.at = Vector3(box.size.x * (0.56 if e.at.x > 0 else -0.56), box.position.y + 0.06, 0)

# Not a switch: while the player hangs at the edge or lies on the floor nobody looks at the trigger, and the rope would pull on for good.
func is_hauling() -> bool:
	return Engine.get_physics_frames() - hauled < 2

func hauls(rope: Rope) -> bool:
	return rope == held and is_hauling()

# One pull of the trigger (shots.gd): the first end, or the second.
func shoots(s: Dictionary) -> void:
	var me = arena.player
	var from: Vector3 = me.camera.global_position
	var second := held != null
	var rope: Rope = held
	var i := 0
	if second:
		i = 1
		held = null
		arena.hud.did("roped")
	else:
		gun = me.weapon()
		rope = add(s, gun.level)
		held = rope
		fresh = true
		rope.ends[1].kind = "gun"
	var e: Rope.End = rope.ends[i]
	e.kind = "flies"
	e.spot = from
	e.way = me.aim_way() * Rope.HOOK.fast
	rope.spot(1 - i) # the first step asks how far the harpoon is from there
	if not second:
		rope.lay(from, muzzle(rope))
	rope.long = Rope.HOOK.far
	rope.calm = 0
	sound("line_out", null, 1.0 if not second else 1.15)
	told(rope)

func add(s: Dictionary, level := 0) -> Rope:
	var there := all.filter(func(r: Rope) -> bool: return not r.going and not r.from_friend)
	if there.size() >= MOST:
		there[0].snaps()
	var rope := Rope.new(self, s.merged({flies = Rope.HOOK.fast, bores = 1})) # a harpoon makes an even smaller hole than an arrow, or the harpoon would shoot off the very arm the harpoon sticks in
	rope.id = next_id
	rope.level = level
	next_id += 1
	all.append(rope)
	return rope

func prompt() -> String:
	return "Click: shoot the other end. Hold: pull" if held and not held.going and held.ends[0].kind not in ["flies", "loose"] else ""

# While one end is in the gun (shots.gd). True if a tap shoots the second end now.
func waits(delta: float) -> bool:
	var down := Input.is_action_pressed("shoot")
	var ready: bool = held.ends[0].kind not in ["flies", "loose"] and not held.going
	if down and ready and (fresh or held_down > TAP) and held.ends[0].moves():
		hauled = Engine.get_physics_frames()
		ticks -= delta
		if ticks <= 0:
			ticks = 0.13
			sound("knot_turn", null, randf_range(0.9, 1.05))
			arena.player.wrist.speed += Vector3(randfn(0, 0.4), randfn(0, 0.4), randfn(0, 0.6))
	if Input.is_action_just_pressed("reload"):
		drops()
		return false
	if down:
		held_down += delta
		return ready and not fresh and not held.ends[0].moves() # a wall can't be pulled, so the second end flies at once
	var tapped := held_down > 0 and held_down <= TAP and not fresh and ready
	held_down = 0.0
	fresh = false
	return tapped

# The player lets go of the rope that is still in the gun.
func drops() -> void:
	if held:
		var rope := held
		held = null
		rope.lets_go(1)
		rope.ends_soon(2.5)
		sound("rope_palm", null, 0.7, -4)

# The harpoon is gone from the muzzle while the player has no rope left, or holds one. The drum turns while rope runs out, and the gallows wheel when the wheel pulls.
func moves_gun(model: Node3D, t: float, delta: float) -> void:
	model.get_node("hook").visible = t >= 0 or arena.player.weapon().ammo > 0 and arena.player.recoil[0] < 0.3
	var out: bool = held != null and held.ends[0].kind == "flies" or all.any(func(r: Rope) -> bool: return not r.from_friend and r.ends[1].kind == "flies")
	spun += delta * (-26.0 if out else 9.0 if is_hauling() else 0.0)
	if t < 0:
		model.get_node("mag").rotation.x = spun
		if model.has_node("wheel"):
			model.get_node("wheel").rotation.x = 14 * smoothstep(YANKS - 1.2, YANKS, yanked)

# --- The harpoon in the air ---

func flies(rope: Rope, i: int, delta: float) -> void:
	var e: Rope.End = rope.ends[i]
	e.way += Vector3.DOWN * Rope.HOOK.drops * delta
	var dir := e.way.normalized()
	var step := e.way.length() * delta
	if rope.from_friend:
		e.spot += dir * step
		return
	if arena.coop and saves_friend(rope, i, e.spot, e.spot + dir * step):
		return
	var found: Dictionary = arena.player.shots.trace(dir, 0, e.spot, step)
	var grate: Dictionary = arena.ray(e.spot, e.spot + dir * step, Arena.GRATE | Arena.RAILS) if arena.rig else {} # bullets fly through a walkway, and a harpoon gets caught
	if grate and not found.hits and e.spot.distance_to(grate.position) < e.spot.distance_to(found.end):
		found = {hits = [], dead = [], wall = true, end = grate.position, normal = grate.normal, what = grate.collider}
	var lies := func(hit: Dictionary) -> bool: return found.wall or arena.ray(hit.position, hit.position + dir * 1.2, Arena.SOLID) # a body in the air doesn't stop the harpoon, and a body on the floor does
	for hit: Dictionary in found.hits + found.dead.filter(lies):
		if bites(rope, i, hit, dir):
			return
	if found.wall:
		for who in arena.near(found.end, 2.0, "bodies"): # right beside a body means the body
			for k: int in who.pieces.size():
				if who.pieces[k].has("part") and who.pieces[k].part.position.distance_to(found.end) < 0.45 and bites(rope, i, {collider = who, position = found.end, piece = k}, dir):
					return
		sticks(rope, i, found, dir)
		return
	e.spot += dir * step
	if rope.ends[1 - i].spot.distance_to(e.spot) > Rope.HOOK.far:
		misses(rope)

# The harpoon flies past a friend who hangs outside or falls: the friend takes the rope, and comes up (lifeline.gd on the friend's machine).
func saves_friend(rope: Rope, i: int, from: Vector3, to: Vector3) -> bool:
	for id: int in arena.coop.mates:
		var friend: Node3D = arena.coop.mates[id]
		if not friend.hanging and friend.aloft != 2:
			continue
		var hand: Vector3 = friend.body.arms[1][1].global_position
		if hand.y > Arena.floor_y(rope.floor_no) + 1.8 or Geometry3D.get_closest_point_to_segment(hand, from, to).distance_to(hand) > CATCH:
			continue
		var e: Rope.End = rope.ends[i]
		e.kind = "friend"
		e.who = friend
		rope.ends_later = 3.0
		if rope == held:
			held = null
		arena.coop.net.tell("noose", ["save", [id]])
		sound("hemp_bites", hand, 0.8, 4)
		arena.hud.hit_marker(false)
		told(rope)
		return true
	return false

func misses(rope: Rope) -> void:
	if rope == held:
		held = null
	rope.lets_go(0)
	rope.lets_go(1)
	rope.ends_soon(2.5)

# The harpoon sits in a body part.
func bites(rope: Rope, i: int, hit: Dictionary, dir: Vector3) -> bool:
	var who = hit.collider
	if who is RigidBody3D:
		on_thing(rope, i, who, hit.position, dir)
		return true
	if not who is Arena.Enemy:
		return false
	if who.pieces.size() < 2: # crows and parasites: nothing a rope could hold
		who.hurt(rope.stats.damage)
		return false
	if hit.has("head"): # `trace` says that only about the living, and the dead feel nothing
		arena.player.shots.deal(hit, rope.stats, dir, rope.stats.damage)
	var there: Array = range(who.pieces.size()).filter(func(k: int) -> bool: return not who.pieces[k].has("gone"))
	if not there or who.is_queued_for_deletion():
		return false
	var far := func(k: int) -> float: return who.pieces[k].mesh.global_position.distance_squared_to(hit.position)
	var part: int = hit.piece if hit.has("piece") and hit.piece in there else there.reduce(func(best: int, k: int) -> int: return k if far.call(k) < far.call(best) else best)
	var e: Rope.End = rope.ends[i]
	var mesh: Node3D = who.pieces[part].mesh
	var middle := mesh.global_position
	e.kind = "enemy"
	e.who = who
	e.piece = part
	e.at = mesh.global_transform.affine_inverse() * (middle + (hit.position + dir * 0.12 - middle).limit_length(0.22 * who.size))
	e.way = mesh.global_basis.inverse() * dir
	under_the_ear(e)
	arena.hud.hit_marker(hit.get("head", false))
	arena.play_for_all("pierce", hit.position, 0.8, 2)
	settles(rope)
	return true

# The harpoon sits in a wall, the floor, a post, a crate, or something that moves.
func sticks(rope: Rope, i: int, found: Dictionary, dir: Vector3) -> void:
	var e: Rope.End = rope.ends[i]
	if found.what is RigidBody3D:
		on_thing(rope, i, found.what, found.end, dir)
		return
	e.kind = "fixed"
	e.who = found.what
	e.normal = found.normal
	e.spot = found.end
	e.at = e.who.global_transform.affine_inverse() * found.end
	e.way = dir
	var cell: Vector2i = arena.cell_of(found.end - found.normal * 0.15)
	if arena.map.get(cell) == "c" and found.end.y < Arena.floor_y(arena.wave) + Arena.CRATE_H + 0.3 and found.end.y > Arena.floor_y(arena.wave):
		e.crate = cell
	sound("barb_in", found.end, 0.7, 3)
	crumbs(found.end, 10)
	arena.worm.shot(found.what, found.end, rope.stats.damage, dir)
	arena.wears_down(found.what, found.end, rope.stats.damage)
	settles(rope)

func on_thing(rope: Rope, i: int, what: RigidBody3D, where: Vector3, dir: Vector3) -> void:
	var e: Rope.End = rope.ends[i]
	e.kind = "thing"
	e.who = what
	e.at = what.global_transform.affine_inverse() * where
	e.way = what.global_basis.inverse() * dir
	if what.has_meta("warhead"):
		what.set_meta("weighs", Rope.HEAVY.warhead)
	elif not what.has_meta("weighs"):
		what.set_meta("weighs", clampf(what.mass / 60, 0.1, 2.5))
	sound("barb_in", where, 0.9, 1)
	settles(rope)

# One more end is stuck. With both stuck the knot begins to wind.
func settles(rope: Rope) -> void:
	var a := rope.spot(0)
	var b := rope.spot(1)
	rope.calm = 0
	rope.long = a.distance_to(b) * 1.05 + 0.2
	if rope.ends[1].kind not in ["gun", "flies"]:
		ties(rope)
	told(rope)

func ties(rope: Rope) -> void:
	rope.tied = 0.0
	var one: Rope.End = rope.ends[0]
	var two: Rope.End = rope.ends[1]
	if one.who != null and is_same(one.who, two.who) and one.kind != "fixed": # both ends in the same body
		rope.long = 0.6
		return
	var any := one.moves() or two.moves()
	rope.least = Rope.NEAR.body
	for e: Rope.End in rope.ends:
		if not e.moves():
			rope.least = Rope.NEAR.high if rope.is_high() else Rope.NEAR.wall
			if one.crate.x >= 0 or two.crate.x >= 0 or one.kind == "thing" or two.kind == "thing": # something that hangs from high up hangs where the thing meets heads
				rope.least = maxf(rope.least, e.spot.y - Arena.floor_y(rope.floor_no) - 1.5)
	if not any: # a tripwire
		rope.long = rope.measure(rope.spot(0), rope.spot(1)) * 0.995
		sound("hemp_bites", rope.along(0.5), 1.2)
		return
	for i in 2: # whatever the rope pulls belongs to this machine
		var who: Variant = rope.enemy(i)
		if arena.coop and who != null and who.health > 0 and not arena.coop.mine(who):
			arena.coop.take(who)
	rope.winds = true
	rope.wound = 0.0
	rope.reel = 5.0
	sound("hemp_bites", rope.along(0.5), 1.05)
	arena.player.arms.speed += Vector3(0, -0.4, 1.0)

# --- Every step ---

func _physics_process(delta: float) -> void:
	clock += delta
	yanked -= delta
	if turns.size() > 60:
		turns.clear()
		sinking.clear()
	if heaved:
		heave_on(delta)
	if arena.coop:
		meets_friends(delta)
	if all.is_empty():
		return
	if held and held.going: # the first end has come loose
		held = null
	elif held and (not in_hand() or arena.player.down or arena.player.suit or arena.over):
		drops()
	var seen := false
	for rope: Rope in all.duplicate():
		if rope.floor_no != maxi(arena.wave, 1) or rope.gone_at < rope.age or arena.over:
			if rope == held:
				held = null
			all.erase(rope)
			seen = true
			continue
		if (arena.freefall.how == "falls" or arena.collapse) and not rope.from_friend: # nothing holds a rope in the air (freefall.gd), or while the tower comes down
			rope.snaps()
		for i in 2:
			if rope.ends[i].kind == "flies":
				flies(rope, i, delta)
		rope.step(delta)
		seen = rope.seen or seen
		if rope.from_friend or rope.going:
			continue
		if (Engine.get_physics_frames() + rope.id) % 2 == 0:
			rope.trips()
		if (Engine.get_physics_frames() + rope.id) % 12 == 0:
			looks_after(rope)
	if seen:
		draws()

func _process(_delta: float) -> void:
	if held and drawn: # the gun moves in every frame, and an enemy in every step
		var from := muzzle(held)
		held.at[-1] = from
		draws()

# An enemy at the edge, with the rope pulling, goes up the parapet and over, and nothing solid is in the way meanwhile.
func heaves(who: Node3D, edge: Vector3, out: Vector3) -> void:
	heaved[who] = [edge, out, 0.0]
	sound("hemp_holds", edge, 0.9, 2)
	crumbs(edge, 18)

func heave_on(delta: float) -> void:
	for who: Variant in heaved.keys():
		var h: Array = heaved.get(who, [])
		if not is_instance_valid(who) or who.is_queued_for_deletion() or not who.parts or h[2] > 1.1:
			heaved.erase(who)
			continue
		h[2] += delta
		var torso: RigidBody3D = who.parts[0]
		var past: float = (torso.position - h[0]).dot(h[1])
		var to: Vector3 = h[0] + Vector3.UP * 0.55 - h[1] * 0.35 if past < -0.4 else h[0] + h[1] * 1.6 + Vector3.UP * 0.1
		Ragdoll.slips_through(who, 0.05)
		sinking[who] = clock + 0.5
		who.resting = 0
		for b: RigidBody3D in who.parts:
			b.sleeping = false
			b.linear_velocity = b.linear_velocity.lerp(torso.position.direction_to(to) * 6.5, 0.5)
		who.speed_before = torso.linear_velocity
		if past > 0.7:
			heaved.erase(who)

# Five times a second: whether the wall is still there, whether a fire is on the rope, and whether a blade is.
func looks_after(rope: Rope) -> void:
	for e: Rope.End in rope.ends:
		if e.kind == "fixed" and not arena.ray(e.spot + e.normal * 0.3, e.spot - e.normal * 0.35, Arena.AIR | Arena.ROOF):
			rope.lets_go(rope.ends.find(e))
			return
	for k: int in [2, Rope.POINTS / 2, Rope.POINTS - 3]:
		var cell: Vector2i = arena.cell_of(rope.at[k])
		if cell in arena.blaze.cells and arena.blaze.is_low(cell) and rope.at[k].y < Arena.floor_y(arena.wave) + 1.6:
			rope.scorched += 0.2
			arena.city.kaboom.flame(rope.at[k], 0.1, 2)
	for i in 2:
		var who: Variant = rope.enemy(i)
		if who != null and who.torch:
			rope.scorched += 0.1
	if rope.scorched > 0.9 and rope.burns < 0:
		if rope.stats.has("fuse"):
			rope.burns = 0.0
		else:
			rope.snaps("burnt")
	elif arena.city.kaboom.since < Arena.City.Kaboom.ARRIVES + 1.5 and arena.city.kaboom.since > Arena.City.Kaboom.ARRIVES:
		rope.snaps("burnt")

# A blade went through here, right before the player.
func slashed(from: Vector3, way: Vector3, reach: float) -> void:
	for rope: Rope in all:
		if rope.going or rope == held:
			continue
		for k in range(0, Rope.POINTS - 1, 2):
			var off := Geometry3D.get_closest_point_to_segment(from, rope.at[k], rope.at[k + 1]) - from
			if off.length() < reach and off.normalized().dot(way) > 0.6:
				rope.snaps("cut")
				rope.cut_at = k
				break

# The rope pulls a crate out of the crate's place.
func tears_loose(rope: Rope, i: int, dir: Vector3) -> void:
	var e: Rope.End = rope.ends[i]
	var cell := e.crate
	e.crate = Vector2i(-1, -1)
	if arena.map.get(cell) != "c":
		rope.lets_go(i)
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("noose", ["crate", [arena.wave, cell]])
	on_ballast(rope, i, Ballast.take(arena, cell), dir)
	told(rope)

func on_ballast(rope: Rope, i: int, box: RigidBody3D, dir: Vector3) -> void:
	var e: Rope.End = rope.ends[i]
	e.kind = "thing"
	e.who = box
	e.at = box.global_transform.affine_inverse() * e.spot
	e.way = box.global_basis.inverse() * e.way
	box.linear_velocity = dir * 4 + Vector3.UP * 2
	sound("splinter", e.spot, 0.8)
	crumbs(e.spot, 24)

# Something heavy that swings on a rope knocks over the enemies in the way (ballast.gd).
func swings(what: RigidBody3D) -> void:
	var speed := what.linear_velocity
	if speed.length() < 4:
		return
	for who in arena.near(what.global_position + Vector3.DOWN * 0.9, 1.7):
		if who.rising > 0 or who.parts or not first(who, 0.8):
			continue
		sound("body_wall", who.position + Vector3.UP, 0.9, 1)
		arena.spray(who.middle(), (speed.normalized() + Vector3.UP * 0.4).normalized(), 2.2)
		who.hurt(int(speed.length() * 14 * sqrt(who.toughness(arena.wave))))
		if who.boss or who.kind == "brute":
			who.stagger(speed, 14)
		else:
			arena.later.append([who.get_instance_id(), "launch", [speed, clampf(speed.length(), 6, 13)]])

# The gallows wheel (fits.gd): all ropes pull once more, with all the wheel's strength.
func yanks() -> bool:
	var any := false
	for rope: Rope in all:
		if rope.going or rope.from_friend or rope.tied < 0:
			continue
		any = true
		rope.calm = 0
		var ball: Rope.End = rope.ends[0] if rope.ends[0].kind == "thing" else rope.ends[1]
		if ball.kind == "thing" and rope.hung and rope.is_there(ball): # a wrecking ball
			ball.who.sleeping = false
			ball.who.linear_velocity = arena.player.aim_way() * Vector3(13, 0, 13) + Vector3.UP * 2
			continue
		if rope.weight(0) == INF and rope.weight(1) == INF: # a tripwire whips
			for i in range(1, Rope.POINTS - 1):
				rope.was[i] = rope.at[i] - Vector3(randfn(0, 0.08), 0.1, randfn(0, 0.08))
			for who in arena.near(rope.along(0.5), rope.at[0].distance_to(rope.at[-1]) / 2):
				var by := Geometry3D.get_closest_point_to_segment(who.middle(), rope.at[0], rope.at[-1])
				if by.distance_to(who.middle()) < 1.6:
					arena.later.append([who.get_instance_id(), "launch", [who.middle() - by, 9]])
			continue
		rope.winds = true
		rope.wound = 0.13 # with the blow of a knot that has been winding for a while
		rope.fast = 14.0
		rope.reel = 14.0
	if any:
		yanked = YANKS
		sound("rope_palm", null, 0.7, 4)
		sound("hemp_holds", null, 0.7)
	return any

# --- Drawing ---

func draws() -> void:
	var n := 0
	var h := 0
	var l := 0
	var copies := lines.multimesh
	for one: MultiMeshInstance3D in [lines, hooks, loops]:
		one.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF if held else Arena.GLIDES # a rope in the gun moves in every frame, like the gun
	for rope: Rope in all:
		var colour := Color.WHITE
		if rope.stats.has("dyed"):
			colour = rope.stats.dyed
		for k in Rope.POINTS - 1:
			if n >= COPIES:
				break
			var a := rope.at[k]
			var off := rope.at[k + 1] - a
			var far := off.length()
			if k == rope.cut_at or far < 0.004:
				continue
			var z := off / -far
			var x := (Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).cross(z).normalized()
			put(copies, n, rope, k, Transform3D(x, z.cross(x), z * far * 1.02, a + off / 2))
			copies.set_instance_color(n, colour)
			n += 1
		for i in 2:
			var e: Rope.End = rope.ends[i]
			if e.kind == "gun" or h >= HOOKS or rope.going and e.kind == "loose" and rope.calm > 30:
				continue
			var way := e.way
			if e.kind == "enemy" and rope.is_there(e):
				put(loops.multimesh, l, rope, i, noose(rope, i))
				l += 1
			if e.kind in ["enemy", "thing"] and rope.is_there(e):
				way = (e.who if e.kind == "thing" else rope.mesh_of(e)).global_basis * e.way
			if way.length_squared() < 1e-6:
				way = Vector3.DOWN
			way = way.normalized()
			put(hooks.multimesh, h, rope, i, Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT), e.spot - way * 0.06))
			h += 1
	copies.visible_instance_count = n
	hooks.multimesh.visible_instance_count = h
	loops.multimesh.visible_instance_count = l
	lines.visible = n > 0
	hooks.visible = h > 0
	loops.visible = l > 0
	drawn = n
	for one: Array in [[copies, n], [hooks.multimesh, h], [loops.multimesh, l]]:
		if whose.has(one[0]):
			whose[one[0]].resize(one[1])

# A copy that was a piece of another rope a step ago doesn't glide over there (notes/glide.md).
func put(copies: MultiMesh, n: int, rope: Rope, k: int, to: Transform3D) -> void:
	copies.set_instance_transform(n, to)
	var were: Array = whose.get_or_add(copies, [])
	if n >= were.size():
		were.resize(n + 1)
	if were[n] is not Array or were[n][0] != rope or were[n][1] != k:
		were[n] = [rope, k]
		copies.reset_instance_physics_interpolation(n)

# --- With friends ---

# Friends hear about a rope whenever an end gets hold of something or comes loose, and work out the rest alone: [floor, which rope, level, length, whether the knot winds, both ends].
func told(rope: Rope) -> void:
	if arena.coop and not arena.quiet and not rope.from_friend:
		arena.coop.net.tell("noose", ["rope", about(rope)])

func about(rope: Rope) -> Array:
	return [rope.floor_no, rope.id, rope.level, rope.stats.has("fuse"), rope.long, rope.winds, rope.going, rope.ends.map(func(e: Rope.End) -> Array:
		if e.kind in ["enemy", "thing", "friend"] and not (is_instance_valid(e.who) and (e.kind == "friend" or rope.is_there(e))): # both enemies are gone in the same step, and the rope has only looked at one end yet
			return ["loose", e.spot]
		match e.kind:
			"enemy": return ["enemy", e.who.tag, e.piece, e.at, e.way]
			"thing": return ["thing", e.who.get_meta("place", Vector2i(-1, -1)), e.who.id if e.who.has_meta("warhead") else -1, e.at, e.way]
			"flies": return ["flies", e.spot, e.way]
			"gun": return ["gun"]
			"loose": return ["loose", e.spot]
			"friend": return ["friend", arena.coop.mates.find_key(e.who)]
		return ["fixed", e.spot, e.way])]

# A new friend came in, and hears about this player's ropes too, once the floor stands there for the friend.
func meets_friends(delta: float) -> void:
	if arena.coop.mates.size() > friends:
		tells = 3.0
	friends = arena.coop.mates.size()
	tells -= delta
	if tells <= 0:
		tells = INF
		for rope: Rope in all:
			if not rope.going:
				told(rope)

func state() -> Array:
	return all.filter(func(r: Rope) -> bool: return not r.from_friend and not r.going).map(about)

func hear(from: int, v: Array) -> void:
	if v.size() != 2 or not v[1] is Array:
		return
	match v[0]:
		"rope": hear_rope(from, v[1])
		"save":
			if arena.Coop.fits(v[1], [TYPE_INT]) and v[1][0] == arena.coop.net.me:
				line.saved()
		"crate":
			if arena.Coop.fits(v[1], [TYPE_INT, TYPE_VECTOR2I]) and v[1][0] == arena.wave and arena.map.get(v[1][1]) == "c":
				Ballast.take(arena, v[1][1]).follows = true
		"box":
			if arena.Coop.fits(v[1], [TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_QUATERNION, TYPE_VECTOR3]) and v[1][2].is_finite():
				for box in get_tree().get_nodes_in_group("ballast"):
					if box.get_meta("place") == v[1][0] and box.follows:
						box.goes = [v[1][1], v[1][2].normalized(), v[1][3].limit_length(40)]
						box.unheard = 0.0
		"gone":
			if arena.Coop.fits(v[1], [TYPE_VECTOR2I]):
				for box in get_tree().get_nodes_in_group("ballast"):
					if box.get_meta("place") == v[1][0] and box.follows:
						box.breaks()

func hear_rope(from: int, v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_FLOAT, TYPE_BOOL, TYPE_BOOL, TYPE_ARRAY]) or v[0] != maxi(arena.wave, 1) or v[7].size() != 2 or from not in arena.coop.mates:
		return
	var rope: Rope = null
	for one: Rope in all:
		if one.from_friend and one.id == v[1] and one.by == arena.coop.mates[from]:
			rope = one
	var fresh_one := rope == null
	if fresh_one:
		if v[6] or all.size() >= MOST + 2:
			return
		rope = Rope.new(self, arena.Guns.make("hangman", clampi(v[2], 0, 2), "fuse" if v[3] else "").stats)
		rope.from_friend = true
		rope.by = arena.coop.mates[from]
		rope.id = v[1]
		rope.level = clampi(v[2], 0, 2)
	for i in 2:
		if not v[7][i] is Array or not is_end(rope.ends[i], v[7][i]):
			return
	rope.long = clampf(v[4], 0.3, 60)
	rope.winds = v[5]
	rope.calm = 0
	if fresh_one:
		all.append(rope)
		rope.lay(rope.spot(0), rope.spot(1))
	if v[6]:
		rope.cut_at = Rope.POINTS / 2 if rope.ends.all(func(e: Rope.End) -> bool: return e.kind != "loose") else -1
		rope.ends_soon(2.5)

# Sets one end the way a friend says. False if the values are nonsense, or the enemy isn't here.
func is_end(e: Rope.End, v: Array) -> bool:
	var kinds: Array = {enemy = [TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3], thing = [TYPE_STRING, TYPE_VECTOR2I, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3], flies = [TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3], gun = [TYPE_STRING], friend = [TYPE_STRING, TYPE_INT], loose = [TYPE_STRING, TYPE_VECTOR3], fixed = [TYPE_STRING, TYPE_VECTOR3, TYPE_VECTOR3]}.get(v[0] if v and v[0] is String else "", [])
	if not kinds or not arena.Coop.fits(v, kinds):
		return false
	e.kind = v[0]
	e.who = null
	match e.kind:
		"enemy":
			e.who = arena.coop.anyone(v[1])
			e.piece = v[2]
			e.at = v[3].limit_length(1)
			e.way = v[4]
			if e.who == null or v[2] < 0 or v[2] >= e.who.pieces.size():
				e.kind = "loose"
		"thing":
			for what in get_tree().get_nodes_in_group("ballast") + get_tree().get_nodes_in_group("warheads"):
				if what.get_meta("place", Vector2i(-2, -2)) == v[1] or what.has_meta("warhead") and what.id == v[2]:
					e.who = what
			e.at = v[3].limit_length(3)
			e.way = v[4]
			if e.who == null:
				e.kind = "loose"
		"flies":
			e.spot = v[1]
			e.way = v[2].limit_length(120)
		"loose": e.spot = v[1]
		"friend": # the friend may be the player at this machine
			e.kind = "loose" if v[1] not in arena.coop.mates and v[1] != arena.coop.net.me else "friend"
			e.who = arena.coop.mates.get(v[1], arena.player)
		"fixed":
			e.spot = v[1]
			e.way = v[2]
	return true

# Whether a rope has hold of this enemy, so no other machine takes the enemy over (enemy.gd).
func has_hold(who: Node3D) -> bool:
	return all.any(func(r: Rope) -> bool: return not r.from_friend and not r.going and r.holds(who))

# --- The console ---

# HANGMAN'S ROPE, already tied, before the player (console.gd).
func shows(what: String) -> String:
	var me = arena.player
	var ground := Vector3.UP * Arena.floor_y(maxi(arena.wave, 1))
	var ahead: Vector3 = -me.basis.z
	match what:
		"edge":
			var place := free_edge()
			if not place:
				return "There is no edge with room on this floor"
			var out: Vector3 = place[1]
			var side := out.cross(Vector3.UP)
			var row := []
			for k in 4:
				row.append(walker(place[0] + out * 0.8 - out * k * 1.9))
				row[k].speed = 0.0
				row[k].max_health *= 5 # one blow with V hits two of the row, and dead at the rim nobody goes over
				row[k].health = row[k].max_health
			for k in 3:
				strings([row[k], 0], [row[k + 1], 0], 2.4)
			me.position = place[0] - out * 2.2 + side * 3.4
			me.rotation.y = atan2(-(out * 2 - side * 3).x, -(out * 2 - side * 3).z)
			me.velocity = Vector3.ZERO
			return "Kick the first one over"
		"crowd":
			var side := ahead.cross(Vector3.UP)
			var ends := [side, -side].map(func(way: Vector3) -> Dictionary: return arena.ray(me.position + ahead * 5 + Vector3.UP * 0.5, me.position + ahead * 5 + Vector3.UP * 0.5 + way * 14, Arena.WORLD))
			if not ends[0] or not ends[1]:
				return "There is no room for a tripwire here"
			strings(ends[0], ends[1], -1.0)
			for k in 7:
				walker(me.position + ahead * (9 + k % 3) + side * (k - 3) * 0.9).speed = 3.0
			return "A crowd comes"
		"hang", "wall", "":
			var from: Vector3 = me.position + Vector3.UP * 1.6
			var best := {}
			for k in 24:
				var way := ahead.rotated(Vector3.UP, (k + 1) / 2 * 0.2 * (1 if k % 2 else -1)) + Vector3.UP * (0.02 if what != "hang" else 0.24)
				var hit: Dictionary = arena.ray(from + way * 2, from + way * 16, Arena.AIR | Arena.ROOF)
				if hit and (what != "hang" or hit.position.y > ground.y + 3.0):
					best = hit
					break
			if not best:
				return "There is nothing here to tie a rope to"
			var stands: Vector3 = best.position + (from - best.position).normalized() * 2.5
			stands.y = me.position.y
			strings([walker(stands), 1 if what == "hang" else 0], best, 0.0)
			var back: Vector3 = ((from - best.position) * Vector3(1, 0, 1)).normalized()
			me.rotation.y = atan2(back.x, back.z) # or the enemy hangs behind the player's back, or far off in the dark
			if me.position.distance_to(stands) > 4.5:
				me.position = stands + back * 4.5
			return "Tied"
	return "Which one? edge, wall, crowd or hang"

func walker(at: Vector3) -> Node3D:
	var e: Node3D = arena.make_enemy("walker")
	e.position = at
	arena.game.add_child(e)
	e.position = at
	e.ground = at.y
	e.rising = 0.0
	arena.alive += 1
	return e

# A place at the edge with room for a row of enemies and for the player beside the row: [where, which way is out]. The nearest one.
func free_edge() -> Array:
	var best := []
	var ground := Vector3.UP * Arena.floor_y(maxi(arena.wave, 1))
	for at: Vector2i in arena.map:
		for way: Vector2i in Arena.Floors.WAYS:
			var side := Vector2i(way.y, way.x)
			if arena.map.get(at + way, " ") != " " or not range(5).all(func(k: int) -> bool: return range(-2, 3).all(func(s: int) -> bool: return arena.map.get(at - way * k + side * s, " ") == ".")):
				continue
			var here: Vector3 = arena.cell_center(at.x, at.y) + ground
			var out := Vector3(way.x, 0, way.y)
			if arena.player.edge.find(here + out * 0.6, out) and Arena.Enemy.Brink.look_at_edge(arena, here + out * Arena.CELL / 2, out, 0) and (not best or here.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
				best = [here, out]
	return best

# A rope without a shot. Each end is [enemy, body part] or what a ray has hit. long: how long, or 0 for a knot that winds.
func strings(one: Variant, two: Variant, long: float) -> Rope:
	var rope := add(arena.Guns.make("hangman").stats)
	for i in 2:
		var to: Variant = [one, two][i]
		var e: Rope.End = rope.ends[i]
		if to is Array:
			e.kind = "enemy"
			e.who = to[0]
			e.piece = to[1]
			under_the_ear(e)
		else:
			e.kind = "fixed"
			e.who = to.collider
			e.normal = to.normal
			e.at = e.who.global_transform.affine_inverse() * to.position
			e.way = -to.normal
	rope.lay(rope.spot(0), rope.spot(1))
	ties(rope)
	if long > 0:
		rope.winds = false
		rope.long = long
	told(rope)
	return rope
