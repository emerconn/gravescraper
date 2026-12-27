extends "res://game/enemy.gd"
# The parasite that bursts out of a dead host. It scuttles at you, rears up, leaps for your face and sucks you dry until
# you rip it off (player.gd, struggle) and finish it with a knife (stab.gd). Step aside or dodge and the leap misses.
# If you hold somebody by the throat and it comes from ahead, it lands on their back, and climbs over their head to yours (ride).
# It counts as a zombie, so everything that hurts those hurts this. It has no body parts though, so anything about those does nothing.
# Blades and the bow's chain cut it in two, whatever its health is (halve).

const Maw := preload("res://game/maw.gd")
const Tint := preload("res://game/tint.gd")
const Stab := preload("res://game/stab.gd")
const HEALTH := 34
const HATCH := 0.6 # seconds it squirms inside the body first
const LEAP := {near = 3.4, wind_up = 0.4, reach = 0.8} # reach: from its middle to your eyes
const SUCK := {damage = 5, every = 0.7}
const REST := 7.0 # seconds your face is left alone after one came off it, so a nest of them can be fought off
const RIDE := {takes = 1.5, reach = 0.75} # seconds from the back of somebody you're holding to your face
const OVER := [Vector3(-0.1, -0.62, 0.34), Vector3(-0.3, -0.12, 0.3), Vector3(-0.35, 0.16, 0.1), Vector3(-0.2, 0.5, 0.0), Vector3(0, 0.52, -0.16), Vector3(0, 0.42, -0.4)] # the way it goes, as their head sees it: up their back, past their ear, where it looks at you, and over the top
const EATS := {most = 3.2, every = 0.42} # seconds on somebody else's face, and from one bite to the next
const DAZED := {born = 0.35, missed = 0.7, thrown = 2.2} # seconds on its back
const LINKS := [0.25, 0.29, 0.31, 0.27, 0.2, 0.12] # how wide each piece of it is, head first
const LINK := 0.13 # and how long
const SMALL := 0.8 # at arm's length it isn't as big as it felt

static var meshes := {} # built once

var host: Node3D # what it's still inside of
var on := false # your face
var flying := false
var leaping := false
var winding := 0.0 # seconds left before it leaps
var dazed := 0.0
var born := false # has landed once
var bite := 0.0
var maw: Maw # its mouth up close, from the leap until it's thrown away
var bloom := 0.0 # how far its head has folded open into that, 0-1
var stains: Node3D # what sticks to your eyes
var links: Array[Node3D] = []
var legs: Array[Node3D] = []
var lunge := 0.0 # how far along its ripple is
var rides: RefCounted # throat.gd, while it's on the back of whoever you're holding
var rode := 0.0 # for how long
var got_on := 0.6 # and how far up: it leaps at their back, or runs up their legs
var at_you := false # it comes out of its host right in front of your face, and doesn't land first
var in_hand := false # you hold it by the neck, alive or dead
var cord: Array[Vector3] = [] # where its links are then, and were a step ago
var cord_was: Array[Vector3] = []
var holes: Array[Node] = [] # that a knife made
var missed := false # you slipped past it in the air (sidestep.gd)
var prey: CharacterBody3D # whose face it gets instead
var eats := 0.0 # seconds on it
var shown := -1 # what it does, when somebody else moves it: one of these
enum {INSIDE, RUNS, LEAPS, WORN, HELD}

func _ready() -> void:
	add_to_group("enemies")
	kind = "leech"
	points = 60
	crawling = true # it's as low as they are, so blows stamp on it
	max_health = int(HEALTH * minf(toughness(arena.wave), 2.4 + arena.wave * 0.02)) # zombies die of what they lose, long before their health is gone. This has nothing to lose
	health = max_health
	speed = 4.6 + minf(arena.wave * 0.05, 0.8)
	ground = position.y
	orbit_speed = randf_range(0.6, 3) * [-1, 1].pick_random()
	rising = HATCH
	collision_layer = 0
	collision_mask = Arena.SOLID | Arena.FENCE
	hull.shape = SphereShape3D.new()
	hull.shape.radius = 0.32 # easier to hit than it looks
	hull.position.y = 0.32
	add_child(hull)
	add_child(body)
	build()
	pieces = [{mesh = links[1]}] # where a blade meets it

func build() -> void:
	if meshes.is_empty():
		make_meshes()
	for k in LINKS.size():
		var link := Node3D.new()
		link.position = Vector3(0, 0.15, (k - 1.5) * LINK)
		body.add_child(link)
		links.append(link)
		show_mesh(link, "link%d" % k)
		if k > 0 and k < 5:
			for side: float in [-1, 1]:
				var leg := Node3D.new()
				leg.position = Vector3(side * LINKS[k] * 0.42, 0, 0)
				leg.rotation.y = PI if side < 0 else 0.0
				link.add_child(leg)
				legs.append(leg)
				show_mesh(leg, "leg")

func show_mesh(at: Node3D, name: String) -> void:
	var m := MeshInstance3D.new()
	m.mesh = meshes[name]
	at.add_child(m)

static func make_meshes() -> void:
	var flesh := Arena.made_of(Tint.wet("64202c"))
	var plate := Arena.made_of(Tint.wet("260b14"))
	var pale := Arena.made_of(Color(Color("a07464"), Tint.SKIN))
	var gum := Arena.made_of(Tint.wet("7e2230"))
	var tooth := Arena.made_of(Tint.bone("ab9a6c"))
	var old := Arena.made_of(Tint.bone("7d6a40"))
	var pit := Arena.matte(Color("120204"))
	var gullet := Arena.glow(Color("5a0410"), 0.6)
	var eye := Arena.glow(Color("ffd23a"), 3)
	for k in LINKS.size():
		var w: float = LINKS[k]
		var root := Node3D.new()
		root.add_child(Arena.mesh_box(Vector3(w, w * 0.62, LINK * 1.15), flesh))
		root.add_child(Arena.mesh_box(Vector3(w * 0.8, w * 0.2, LINK * 0.95), pale, Vector3(0, -w * 0.3, 0)))
		root.add_child(Arena.mesh_box(Vector3(w * 0.74, w * 0.24, LINK * 0.8), plate, Vector3(0, w * 0.32, 0.01)))
		root.add_child(Arena.mesh_box(Vector3(w * 0.16, w * 0.3, LINK * 0.4), tooth, Vector3(0, w * 0.5, 0.02))) # spines
		if k == 0: # without a mouth, for behind the one in maw.gd
			var bare := root.duplicate()
			keep("blind", root.duplicate())
			for side: float in [-1, 1]:
				for i in 3:
					bare.add_child(Arena.mesh_box(Vector3.ONE * (0.036 - i * 0.008), eye, Vector3(side * (0.06 + i * 0.05), 0.12 - i * 0.02, -0.07 + i * 0.03)))
			keep("bare", bare)
		if k == 0: # a round mouth: a ragged lip, a pit, and rings of crooked teeth going down it
			var front := -LINK * 0.575
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for i in 14:
				var a := i * TAU / 14
				var out := Vector3(cos(a) * 0.118, sin(a) * 0.09, 0)
				var lip := Arena.mesh_box(Vector3(0.034, 0.05, 0.05) * rng.randf_range(0.85, 1.25), [gum, plate, flesh][i % 3], out + Vector3(0, 0, front - 0.014 - rng.randf() * 0.012))
				lip.rotation = Vector3(rng.randf_range(-0.3, 0.3), 0, a)
				root.add_child(lip)
			for ring in 3:
				var many: int = [11, 8, 6][ring]
				for i in many:
					var a := (i + rng.randf_range(-0.2, 0.2) + ring * 0.5) * TAU / many
					var long: float = [0.052, 0.038, 0.026][ring] * rng.randf_range(0.7, 1.25)
					var out: Vector3 = Vector3(cos(a) * 0.1, sin(a) * 0.075, 0) * [0.84, 0.56, 0.3][ring]
					var fang := Arena.mesh_box(Vector3(long, 0.013, 0.013), [tooth, old][rng.randi() % 2], out + Vector3(0, 0, front - 0.034 + ring * 0.011))
					fang.rotation = Vector3(0, 0.45, a + rng.randf_range(-0.25, 0.25))
					root.add_child(fang)
			root.add_child(Arena.mesh_box(Vector3(0.2, 0.15, 0.02), pit, Vector3(0, 0, front - 0.004)))
			root.add_child(Arena.mesh_box(Vector3(0.05, 0.04, 0.02), gullet, Vector3(0, 0, front - 0.007)))
			keep("dead", root.duplicate())
			for side: float in [-1, 1]:
				for i in 2:
					root.add_child(Arena.mesh_box(Vector3.ONE * (0.034 - i * 0.01), eye, Vector3(side * (0.07 + i * 0.045), 0.088 - i * 0.02, front + 0.03 + i * 0.03)))
		for side: float in [-1, 1]:
			keep("half%d%d" % [k, side], half(root, side, k))
		keep("link%d" % k, root)
	keep("cap", raw(Vector2(0.24, 0.15), true))
	var leg := Node3D.new() # pointing to +x
	var up := Arena.mesh_box(Vector3(0.17, 0.036, 0.04), plate, Vector3(0.075, 0.045, 0))
	up.rotation.z = 0.55
	var down := Arena.mesh_box(Vector3(0.24, 0.026, 0.028), flesh, Vector3(0.2, -0.02, 0))
	down.rotation.z = -1.05
	var claw := Arena.mesh_box(Vector3(0.07, 0.016, 0.018), tooth, Vector3(0.268, -0.132, 0))
	claw.rotation.z = -1.3
	for part: Node3D in [up, down, claw]:
		leg.add_child(part)
	keep("leg", leg)

# What it's like inside: wet red blocks, uneven, with a gullet down the middle if you look into it from the front. Flat, facing z.
static func raw(size: Vector2, gullet: bool) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	const B := 0.026
	for x in roundi(size.x / B):
		for y in roundi(size.y / B):
			var at := Vector2(x + 0.5, y + 0.5) * B - size / 2
			var far := (at / size * 2).length()
			if far > 1.25:
				continue
			var color: String = "120204" if gullet and far < 0.3 else "a8c040" if rng.randf() < 0.1 else "c08878" if far > 0.95 else ["9c1420", "6e0a14", "b8323c"][rng.randi() % 3]
			var deep := 0.012 + rng.randf() * 0.02 * float(color != "120204")
			root.add_child(Arena.mesh_box(Vector3(B, B, deep), Arena.made_of(Tint.wet(color)), Vector3(at.x, at.y, deep / 2)))
	return root

# The left (-1) or right half of a link, cut open lengthwise.
static func half(root: Node3D, side: float, k: int) -> Node3D:
	var out := Node3D.new()
	for m: MeshInstance3D in root.get_children():
		var size: Vector3 = m.get_aabb().size
		var x := m.position.x * side
		if absf(x) >= size.x / 2 - 0.002 or m.rotation:
			if x > 0:
				out.add_child(m.duplicate())
			continue
		var wide := x + size.x / 2
		if wide > 0.004: # it goes across the cut
			out.add_child(Arena.mesh_box(Vector3(wide, size.y, size.z), m.material_override, Vector3(side * wide / 2, m.position.y, m.position.z)))
	var inside := raw(Vector2(LINK * 1.1, LINKS[k] * 0.6), false)
	inside.rotation.y = -PI / 2 * side
	out.add_child(inside)
	return out

static func keep(name: String, root: Node3D) -> void:
	meshes[name] = Arena.merge(root).mesh
	root.free()

# --- When several play (coop.gd) ---

func shows() -> Array:
	var now := INSIDE if rising > 0 else WORN if on else HELD if in_hand else LEAPS if leaping and flying or eats > 0 else RUNS
	return [now, roundi(clampf(bite / SUCK.every, 0, 1) * 255) if on else 100]

# Where each link is, seen from its position. So it shows wherever it hangs: on a face, in a hand, on the floor.
func pack_links(out: PackedByteArray, at: int) -> void:
	for link in links:
		arena.Coop.Mate.put_small(out, at, link.global_position - position)
		arena.Coop.Mate.put_turn(out, at + 6, link.global_basis.get_rotation_quaternion())
		at += 12

func links_of(from: PackedByteArray, at: int) -> Array:
	return range(links.size()).map(func(k: int) -> Transform3D: return Transform3D(Basis(arena.Coop.Mate.turn_of(from, at + k * 12 + 6)), arena.Coop.Mate.small(from, at + k * 12)))

func show_links(a: Array, b: Array, t: float) -> void:
	for k in links.size():
		links[k].global_transform = a[k].interpolate_with(b[k], t).translated(position)
		if shown == HELD:
			links[k].scale = Vector3.ONE * SMALL

func show_as(a: int, b: int, delta: float) -> void:
	if a != shown:
		if a == INSIDE:
			rising = HATCH
		shown = a
		hull.position.y = 0.7 if a == WORN or a == HELD else 0.32 # before their face, where a friend can shoot it off
	if a == INSIDE:
		if rising > 0:
			hatch(delta)
			flying = false # that's for its owner
		return
	if rising > 0: # it's out already
		rising = 0
		host = null
	show()
	collision_layer = Arena.ENEMY
	stride += delta
	kick_legs(0.7, false)
	unfold(delta, a >= LEAPS, b / 255.0)

func disturbed() -> bool:
	return held > 0 or flying

func calm() -> bool:
	return rising <= 0 and not (on or in_hand or flying or rides or prey) and winding <= 0 and held <= 0 and dazed <= 0

func taken_over() -> void:
	hull.position.y = 0.32
	for link in links:
		link.scale = Vector3.ONE
	if shown == WORN or shown == HELD: # off it comes
		collision_layer = Arena.ENEMY
		if not flying:
			velocity = Vector3(randfn(0, 1.5), 3, randfn(0, 1.5))
			flying = true
	shown = -1

func _physics_process(delta: float) -> void:
	if rising > 0:
		hatch(delta)
		return
	if in_hand: # stab.gd does the rest
		position = arena.player.position + Vector3.UP * 0.9
		stride += delta
		return
	unfold(delta, on or leaping and flying or eats > 0)
	if on:
		suck(delta)
		return
	if eats > 0:
		feed(delta)
		return
	if rides:
		ride(delta)
		return
	if position.y < ground - FALL:
		hurt(health)
		return
	stride += delta
	slow -= delta
	if held > 0: # by the gravity gun
		held -= delta
		velocity = velocity.lerp(((held_at - position) * 5).limit_length(14), 1 - exp(-6 * delta))
		move_and_slide()
		body.rotation += Vector3(3, 5, 2) * delta
		wriggle(30, 1.0)
		return
	velocity.y -= 18 * delta
	var me: Vector3 = arena.player.position
	var flat := (me - position) * Vector3(1, 0, 1)
	var dist := flat.length()
	if flying:
		var before := velocity
		move_and_slide()
		wriggle(34, 1.0)
		if leaping:
			var up := clampf(velocity.y * 0.12, -0.7, 0.7)
			body.rotation = Vector3(lerp_angle(body.rotation.x, up + 0.15, 0.3), 0, 0) # mouth first
			if missed:
				if is_instance_valid(prey) and prey.health > 0 and (position + Vector3.UP * 0.2).distance_to(prey.pieces[1].mesh.global_position) < 0.6:
					mount()
					return
			elif climbs_on():
				return
			elif can_latch() and (position + Vector3.UP * 0.2).distance_to(arena.player.camera.global_position) < LEAP.reach:
				latch()
				return
			if arena.player.suit and arena.player.suit.worn() and (position + Vector3.UP * 0.2).distance_to(arena.player.camera.global_position) < 1.15: # there's glass
				land(velocity)
				arena.player.suit.splat(self)
				return
		else:
			body.rotation += Vector3(11, 2, 7) * delta
		if is_on_floor() or not leaping and get_slide_collision_count():
			land(before)
		return
	if arena.debt.phase == "hush": # it's gone quiet, and even this one presses itself to the floor
		velocity = Vector3(0, velocity.y, 0)
		move_and_slide()
		winding = 0
		body.position.y = lerpf(body.position.y, -0.05, 0.2)
		body.rotation = Vector3(0, 0, lerp_angle(body.rotation.z, 0, 0.3))
		return
	if dazed > 0: # on its back, legs in the air
		dazed -= delta
		velocity.x = move_toward(velocity.x, 0, 12 * delta)
		velocity.z = move_toward(velocity.z, 0, 12 * delta)
		move_and_slide()
		var over := PI if dazed > 0.25 else 0.0
		body.rotation = Vector3(0, body.rotation.y, lerp_angle(body.rotation.z, over, 0.25))
		body.position.y = lerpf(body.position.y, 0.3 if over else 0.0, 0.25)
		wriggle(26, 1.4)
		return
	body.position.y = lerpf(body.position.y, 0, 0.3)
	body.rotation = Vector3(body.rotation.x, 0, 0)
	rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.z), 12 * delta)
	think -= delta
	if think <= 0:
		think = 0.2
		route = arena.path(position, me)
		sees = arena.ray(position + Vector3.UP * 0.5, me + Vector3.UP, Arena.WORLD).is_empty()
	unseen = 0.0 if sees else unseen + delta
	if unseen > LOST and not arena.over: # or it could hold up the next floor forever
		unseen = 0
		position = arena.pick_grave() + Vector3.UP * 0.3
		arena.dig(position, 0.8)
		return
	var waiting: bool = waits() or arena.player.holds.has("sewn") # somebody else has you
	if not waiting and dist < 2 and climbs_on(): # whoever you're holding is in its way
		return
	if winding > 0 and not waiting: # rears up and shows you its teeth
		winding -= delta
		velocity = Vector3(0, velocity.y, 0)
		move_and_slide()
		body.rotation.x = lerp_angle(body.rotation.x, 0.95, 0.22)
		wriggle(40, 0.5)
		if winding <= 0:
			leap()
		return
	body.rotation.x = lerp_angle(body.rotation.x, 0, 0.3)
	var way := flat
	if (not sees or absf(me.y - position.y) > 1.5) and route.size() > 2:
		way = arena.cell_center(route[1].x, route[1].y) - position
		way.y = 0
		if way.length() < 0.5:
			route.remove_at(0)
	way = way.normalized()
	if arena.over:
		way = Vector3.ZERO
	elif waiting and dist < 6: # goes round you, out of reach
		if is_on_wall():
			orbit_speed = -orbit_speed
		winding = 0
		attack = 0.3 + absf(sin(orbit_speed * 9)) * 1.6 # never all at once afterwards
		way = flat.normalized()
		var ring := 4.5 - 1.7 * maxf(sin(stride * 1.3 + orbit_speed * 5), 0) # now and then it dares to come within reach of a blade
		way = (way.rotated(Vector3.UP, PI / 2 * signf(orbit_speed)) + way * (dist - ring)).normalized()
	elif dist > 3.5: # never quite straight at you
		way = way.rotated(Vector3.UP, sin(stride * 2.6 + orbit_speed) * 0.55)
	var pace := speed * (1 + frenzy * 0.4) * (0.4 if slow > 0 else 1.0) * (0.25 if fmod(stride + orbit_speed, 1.5) > 1.25 else 1.15) # in bursts
	velocity.x = move_toward(velocity.x, way.x * pace, 40 * delta)
	velocity.z = move_toward(velocity.z, way.z * pace, 40 * delta)
	move_and_slide()
	var moving := Vector2(velocity.x, velocity.z).length()
	wriggle(8 + moving * 6, 0.35 + moving * 0.14)
	groan -= delta
	if groan <= 0 and moving > 1:
		groan = randf_range(0.16, 0.3)
		arena.play("scuttle", position)
	attack -= delta
	if sees and dist < LEAP.near and attack <= 0 and not waiting and not arena.over and is_on_floor():
		winding = LEAP.wind_up
		arena.play("windup_teeth", position)

# One of them is on you, or was a moment ago.
func waits() -> bool:
	return is_instance_valid(arena.player.leech) or arena.player.bare < REST or arena.player.down or arena.coop and arena.coop.busy

func can_latch() -> bool:
	return not arena.over and not waits() and arena.player.dodged > arena.player.DODGE.safe and arena.player.holds.free_for("face")

# A little ahead of where you're going, so it takes a real change of direction to make it miss.
func leap() -> void:
	var p = arena.player
	var to: Vector3 = p.camera.global_position - Vector3.UP * 0.25 - position
	var before: Node3D = p.holds.on.throat.it if p.holds.has("throat") and p.holds.on.throat.covers(position) else null
	if before: # that's as far as it gets
		to = before.pieces[1].mesh.global_position - position
	var time := clampf(Vector2(to.x, to.z).length() / 8, 0.3, 0.5)
	to += Vector3(p.velocity.x, 0, p.velocity.z) * time * 0.7
	velocity = Vector3(to.x, to.y + 9 * time * time, to.z) / time
	flying = true
	leaping = true
	missed = false
	arena.play("unfold", position)

# You slipped past it. Whoever stands behind you has a head as well.
func misses() -> void:
	missed = true
	prey = null
	var way := (velocity * Vector3(1, 0, 1)).normalized()
	var least := 7.0
	for e in arena.near(position, 8):
		if e.pieces.size() < 11 or e.giant or e.boss or e.slams or e.crawling or e.parts or e.rising > 0 or e.upset or e.clutch or e.pieces[1].has("gone") or not e.lives_here():
			continue
		var to: Vector3 = e.pieces[1].mesh.global_position - position
		if to.length() < least and (to * Vector3(1, 0, 1)).normalized().dot(way) > 0.55:
			least = to.length()
			prey = e
	if not prey:
		return
	var to: Vector3 = prey.pieces[1].mesh.global_position - Vector3.UP * 0.2 - position
	var time := clampf(Vector2(to.x, to.z).length() / 9, 0.12, 0.7)
	to += prey.velocity * Vector3(1, 0, 1) * time # where his face will be
	velocity = Vector3(to.x, to.y + 9 * time * time, to.z) / time

# --- On somebody else's ---

func mount() -> void:
	eats = 0.001
	bite = 0.15
	flying = false
	leaping = false
	velocity = Vector3.ZERO
	prey.strike = 9.0
	arena.play("face_trap", position, prey.throat)
	arena.spray(position, Vector3.UP, 1.2)

# It eats him alive, and he tears at it and blunders about without seeing a thing.
func feed(delta: float) -> void:
	eats += delta
	stride += delta
	if not is_instance_valid(prey) or prey.health <= 0 or prey.parts or prey.pieces[1].has("gone") or eats > EATS.most:
		gets_off()
		return
	var head: Transform3D = prey.pieces[1].mesh.global_transform.orthonormalized()
	position = head * Vector3(0, -0.05, -0.3) + Vector3.DOWN * 0.32
	rotation = Vector3.ZERO
	var hugs := head.basis * Basis.from_euler(Vector3(0.9 + 0.12 * sin(stride * 11), PI + 0.15 * sin(stride * 7), 0.2 * sin(stride * 9)))
	body.transform = Transform3D(hugs, Vector3.UP * 0.32) * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 1.5 * LINK))
	wriggle(38, 0.9)
	prey.lose_track(0.5)
	prey.awed = true # both hands at its own face
	prey.awed_by = position
	bite -= delta
	if bite > 0:
		return
	bite = EATS.every
	arena.play("blind_bite", position, prey.throat * (1.14 - 0.28 * eats / EATS.most))
	arena.spray(position + Vector3.UP * 0.2, (head.basis * Vector3(randfn(0, 0.6), 0.6, -1)).normalized(), 1.5)
	prey.jolt += Vector3(randf_range(0.2, 0.5), randf_range(-0.5, 0.5), randf_range(-0.3, 0.3))
	prey.wound(1, Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.14), -0.14), 60)
	prey.hurt(int(prey.max_health * 0.2))

func gets_off() -> void:
	leaves()
	velocity = Vector3(randfn(0, 1.5), 3.5, randfn(0, 1.5))
	flying = true
	leaping = false

func leaves() -> void:
	if is_instance_valid(prey) and eats > 0:
		prey.awed = false
		prey.lost = minf(prey.lost, 0.3)
	prey = null
	eats = 0
	body.position = Vector3.ZERO

func land(before: Vector3) -> void:
	dazed = DAZED.missed if leaping else DAZED.thrown if born else DAZED.born
	if eats <= 0: # it didn't get him either
		prey = null
		missed = false
	born = true
	attack = dazed + 0.4
	flying = false
	leaping = false
	collision_mask = Arena.SOLID | Arena.FENCE
	velocity *= 0.4
	arena.play("scuttle", position, 0.66, 2)
	if before.length() > 9:
		arena.spray(position + Vector3.UP * 0.2, Vector3.UP, 0.7)
	if impact:
		var landed := impact
		impact = 0
		hurt(landed)

# --- Inside and out ---

# It thrashes about in the chest, and then it's through.
func hatch(delta: float) -> void:
	hide()
	rising -= delta
	if is_instance_valid(host) and not host.pieces[0].has("gone"):
		position = host.pieces[0].mesh.global_position
		var hard := 1 - rising / HATCH
		host.jolt = Vector3(0.7 * hard + randfn(0, 0.25), randfn(0, 0.5), randfn(0, 0.4)) * hard
		if host.parts:
			host.parts[0].apply_central_impulse(Vector3(randfn(0, 1), randf_range(0.5, 2), randfn(0, 1)) * hard * 0.5 * host.parts[0].mass)
		if randf() < 0.15:
			arena.spray(position, -host.basis.z, 0.3)
			arena.play("birth_pain", position, 0.84 + hard * 0.4)
	if rising > 0:
		return
	show()
	var out: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
	if is_instance_valid(host) and not host.pieces[0].has("gone"):
		var chest: Dictionary = host.pieces[0]
		Gore.carve(chest, Vector3(0, 0.04, -0.12), 0.21)
		host.settle(0)
		arena.bleed(chest.mesh, Vector3(0, 0, -0.1), Vector3.FORWARD, 2.0)
	arena.spray(position, (out.normalized() + Vector3.UP).normalized(), 3.0)
	arena.spray(position, Vector3.UP, 1.6)
	arena.burst(position, Color("a8c040"), 26, 0.06)
	arena.play("hatch", position)
	host = null
	position.y = maxf(position.y - 0.2, ground + 0.05)
	collision_layer = Arena.ENEMY
	rotation.y = atan2(-out.x, -out.z)
	velocity = out.normalized() * 2.2 + Vector3.UP * 4.5
	flying = true
	leaping = false
	impact = 0
	body.rotation = Vector3(1.2, 0, 0)
	if at_you and not waits():
		leap()

# --- On the back of whoever you're holding ---

func climbs_on() -> bool:
	var holds = arena.player.holds
	if not holds.has("throat") or is_instance_valid(holds.on.throat.rider) or not holds.on.throat.covers(position - velocity * 0.1):
		return false
	var throat: RefCounted = holds.on.throat
	var leg: bool = not flying and is_on_floor() and ((position - throat.it.position) * Vector3(1, 0, 1)).length() < 0.75
	if not leg and position.distance_to(throat.it.pieces[1].mesh.global_position) > RIDE.reach:
		return false
	got_on = 0.1 if leg else 0.6
	rides = throat
	throat.rider = self
	rode = 0.0
	flying = false
	leaping = false
	velocity = Vector3.ZERO
	body.transform = Transform3D.IDENTITY
	throat.press.speed += Vector3(2.4, 0.8, 0)
	throat.it.trunk.speed += Vector3(-6, randf_range(-3, 3), 0)
	arena.player.shake = maxf(arena.player.shake, 0.5)
	arena.play("ride_back", position)
	arena.play("rider_cry", position)
	return true

func ride(delta: float) -> void:
	if not is_instance_valid(rides.it) or rides.over:
		falls_off(Vector3.ZERO)
		return
	var before := rode
	rode += delta
	stride += delta
	sit(rides.it.pieces[1].node.global_transform)
	position = links[1].global_position - Vector3.UP * 0.2
	kick_legs(0.8, false)
	if fmod(before, 0.3) > fmod(rode, 0.3):
		arena.play("ride_up", position, 1.0 + randf_range(-0.06, 0.1))
	if rode < RIDE.takes:
		return
	rides.rider = null
	rides = null
	body.transform = Transform3D.IDENTITY
	if can_latch():
		latch()
	else:
		falls_off(Vector3.UP * 2)

# Every frame, before your arms are drawn. It hangs on, looks at you over their head, and then it comes.
func sit(head: Transform3D) -> void:
	var u := rode / RIDE.takes
	var along := lerpf(got_on, 0.92, smoothstep(0, 0.3, u)) + 0.86 * smoothstep(0.55, 1, u) + sin(stride * 11) * 0.015
	head = head.orthonormalized()
	for k in links.size():
		var at := on_the_way(along - k * LINK * 0.9)
		var next := on_the_way(along - k * LINK * 0.9 + 0.05)
		var way := head.basis * (next - at).normalized()
		if k == 0: # its face is always towards you
			way = way.lerp((arena.player.camera.global_position - head * at).normalized(), 0.75).normalized()
		links[k].global_transform = Transform3D(Basis.looking_at(way, (head.basis * Vector3(0, 0.5, 1)).normalized() if absf(way.y) > 0.6 else Vector3.UP), head * at)

func on_the_way(far: float) -> Vector3:
	for k in OVER.size() - 1:
		var long: float = OVER[k].distance_to(OVER[k + 1])
		if far < long or k == OVER.size() - 2:
			return OVER[k].lerp(OVER[k + 1], minf(far / long, 1.4))
		far -= long
	return OVER[-1]

# They're gone, or it is: thrown off with them.
func falls_off(speed_now: Vector3) -> void:
	if rides and rides.rider == self:
		rides.rider = null
	rides = null
	for link in links:
		link.scale = Vector3.ONE
	body.transform = Transform3D.IDENTITY
	collision_mask = Arena.AIR
	velocity = speed_now + Vector3.UP * 1.5
	flying = true
	leaping = false

# --- On your face ---

# Its whole head opens into the mouth in maw.gd when it leaps, and closes again when it missed or was thrown.
func unfold(delta: float, wide := on or leaping and flying, bites := 0.4) -> void:
	if wide and not maw:
		maw = Maw.new()
		links[0].add_child(maw)
		links[0].get_child(0).mesh = meshes.bare
	if not maw:
		return
	bloom = move_toward(bloom, float(wide), delta * (4.5 if wide else 2.5))
	maw.scale = Vector3.ONE * lerpf(0.35, 1, bloom)
	maw.position.z = lerpf(-0.09, -0.34, bloom) - (minf(arena.player.grip, 1) * Maw.STRETCH if on else 0.0)
	if not on:
		maw.chew(bites, stride, 0.0 if wide else 0.6)
	if bloom <= 0:
		maw.queue_free()
		maw = null
		links[0].get_child(0).mesh = meshes.link0

func latch() -> void:
	on = true
	flying = false
	leaping = false
	bite = 0.25
	collision_layer = 0
	velocity = Vector3.ZERO
	arena.player.seize(self)
	body.reparent(arena.player.camera, false)
	for link in links:
		link.rotation = Vector3.ZERO # or its mouth is off to one side
	bloom = maxf(bloom, 0.7)
	unfold(0)
	hold_on(1.0)
	arena.play("clamp")

func suck(delta: float) -> void:
	position = arena.player.position + Vector3.UP * 0.9
	stride += delta
	var before := bite
	bite -= delta
	if not arena.over:
		# Each lip has its own lead. Follow it across the actual camera.
		for j in range(maw.off, Maw.LIPS):
			var i: int = Maw.COMES_OFF[j]
			var due: float = (0.075 + maw.lead[i]) * SUCK.every
			if before > due and bite <= due:
				var side := cos(i * TAU / Maw.LIPS + 0.17)
				var c: Camera3D = arena.player.camera
				arena.play("fang", c.global_transform * Vector3(side * 0.28, 0, -0.17), 0.92 + side * 0.22)
		if before > 0.29 and bite <= 0.29:
			arena.play("gulp", null, 0.82, -3)
	if bite <= 0:
		bite = SUCK.every
		if not arena.over: # or it eats on in silence
			tear()
	hold_on(0.5)

# A bite takes a piece out of you: it flies past and sticks to your eyes, and your head is jerked about.
func tear() -> void:
	var p = arena.player
	p.hurt(mini(SUCK.damage, p.health - 1), position - p.basis.z, true) # it wears you down, but never kills you
	arena.play("gnaw", null, 0.91 + p.grip * 0.28)
	arena.play("gulp", null, 1.12)
	p.neck.speed += Vector3(randf_range(1.4, 2.6), randf_range(-2.2, 2.2), randf_range(-3, 3))
	p.body.speed += Vector3(0, -0.25, -0.6)
	p.shake = maxf(p.shake, 0.6)
	gush(26, Arena.BLOOD, 0.011)
	gush(9, Color("b8746a"), 0.02) # and flesh
	stain(randi_range(3, 5))

# Out of its mouth and past your eyes.
func gush(many: int, color: Color, size: float) -> void:
	var c: Camera3D = arena.player.camera
	var b = arena.burst(c.global_position - c.global_basis.z * 0.3 - c.global_basis.y * 0.03, color, many, size)
	b.shine = 0
	b.direction = c.global_basis.z + c.global_basis.y * 0.7
	b.spread = 65
	b.slowest = 0.5
	b.fastest = 2.2
	b.smallest = 0.35

func stain(many: int) -> void:
	if not is_instance_valid(stains):
		stains = Maw.Stains.new()
		arena.player.camera.add_child(stains)
	stains.add(many)

# Mouth first against your face, its body behind it and its legs round your head. It comes at your eyes when it bites, and
# shuts out the light. Pulling brings it away, though its lips hold on.
func hold_on(much: float) -> void:
	var pulled: float = minf(arena.player.grip, 1)
	var had := maw.off
	maw.chew(clampf(bite / SUCK.every, 0, 1), stride, pulled)
	if maw.off > had: # one more lip comes off
		arena.play("lip", null, 0.82 + maw.off * 0.057)
		arena.player.neck.speed += Vector3(-1.2, randf_range(-1, 1), randf_range(-1.5, 1.5))
		gush(8, Arena.BLOOD, 0.012)
		stain(1)
	var black := smoothstep(SUCK.every - 0.16, SUCK.every - 0.04, bite) # right after a bite
	arena.city.dim = lerpf(0.36, 1, sqrt(maw.open)) * (1 - black * 0.8)
	for k in links.size(): # what it drinks runs down its body
		var full := pow(maxf(sin(stride * 7 - k * 1.1), 0), 3)
		links[k].scale = Vector3(1 + full * 0.22, 1 + full * 0.22, 1) if k else Vector3.ONE
		links[k].position = Vector3(sin(stride * 4 - k * 0.8) * 0.02 * k, 0.15 + k * k * 0.006, (k - 1.5) * LINK)
	var face := Transform3D(Basis.from_euler(Vector3(sin(stride * 9) * 0.04 - 0.04 + pulled * randfn(0, 0.03), PI + sin(stride * 7) * 0.05, sin(stride * 5) * 0.07 + pulled * randfn(0, 0.08))),
		Vector3(sin(stride * 6) * 0.008 + randfn(0, 0.006) * pulled, -0.01, -maw.far))
	var to := face * Transform3D(Basis.IDENTITY, -links[0].position - maw.position)
	body.transform = to if much >= 1 else body.transform.interpolate_with(to, much)

# Where your hand holds on to it, beside its lips, as the camera sees it. side: 1 for the right.
func handle(side: float) -> Vector3:
	return body.transform * links[0].transform * maw.transform * Vector3(-side * lerpf(0.19, 0.31, maw.open), -0.08, -0.06)

func let_go() -> void:
	on = false
	in_hand = false
	body.reparent(self, false)
	body.transform = Transform3D.IDENTITY
	for link in links:
		link.scale = Vector3.ONE
	collision_layer = Arena.ENEMY
	arena.city.dim = 1
	if arena.player.leech == self:
		arena.player.leech = null

# --- In your hand ---

func taken() -> void:
	arena.play("tear_free")
	on = false
	in_hand = true
	arena.city.dim = 1
	cord.clear()
	for link in links:
		cord.append(link.global_position)
	cord_was = cord.duplicate()
	gush(24, Arena.BLOOD, 0.014)
	stain(6)

# Where it is, as your eyes see it: held by the neck there, its head turned like that and facing you, and the rest of it a chain
# with real weight. Alive it whips about, scratches at your sleeve and winds its tail around your arm. Dead it only swings.
func dangle(neck: Vector3, turn: Vector3, wild: float, stiff: float, delta: float) -> void:
	var eyes: Transform3D = arena.player.camera.global_transform
	var face := Basis(Vector3.UP, PI) * Basis.from_euler(turn)
	body.transform = Transform3D.IDENTITY
	links[0].transform = Transform3D(face * Basis.from_scale(Vector3.ONE * SMALL), neck + Vector3(0, 0.05, 0) + face * Vector3(0, 0.06, -0.08))
	cord[0] = eyes * links[0].position
	cord[1] = eyes * (neck + Vector3(0, -0.03, -0.04))
	var sleeve: Transform3D = arena.player.limbs.arms[1][1].global_transform
	for k in range(2, cord.size()):
		var speed := ((cord[k] - cord_was[k]) * exp(-delta * (1.6 if wild <= 0 else 5.0))).limit_length(0.2)
		cord_was[k] = cord[k]
		var push := Vector3.DOWN * 9.8 + eyes.basis * Vector3(sin(stride * 15 - k * 1.1) * 80, cos(stride * 11 - k * 0.8) * 34, cos(stride * 13 - k) * 44) * wild
		if k > 3 and wild > 0 and wild < 2: # its tail finds your arm
			push += (sleeve * Vector3(0.06 if k == 4 else -0.05, -0.03 if k == 4 else 0.06, 0.02 - (k - 4) * 0.1) - cord[k]) * 260
		cord[k] += speed + push * delta * delta
	for again in 6:
		for k in range(2, cord.size()):
			var way := cord[k] - cord[k - 1]
			var off := way.normalized() * (way.length() - LINK * SMALL)
			cord[k] -= off * (1.0 if k == 2 else 0.5)
			if k > 2:
				cord[k - 1] += off * 0.5
	if stiff > 0:
		for k in range(2, cord.size()):
			cord[k] = cord[k].lerp(cord[1] + eyes.basis * Vector3(0.12, -0.8, -0.55).normalized() * LINK * SMALL * (k - 1), stiff)
	var into := eyes.affine_inverse()
	for k in range(1, links.size()):
		var at := into * cord[k]
		var near := minf(neck.z + 0.1, -0.28)
		if at.z > near: # never in your face again
			at.z = near
			cord[k] = eyes * at
		links[k].transform = Transform3D(Basis.looking_at(into * cord[k - 1] - at, Vector3(0, 0.25, -1)) * Basis.from_scale(Vector3.ONE * SMALL), at)
	kick_legs(wild, wild <= 0)

func kick_legs(wild: float, dead: bool) -> void:
	for i in legs.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var t := stride * (29 + i % 3 * 5) + i * 1.9
		var much := minf(wild, 1.4)
		legs[i].rotation = Vector3(0, (PI if side < 0 else 0.0) + sin(t) * 0.7 * much, lerpf(legs[i].rotation.z, (0.1 if not dead else -0.8) + maxf(cos(t), 0) * 0.8 * much, 0.3))

# How big its mouth is, and what it does with it (chew in maw.gd).
func gape(much: float, bites: float, t: float) -> void:
	bloom = lerpf(bloom, much, 0.2)
	maw.scale = Vector3.ONE * lerpf(0.35, 1, bloom)
	maw.position = Vector3(0, 0, lerpf(-0.09, -0.34, bloom))
	maw.chew(bites, t, 0)

func blink(lit: bool) -> void:
	maw.rings[0].get_child(0).visible = lit
	links[0].get_child(0).mesh = meshes.bare if lit else meshes.blind

# Nothing holds its mouth any more.
func slacken(delta: float) -> void:
	bloom = move_toward(bloom, 0.12, delta * 0.35)
	maw.scale = Vector3(1, 1.12, 1) * lerpf(0.35, 1, bloom)
	maw.position = Vector3(0, -0.02, lerpf(-0.09, -0.34, bloom))

# Which way its mouth points, as your eyes see it.
func facing() -> Vector3:
	return -links[0].basis.z.normalized()

# Across your hand, belly up, its head on your left. here: its middle, as your eyes see it. laid: how far it's there yet. Alive it
# arches and kicks, dead it folds over your hand on both sides.
func cradle(here: Vector3, laid: float, wild: float, dead: bool, delta: float) -> void:
	var eyes: Transform3D = arena.player.camera.global_transform
	var into := eyes.affine_inverse()
	body.transform = Transform3D.IDENTITY
	for k in cord.size():
		var off := k - 2.5
		var lies := here + Vector3(off, 0, 0) * LINK * SMALL + Vector3(0, -0.006 * off * off, 0.004 * off)
		var speed := ((cord[k] - cord_was[k]) * exp(-delta * 4)).limit_length(0.2)
		cord_was[k] = cord[k]
		if k == 2 or k == 3: # there your hand is
			cord[k] = cord[k].lerp(eyes * lies, maxf(laid, 0.3))
			continue
		cord[k] += speed + (Vector3.DOWN * 9.8 + eyes.basis * Vector3(0, sin(stride * 23 - k * 2.1) * 90, cos(stride * 17 - k) * 60) * wild) * delta * delta
		if not dead: # it holds itself straight
			cord[k] = cord[k].lerp(eyes * lies, 0.22 * maxf(laid, 0.3))
	for again in 6:
		for k: int in [1, 0, 4, 5]:
			var to: int = k + 1 if k < 2 else k - 1
			var way := cord[k] - cord[to]
			cord[k] = cord[to] + way.normalized() * LINK * SMALL
	for k in links.size():
		var at := into * cord[k]
		var ahead: Vector3 = into * cord[k - 1] - at if k else at - into * cord[1]
		links[k].transform = Transform3D(Basis.looking_at(ahead, Vector3(0, -0.8, -0.6)) * Basis.from_scale(Vector3.ONE * SMALL), at)
	kick_legs(wild, dead)

# One hard flinch, all of it at once.
func jerk(much: float) -> void:
	var up: Vector3 = arena.player.camera.global_basis.y
	for k: int in [0, 1, 4, 5]:
		cord_was[k] -= up * randf_range(0.02, 0.05) * much + random_direction() * 0.02 * much

# A knife went in there. at: as your eyes see it. A long cut, across or along.
func stabbed(k: int, at: Vector3, big := 1.0) -> void:
	var hole := MeshInstance3D.new()
	hole.mesh = Stab.made.wound
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	links[k].add_child(hole)
	hole.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.BACK, randf_range(-0.6, 0.6) + PI / 2 * (holes.size() % 2)) * Basis.from_scale(Vector3(0.9, 1.7, 1.2) * big), links[k].transform.affine_inverse() * at)
	holes.append(hole)

# You've killed it, but it still hangs from your hand.
func finish() -> void:
	health = 0
	for k in cord.size(): # all at once there's nothing left in it
		cord_was[k] = cord[k].lerp(cord_was[k], 0.15)
	blink(false)
	maw.chew(0.3, stride, 0)
	remove_from_group("enemies")
	arena.player.leech = null
	arena.enemy_died(self)

# Through it goes. Swung from the side it's cut across, between two links. From above it's split from its mouth to its tail.
# It dies of that whatever its health is. If it's still inside a body it comes out in two.
func halve(_off: Vector3, normal: Vector3, way: Vector3, _hurts: int, _fast: float) -> void:
	if health <= 0 or on or in_hand:
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("halved", [tag, normal, way])
	leaves()
	if rising > 0:
		rising = 0
		show()
		if is_instance_valid(host) and not host.pieces[0].has("gone"):
			position = host.pieces[0].mesh.global_position
	health = 0
	remove_from_group("enemies")
	collision_layer = 0
	var mid := body.global_transform * Vector3(0, 0.15, 0)
	var along := body.global_basis.z.normalized()
	var beside := (way * Vector3(1, 0, 1)).normalized()
	var goes := velocity.limit_length(9) * 0.75 + Vector3.UP * 1.8
	arena.spray(mid, (way + Vector3.UP * 0.5).normalized(), 2.0)
	arena.burst(mid, Color("a8c040"), 26, 0.05)
	arena.play("split", mid)
	links[0].get_child(0).mesh = meshes.link0
	if absf(normal.y) > 0.6 or absf(normal.dot(along)) > 0.6:
		var at := randi_range(2, 4)
		var front := string_up(range(at), goes + beside * 2.2)
		var rear := string_up(range(at, links.size()), goes * 0.6 - beside * 2.0)
		cap(front[-1], links[at - 1], 1.0)
		cap(rear[0], links[at], -1.0)
		twitch(front, arena.player if randf() < 0.4 else null)
		twitch(rear)
	else:
		var out := body.global_basis.x.normalized()
		for side: float in [-1, 1]:
			twitch(string_up(range(links.size()), goes + out * side * 2.6, side))
	body.queue_free()
	queue_free()
	arena.enemy_died(self)

# The end of a half, cut open.
func cap(b: RigidBody3D, link: Node3D, end: float) -> void:
	var m := MeshInstance3D.new()
	m.mesh = meshes.cap
	b.add_child(m)
	var wide: float = LINKS[links.find(link)] / 0.25
	m.global_transform = link.global_transform * Transform3D(Basis(Vector3.UP, 0.0 if end > 0 else PI) * Basis.from_scale(Vector3(wide, wide, 1)), Vector3(0, 0, end * LINK * 0.55))
	arena.bleed(m, Vector3.ZERO, Vector3.BACK, 0.9)

# It doesn't know yet that it's dead. to: whoever its front half still comes for, for a second or two. Nothing but a show.
static func twitch(them: Array[RigidBody3D], to: Node3D = null) -> void:
	var many := 22 if to else 13
	var done := [0]
	var life := them[0].create_tween().set_loops(many)
	life.tween_callback(func() -> void:
		done[0] += 1
		var much: float = 1 - done[0] / float(many)
		for b in them:
			if is_instance_valid(b):
				b.apply_central_impulse(Vector3(randf_range(-1, 1), randf_range(0, 1.2), randf_range(-1, 1)) * b.mass * much)
				b.angular_velocity += Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)) * much
		var head := them[0]
		if to and is_instance_valid(to): # it hauls itself along, in jerks
			head.apply_central_impulse(((to.position - head.position) * Vector3(1, 0, 1)).limit_length(1) * head.mass * (2.4 if done[0] % 3 == 0 else 0.4))
		if done[0] == many and head.get_child(1) is MeshInstance3D and head.get_child(1).mesh == meshes.link0:
			head.get_child(1).mesh = meshes.dead).set_delay(0.09)

# These links, each a body of its own and hanging together. side: only their left (-1) or right half.
func string_up(which: Array, speed_now: Vector3, side := 0.0) -> Array[RigidBody3D]:
	var all: Array[RigidBody3D] = []
	for k: int in which:
		var link := links[k]
		var what: MeshInstance3D = link.get_child(0)
		if side:
			what = MeshInstance3D.new()
			what.mesh = meshes["half%d%d" % [k, side]]
			link.add_child(what)
		var b: RigidBody3D = arena.toss(what, speed_now, "flop" if not all else "")
		b.angular_velocity = random_direction() * 2.5
		b.mass = 2.0
		b.set_meta("flesh", true)
		b.set_meta("strung", true)
		for extra in link.get_children(): # its legs, and the hole a knife made
			if extra in holes or extra in legs and extra.position.x * side >= 0:
				extra.reparent(b)
		if all: # your fist kept its head further from the rest than it's long, and it would lie there like that, in two pieces
			var most: float = (b.get_child(0).shape.size.z + all[-1].get_child(0).shape.size.z) * 0.45
			b.position = all[-1].position + (b.position - all[-1].position).limit_length(most)
			var joint := PinJoint3D.new()
			b.add_child(joint)
			joint.global_position = (b.global_position + all[-1].global_position) / 2
			joint.node_a = joint.get_path_to(all[-1])
			joint.node_b = joint.get_path_to(b)
		all.append(b)
	return all

# A blade goes through what's lying there: this link comes off the one before it.
static func cut_loose(b: RigidBody3D, way: Vector3) -> void:
	for joint in b.get_children().filter(func(n: Node) -> bool: return n is PinJoint3D):
		joint.queue_free()
	b.remove_meta("strung")
	b.apply_central_impulse((way * 2.5 + Vector3.UP * 2.2) * b.mass)

# And now it lies there: links that hang together, and can be kicked and shot like everything else that's dead.
func drop_dead(speed_now: Vector3) -> void:
	in_hand = false
	links[0].get_child(0).mesh = meshes.dead
	if maw:
		maw.hide()
	string_up(range(links.size()), speed_now)
	body.queue_free()
	queue_free()

# It twists out of your hand and lands at your feet, a third of its health gone.
func slip() -> void:
	let_go()
	var p = arena.player
	var ahead: Vector3 = -p.basis.z
	var from: Vector3 = p.camera.global_position
	var hit: Dictionary = arena.ray(from, from + ahead * 0.8, Arena.WORLD)
	position = from + ahead * (0.5 if not hit else maxf(from.distance_to(hit.position) - 0.35, 0)) + Vector3.DOWN * 0.45
	rotation.y = p.rotation.y + PI
	velocity = ahead * 2.6 + p.basis.x * randf_range(-1.6, 1.6) + Vector3.UP * 1.4
	flying = true
	leaping = false
	collision_mask = Arena.AIR
	impact = max_health / 3
	arena.spray(position, ahead, 0.8)

func _exit_tree() -> void:
	if (on or in_hand) and is_instance_valid(body): # it's on the camera, so it wouldn't go with the rest
		body.queue_free()
		arena.city.dim = 1
		if is_instance_valid(arena.player):
			arena.player.leech = null

# A wave runs down its body and its legs ripple. fast: how quickly, much: how far they reach.
func wriggle(fast: float, much: float) -> void:
	lunge += fast * get_physics_process_delta_time()
	for k in links.size():
		var t := lunge * 0.55 - k * 0.9
		links[k].position = Vector3(sin(t) * 0.03 * minf(much, 1), 0.15 + maxf(cos(t * 0.8), 0) * 0.05 * minf(much, 1), (k - 1.5) * LINK)
		links[k].rotation = Vector3(0, cos(t) * 0.3 * minf(much, 1), 0)
	for i in legs.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var t := lunge + (i / 2) * 1.3 + (PI if side > 0 else 0.0)
		legs[i].rotation = Vector3(0, (PI if side < 0 else 0.0) + sin(t) * 0.55 * minf(much, 1), maxf(cos(t), 0) * 0.5 * minf(much, 1.2))

# --- What you do to it ---

func hurt(amount: int, _head := false) -> void:
	if health <= 0 or rising > 0:
		return
	health -= amount
	arena.burst(position + Vector3.UP * 0.2, Color("a8c040"), 8, 0.05)
	arena.burst(position + Vector3.UP * 0.2, Color("6a0808"), 6, 0.055)
	if health <= 0:
		arena.by_itself(die)

func die() -> void:
	health = 0
	if volts:
		volts.goes_off()
	if rides:
		rides.rider = null
		rides = null
	leaves()
	if on or in_hand:
		let_go()
		position += -arena.player.basis.z * 0.5
	remove_from_group("enemies")
	collision_layer = 0
	arena.spray(position + Vector3.UP * 0.2, Vector3.UP, 1.4)
	arena.burst(position + Vector3.UP * 0.2, Color("a8c040"), 30, 0.07)
	arena.play("split", position, 0.82)
	links[0].get_child(0).mesh = meshes.link0
	for link in links:
		arena.toss(link.get_child(0), (kick if kick else away() * 2) + random_direction() * 2.5 + Vector3.UP * randf_range(1.5, 4), "dead_hit")
	hide()
	queue_free()
	arena.enemy_died(self)

func launch(dir: Vector3, power: float) -> void:
	if rising > 0 or on or in_hand:
		return
	if rides:
		falls_off(Vector3.ZERO)
	leaves()
	held = 0
	winding = 0
	dir.y = 0
	velocity = dir.normalized() * power + Vector3.UP * minf(power * 0.5, 7)
	flying = true
	leaping = false
	collision_mask = Arena.AIR

func throw_to(points: Array, power: int, solid := true, eye: Variant = null) -> void:
	if rising <= 0 and not on and not in_hand:
		super(points, power, solid, eye)

func stagger(way: Vector3, power: float) -> void:
	if not leaping:
		launch(way, power * 0.7)

func grab(at: Vector3) -> void:
	if rising > 0 or on or in_hand:
		return
	if rides:
		falls_off(Vector3.ZERO)
	leaves()
	flying = false
	leaping = false
	winding = 0
	held = HELD_TIME
	held_at = at + random_direction() * 0.6

func chill(_amount: float, hit: int, _power: int) -> void:
	slow = 1.0
	hurt(maxi(hit, 1))

func nail(_dir: Vector3, fuse: float, power: int) -> void:
	slow = 2.5
	if fuse:
		var at := position + Vector3.UP * 0.4
		get_tree().create_timer(1.0, false).timeout.connect(arena.blast.bind(at, fuse, power))

func swept(way: Vector3) -> void:
	rising = 0 # not even inside a body
	kick = way * 14 + Vector3.UP * 6
	arena.city.kaboom.flame(position + Vector3.UP * 0.2, 0.16, 14)
	hurt(max_health)

func struck(_from: Vector3, _dir: Vector3) -> Dictionary: return {}
func is_head(_at: Vector3) -> bool: return false
func clings_on(_amount: int, _chance := CLING, _waist := false, _way := Vector3.ZERO) -> bool: return false
func wound(_i: int, _at: Vector3, _power: int) -> void: pass
func maul(_hit: Dictionary, _s: Dictionary, _dir: Vector3, _force: float) -> void: pass
func slice(_plane: Plane, _way: Vector3) -> void: pass
func gash(_plane: Plane, _way: Vector3) -> void: pass
func blow_apart(_chance: float) -> void: pass
func sever(_i: int, _speed_now: Vector3) -> void: pass
func lose(_i: int) -> void: pass
func limp(_joined := true) -> void: pass
func shove(_speed_now: Vector3) -> void: pass
