extends Node3D
# The bottomless grave. The player throws a small coffin. The coffin slams down as a big coffin, something rattles inside, the lid flies open, and
# there's no bottom in the coffin: a shaft that goes down for ever. Everybody around is dragged across the floor and over the coffin's edge, with
# whatever lies about, and the coffin pulls at the player too. Then the lid falls shut, the coffin can't hold the dead, and the coffin bursts (the user: "a coffin
# thing that i throw and then theres a coffin on the ground that opens up and all the zombies nearby get sucked in").
# `position` is the floor under the coffin.

const Arena := preload("res://game/arena.gd")
const Shell := preload("res://game/shell.gd")
const Wreck := preload("res://game/wreck.gd")
const Nails := preload("res://game/nails.gd")
const GROWS := 0.22 # seconds until the coffin has grown to full size
const OPENS := 0.85 # until the lid is off
const HOLDS := 4.6
const LASTS := HOLDS
const SHUTS := 0.75 # from the lid falling to the bang
const PULL := 11.0 # metres
const YOU := 7.0 # and you
const LONGER := {time = 1.6, reach = 1.45} # with the DEEPER GRAVE
const BONES := {each = 4, most = 28, far = 17.0, hurts = 190, fast = 42.0} # BONES TO SPARE: for each enemy in the grave
const EATS := 1.15
const FALLS := 0.42 # seconds that an enemy needs to go down the shaft
const BANG := {reach = 5.5, damage = 150}
const BITS := 150
const RIM := 0.66 # how high the coffin is
const WIDE := [[-1.3, -1.02, 0.72], [-1.02, -0.72, 0.92], [-0.72, -0.3, 1.12], [-0.3, 0.15, 1.02], [0.15, 0.6, 0.9], [0.6, 1.0, 0.78], [1.0, 1.3, 0.66]] # along the coffin: from, to, how wide
const WOOD := ["5a4224", "46331a", "664c2a", "503a1e"]

# What the player sees when looking into the coffin: a shaft worked out from where the player's eyes are, that everything falls down.
const ABYSS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, shadows_disabled;
uniform float hungry = 1.0;
varying vec3 at;
varying vec3 eye;
void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1137));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
void fragment() {
	vec3 d = normalize(at - eye);
	vec2 side = (sign(d.xz) * vec2(0.52, 1.27) - at.xz) / (d.xz + sign(d.xz) * 0.0001);
	float far = min(side.x, side.y);
	vec3 p = at + d * far;
	float down = at.y - p.y;
	float along = side.x < side.y ? p.z : p.x + 7.0;
	vec2 cell = floor(vec2(along * 7.0, (p.y + TIME * 5.0 * hungry) * 5.0));
	float n = hash(cell);
	vec3 earth = mix(vec3(0.05, 0.028, 0.02), vec3(0.17, 0.1, 0.07), n) * exp(-down * 0.42);
	float falls = step(0.93, hash(vec2(cell.x, floor((p.y + TIME * 14.0 * hungry) * 1.7) + 90.0))); // what fell in before
	vec3 light = mix(vec3(0.62, 0.22, 1.0), vec3(1.0, 0.42, 0.1), hash(cell.xx + 4.0));
	float ring = smoothstep(0.75, 1.0, fract(p.y * 0.4 + TIME * 1.6 * hungry)) * exp(-down * 0.13);
	ALBEDO = earth + light * (falls * exp(-down * 0.12) * 1.6 + ring * (0.35 + 0.5 * n));
	ALBEDO = to_light(ALBEDO);
}
"""
static var abyss_look: ShaderMaterial
static var made := {} # the coffin's meshes

var arena: Node3D
var velocity := Vector3.ZERO
var from_friend := false # a friend threw the coffin: the player at this machine only sees the coffin
var look: Node3D # the small coffin, while the coffin flies
var t := -1.0 # seconds since the coffin landed
var flown := 0.0
var coffin: Node3D
var lid: Node3D
var seam: MeshInstance3D # what shines out of the crack
var rings: Array[MultiMeshInstance3D] = [] # what's sucked in, in two colours: along the floor, and out of the air
var dust := [] # each piece of the dust: [how far out, where around, how fast, how high]
var glow := OmniLight3D.new()
var going := [] # enemies on the way down: [the enemy's body, where the body was, seconds]
var since := {} # when the coffin got hold of which enemy
var eaten := 0
var next_crate := 0.0
var next_bite := 0.0
var done := {}
var hum: Node # the hum goes on for as long as the lid is open
var angle := 0.0 # of the lid
var swing := 0.0
var deep := Nails.has("deeper") # DEEPER GRAVE of the dead tree. A friend says so for a friend's grave
var lasts := HOLDS * (LONGER.time if deep else 1.0)
var left := lasts # seconds the coffin stays open, for the display

# --- What the coffin is made of ---

static func abyss() -> ShaderMaterial:
	if not abyss_look:
		abyss_look = Arena.shaded(ABYSS)
	return abyss_look

# Boxes: [size, middle, colour]. The lid's boxes lie as if the lid's hinge were at zero.
static func boxes(of: String) -> Array:
	var all := []
	for i in WIDE.size():
		var from: float = WIDE[i][0]
		var long: float = WIDE[i][1] - from
		var middle := from + long / 2
		var w: float = WIDE[i][2]
		if of == "box":
			for side: float in [-1.0, 1.0]:
				for k in 3: # planks
					all.append([Vector3(0.07, RIM / 3 - 0.012, long), Vector3(side * w / 2, (k + 0.5) * RIM / 3, middle), WOOD[(i + k) % 4]])
				all.append([Vector3(0.1, 0.05, long + 0.01), Vector3(side * w / 2, RIM - 0.02, middle), "8a6a2c"])
				if i > 0: # where one is wider than the next
					var before: float = WIDE[i - 1][2]
					all.append([Vector3(absf(w - before) / 2 + 0.07, RIM - 0.02, 0.05), Vector3(side * (w + before) / 4, RIM / 2, from), WOOD[(i + 2) % 4]])
				if i in [1, 4]: # iron round the coffin
					all.append([Vector3(0.05, RIM - 0.06, 0.11), Vector3(side * (w / 2 + 0.045), RIM / 2, middle), "1c1a1c"])
		else:
			all.append([Vector3(w + 0.1, 0.09, long), Vector3(-0.56, 0.045, middle), WOOD[i % 4]])
			all.append([Vector3(w - 0.12, 0.05, long - 0.02), Vector3(-0.56, -0.015, middle), ["4a0a14", "3a0810"][i % 2]]) # cushions
			all.append([Vector3(w * 0.6, 0.04, long * 0.6), Vector3(-0.56, -0.05, middle), "5c0e1a"])
			if i in [1, 4]:
				all.append([Vector3(w + 0.14, 0.05, 0.11), Vector3(-0.56, 0.085, middle), "1c1a1c"])
	if of == "box":
		for end: int in [0, WIDE.size() - 1]:
			all.append([Vector3(WIDE[end][2], RIM - 0.02, 0.07), Vector3(0, RIM / 2, WIDE[end][0] if end == 0 else WIDE[end][1]), WOOD[1]])
			all.append([Vector3(WIDE[end][2] + 0.08, 0.05, 0.1), Vector3(0, RIM - 0.02, WIDE[end][0] if end == 0 else WIDE[end][1]), "8a6a2c"])
	else:
		all.append([Vector3(0.13, 0.05, 1.5), Vector3(-0.56, 0.11, 0.0), "b08a3a"]) # a cross
		all.append([Vector3(0.62, 0.05, 0.13), Vector3(-0.56, 0.11, -0.4), "b08a3a"])
	return all

static func mesh(of: String) -> Mesh:
	if of not in made:
		if of in ["box", "lid"]:
			made[of] = Shell.leaf_mesh(boxes(of))
		else: # the opening, or what shines out of the coffin while the lid is still on
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for w: Array in WIDE:
				var out: float = w[2] / 2 - 0.03
				for k: int in [0, 1, 2, 0, 2, 3]:
					tool.set_normal(Vector3.UP)
					tool.add_vertex(Vector3([-out, out, out, -out][k], 0, [w[0], w[0], w[1], w[1]][k]))
			made[of] = tool.commit()
	return made[of]

# The whole coffin at full size, lid and all: [the whole, the lid, the opening]
static func whole() -> Array:
	var root := Node3D.new()
	var parts := []
	for of: String in ["box", "lid", "mouth"]:
		var m := Arena.shown(mesh(of), Arena.coat if of != "mouth" else abyss(), {box = Vector3.ZERO, lid = Vector3(0.56, RIM, 0), mouth = Vector3(0, RIM - 0.13, 0)}[of])
		if of == "mouth":
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
		parts.append(m)
	return [root, parts[1], parts[2]]

# As the coffin is in the player's hand.
static func model() -> Node3D:
	var root := Node3D.new()
	var small: Node3D = whole()[0]
	small.scale = Vector3.ONE * 0.14
	small.position.y = -0.05
	root.add_child(small)
	for side: float in [-1.0, 1.0]: # something shines out of the crack
		root.add_child(Arena.mesh_box(Vector3(0.012, 0.016, 0.24), Arena.glow(Color("b06bff"), 3), Vector3(side * 0.07, 0.042, -0.02)))
	return root

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES # until the coffin is down

func _ready() -> void:
	add_to_group("drones")
	look = model()
	add_child(look)
	var all := whole()
	coffin = all[0]
	lid = all[1]
	seam = Arena.shown(mesh("mouth"), Arena.glow(Color("c080ff"), 3))
	seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seam.position.y = RIM + 0.012
	seam.scale = Vector3(1.09, 1, 1.03)
	coffin.add_child(seam)
	coffin.hide()
	add_child(coffin)
	for color: String in ["d8581a", "5a18c8"]:
		var ring := MultiMeshInstance3D.new()
		ring.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), BITS / 2)
		ring.material_override = Arena.glow(Color(color), 1.1)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.hide()
		rings.append(ring)
		add_child(ring)
	for i in BITS:
		dust.append([randf(), randf() * TAU, randf_range(0.7, 1.4), randf()])
	glow.light_color = Color("a050ff")
	glow.omni_range = 11
	glow.light_energy = 0
	glow.position.y = RIM + 0.6
	add_child(glow)
	if from_friend:
		open()

func _exit_tree() -> void:
	Arena.rid(hum)

func mouth() -> Vector3:
	return position + Vector3.UP * RIM

func over_pit() -> Vector3:
	return position + Vector3.UP * (RIM + 0.55)

func _physics_process(delta: float) -> void:
	if t < 0:
		fly(delta)
		return
	var before := t
	t += delta
	left = clampf(OPENS + lasts - t, 0, lasts)
	for k in 3: # something wants out
		if before < 0.38 + k * 0.14 and t >= 0.38 + k * 0.14:
			swing = -[3.0, 3.8, 5.0][k]
			if not from_friend: # the others are told
				arena.play_for_all("let_out", mouth(), 1.18 - k * 0.14, k * 1.5)
			arena.player.rattle(0.15 + k * 0.08)
	if t < OPENS:
		return
	if once("opens"):
		fling_open()
	carry(delta)
	if t < OPENS + lasts:
		if not from_friend:
			drag(delta)
		if is_instance_valid(hum):
			hum.pitch_scale = 0.9 + 0.32 * pow(t / (OPENS + lasts), 3)
		tug(delta)
	elif once("shuts"):
		arena.hush(hum)
		hum = null
		swing = 14.0
	elif t > OPENS + lasts + SHUTS:
		give_back()

func once(what: String) -> bool:
	if what in done:
		return false
	done[what] = true
	return true

func fly(delta: float) -> void:
	flown += delta
	velocity += arena.lean.down * 16 * delta
	look.rotation += Vector3(7, 3, 0) * delta
	look.scale = Vector3.ONE * lerpf(1.0, 2.6, smoothstep(0.05, 0.6, flown))
	var to := position + velocity * delta
	var hit: Dictionary = arena.ray(position, to, Arena.SOLID | Arena.ENEMY | Arena.ROOF)
	if hit and hit.normal.y < 0.5 and not hit.collider.has_method("hurt") and flown < 2: # off the wall
		position = hit.position + hit.normal * 0.12
		velocity = velocity.bounce(hit.normal) * 0.35
		arena.play("casket_skip", position)
	elif hit or flown > 3:
		var here: Vector3 = hit.position if hit else position
		var under: Dictionary = arena.ray(here + Vector3.UP * 0.3, here + Vector3.DOWN * 8, Arena.SOLID) # the coffin may have met an enemy's head
		position = under.position if under else here
		rotation = Vector3(0, atan2(-velocity.z, velocity.x) if Vector2(velocity.x, velocity.z).length() > 0.5 else randf() * TAU, 0) # flat, and the lid opens away from the player, so the player looks into the coffin
		var cell: Vector2i = arena.cell_of(position)
		if not from_friend and arena.map.get(cell) == "c" and absf(position.y - Arena.floor_y(arena.wave) - Arena.CRATE_H) < 0.1: # the coffin goes through a crate, or the coffin would hang there once the crate is gone
			arena.smash(cell, Vector3.UP)
			position.y -= Arena.CRATE_H
		if not from_friend and arena.coop:
			arena.coop.net.tell("pit", [position, rotation.y, deep])
		open()
	else:
		position = to

# The coffin is down, and as big as a real coffin.
func open() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF # from now on `_process` shakes the coffin
	t = 0.0
	look.hide()
	coffin.show()
	coffin.scale = Vector3.ONE * 0.36
	arena.play("plant_pit", position)
	arena.player.rattle(clampf(1.0 - arena.player.position.distance_to(position) / 16, 0.2, 0.8))
	arena.only_here(func() -> void: # every machine makes separate dust and cracks
		Wreck.dust(arena, position + Vector3.UP * 0.1, 1.2)
		Wreck.cracks(arena, position + Vector3.UP * 0.01, 1.7, 7))

func fling_open() -> void:
	seam.hide()
	swing = -17.0
	for ring in rings:
		ring.show()
	arena.play("uncork", mouth())
	hum = arena.sounds.play_on("vortex", mouth())
	arena.player.rattle(0.6)
	arena.only_here(func() -> void:
		for color: String in ["b06bff", "ff8a2a"]:
			var b = arena.burst(mouth(), Color(color), 40, 0.09)
			b.direction = Vector3.UP
			b.spread = 24
			b.slowest = 3
			b.fastest = 13
			b.shine = 2.4
			b.life = 0.7)
	if arena.shell and not from_friend:
		arena.shell.shock(position + Vector3.UP * 1.7, 4.5)
		arena.shell.open_roof(position + Vector3.UP * 1.7, 1.5)

# How far the coffin reaches by now: first the enemies next to the coffin, then everybody.
func reach() -> float:
	return lerpf(3.0, PULL * (LONGER.reach if deep else 1.0), smoothstep(0, lasts * 0.5, t - OPENS))

func drag(delta: float) -> void:
	next_bite -= delta
	var bites := next_bite <= 0
	if bites:
		next_bite = 0.4
	var hole := over_pit()
	for e in arena.near(position, EATS + 0.7, "collectors"):
		e.falls_in(position)
	for e in arena.near(position + Vector3.UP * 0.4, reach()):
		if arena.player.holds.keeps(e):
			continue
		if e.boss or e.slams: # too big for the hole, but the enemy loses some flesh
			if bites:
				e.hurt(int(90 * sqrt(arena.Enemy.toughness(arena.wave))))
				if e.health > 0 and not e.boss:
					e.stagger((position - e.position) * Vector3(1, 0, 1), 5)
			continue
		var from: Vector3 = e.parts[0].position if e.parts else e.position + Vector3.UP
		if from.distance_to(hole) < EATS or e.kind in ["leech", "crow"]:
			if from.distance_to(hole) < EATS * 1.6:
				swallow(e)
			elif e.kind in ["leech", "crow"]:
				e.position = e.position.move_toward(hole, delta * 11)
			continue
		var id: int = e.get_instance_id()
		if not e.parts or id not in since:
			since[id] = t
			e.grab(from)
			arena.play_for_all("pulled_under", from, e.throat)
		# Off the floor, along the floor, faster and faster, and over the edge.
		var way := hole - from
		var flat := Vector2(way.x, way.z).length()
		var pace := lerpf(0.5, 2.6, smoothstep(0, 1.1, t - since[id]))
		if flat > 2.0:
			way.y = position.y + (0.45 if not arena.ray(from, from + (way * Vector3(1, 0, 1)).normalized() * 1.6, Arena.WORLD) else 1.9) - from.y # or over what's in the enemy's way
		if flat < 3.0: # the crowd in front of the hole doesn't push each other away
			e.parts[0].collision_mask = Arena.SOLID | Arena.ROOF
		e.held = 0.7
		e.held_at = from + way.limit_length(pace)
		e.orbit = e.orbit.limit_length(0.15)
	for b in arena.get_tree().get_nodes_in_group("bodies"):
		if b.rising > 0 or b.is_queued_for_deletion() or not b.parts:
			continue
		for part: RigidBody3D in b.parts:
			var off: Vector3 = hole - part.position
			if off.length() < reach():
				part.freeze = false
				part.sleeping = false
				part.linear_velocity = part.linear_velocity.lerp(off.normalized() * 11, 0.09)
		if b.parts[0].position.distance_to(hole) < EATS:
			gulp(b.parts[0].position)
			sink(b)
			b.queue_free()
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		var off: Vector3 = hole - g.position
		if off.length() < EATS * 0.7:
			g.remove_from_group("gibs")
			g.queue_free()
		elif off.length() < reach():
			g.sleeping = false
			g.linear_velocity = g.linear_velocity.lerp(off.normalized() * 13 + off.cross(Vector3.UP).normalized() * 4, 0.12)
	next_crate -= delta
	if next_crate <= 0:
		next_crate = 0.35
		var here: Vector2i = arena.cell_of(position)
		for x in range(-2, 3):
			for y in range(-2, 3):
				if arena.map.get(here + Vector2i(x, y)) == "c":
					arena.smash(here + Vector2i(x, y), Vector3(-x, 1.5, -y).normalized())
					return

func swallow(e: Node3D) -> void:
	eaten += 1
	gulp(e.position + Vector3.UP)
	sink(e)
	e.sliced = true # nothing of the enemy is left to burst
	arena.slay(e) # also a parasite still coming out of a host, or the parasite would count as alive for ever
	Arena.rid(e)

# What the player sees of the enemy going down: a copy, because the enemy is dead already.
func sink(e: Node3D) -> void:
	var middle := over_pit()
	var husk := Node3D.new()
	add_child(husk)
	husk.global_transform = Transform3D(Basis(), e.parts[0].position if e.parts else e.position + Vector3.UP)
	for piece: Variant in e.pieces:
		if piece is not Dictionary or piece.has("gone") or not is_instance_valid(piece.mesh) or piece.mesh is not MeshInstance3D or not piece.mesh.is_inside_tree() or not piece.mesh.is_visible_in_tree():
			continue
		var m := Arena.shown(piece.mesh.mesh, piece.mesh.material_override)
		husk.add_child(m)
		m.global_transform = piece.mesh.global_transform
	var axis := (middle - husk.global_position).cross(Vector3.UP)
	going.append([husk, husk.global_position, 0.0, axis.normalized() if axis.length() > 0.05 else Vector3.RIGHT])

func carry(delta: float) -> void:
	for g: Array in going:
		g[2] += delta
		var u: float = clampf(g[2] / FALLS, 0, 1)
		var top := over_pit() + Vector3.UP * 0.25
		var end := position + Vector3.DOWN * 1.1
		g[0].global_position = g[1].lerp(top, u * 2).lerp(top.lerp(end, u), u)
		g[0].global_basis = Basis(g[3], -PI * 0.85 * smoothstep(0, 0.8, u)).scaled(Vector3.ONE * lerpf(1.0, 0.42, smoothstep(0.1, 0.8, u))) # head first, and small enough for the hole
		if u >= 1:
			g[0].queue_free()
	going = going.filter(func(g: Array) -> bool: return g[2] < FALLS)

func gulp(at: Vector3) -> void:
	arena.spray(at, (mouth() - at).normalized(), 1.6)
	arena.play("swallow_pit", at, randf_range(0.79, 1.16))

# The coffin pulls at the player, too: the player can get away, but not standing still.
func tug(delta: float) -> void:
	var me = arena.player
	var off: Vector3 = position - me.position
	var far := off.length()
	if far > YOU or me.suit or me.down:
		return
	var much := 1 - far / YOU
	me.velocity += (off * Vector3(1, 0, 1)).normalized() * much * 30 * delta
	me.neck.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * much * 0.5
	me.rattle(much * 0.6)
	if far < 1.5 and me.safe <= 0:
		me.hurt(18, position)

# The coffin couldn't hold the dead: planks, bones and blood, and a push that throws everybody.
func give_back() -> void:
	arena.play("pit_burst", position)
	arena.only_here(burst_open)
	if not from_friend:
		arena.blast(mouth(), BANG.reach, int(BANG.damage * arena.Enemy.toughness(arena.wave)), false)
		if eaten:
			arena.hud.announce("SWALLOWED %d" % eaten)
			if Nails.has("spines"):
				spits(arena, mouth() + Vector3.UP * 0.5, mini(eaten * BONES.each, BONES.most))
	queue_free()

# The bones of the dead fly out on all sides, first at the enemies who are still there, and go through two enemies each.
static func spits(where: Node3D, from: Vector3, many: int) -> void:
	var left_over: Array = where.near(from, BONES.far).filter(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0 and not where.player.holds.keeps(e))
	var hurts := int(BONES.hurts * sqrt(where.Enemy.toughness(where.wave)))
	where.play_for_all("shrapnel", from)
	for k in many:
		var to := Vector3.FORWARD.rotated(Vector3.UP, k * 2.4) + Vector3.UP * randf_range(-0.02, 0.3)
		if k < left_over.size() * 3:
			to = left_over[k % left_over.size()].middle() + Vector3(randfn(0, 0.15), randfn(0, 0.3), randfn(0, 0.15)) - from
		var way := to.normalized()
		where.player.soon(0.012 * k, func() -> void: # a fan, not a flash
			var shot: Dictionary = where.player.shots.trace(way, 1, from, BONES.far)
			for hit: Dictionary in shot.hits:
				where.player.shots.deal(hit, {damage = hurts}, way, hurts)
			flies(where, from, shot.end - way * 0.3, k))

# A thigh bone, end over end, that stays where the bone ends. No glow: the bone is a bone, and not a shot.
static func flies(where: Node3D, from: Vector3, to: Vector3, k: int) -> void:
	var paint := Arena.matte(Color(["efe4c4", "d8cdb0", "c8402c"][k % 3]))
	var bone := Node3D.new()
	var size := Vector3(0.1, 0.1, randf_range(0.5, 0.75))
	bone.add_child(Arena.mesh_box(size, paint))
	for end: float in [-0.5, 0.5]:
		bone.add_child(Arena.mesh_box(Vector3(0.2, 0.13, 0.12), paint, Vector3(0, 0, end * size.z)))
	where.game.add_child(bone)
	bone.global_position = from
	bone.look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.97 else Vector3.RIGHT)
	var lies := bone.global_basis
	var takes := maxf(from.distance_to(to) / BONES.fast, 0.02)
	var way := bone.create_tween()
	way.tween_method(func(u: float) -> void:
		bone.global_transform = Transform3D(lies * Basis(Vector3.RIGHT, u * takes * 30), from.lerp(to, u))
		if Engine.get_process_frames() % 2 == 0:
			where.burst(bone.global_position, Color("7a1410"), 2, 0.07), 0.0, 1.0, takes)
	way.tween_callback(func() -> void:
		where.gib_body(Arena.mesh_box(size, paint), bone.global_transform, AABB(-size / 2, size), (from - to).normalized() * randf_range(1, 4) + Vector3.UP * 2, paint)
		bone.queue_free())

func burst_open() -> void:
	arena.breaks.show_blast(mouth(), 3.2, "")
	var top := MeshInstance3D.new()
	top.mesh = mesh("lid")
	arena.gib_body(top, lid.global_transform.orthonormalized(), top.mesh.get_aabb().grow(-0.03), Vector3(randfn(0, 1.5), 9, randfn(0, 1.5)), Arena.coat)
	for k in 8:
		var w: Array = WIDE[k % WIDE.size()]
		var side := -1.0 if k % 2 else 1.0
		var size := Vector3(0.07, randf_range(0.18, 0.42), (w[1] - w[0]) * randf_range(1.0, 1.7))
		var at := coffin.global_transform.orthonormalized() * Transform3D(Basis(), Vector3(side * w[2] / 2, 0.4, (w[0] + w[1]) / 2))
		var paint := Arena.matte(Color(WOOD[k % 4]))
		arena.gib_body(Arena.mesh_box(size, paint), at, AABB(-size / 2, size), at.basis.x * side * randf_range(4, 9) + Vector3.UP * randf_range(2, 6), paint)
	for k in clampi(eaten * 2 if not from_friend else 6, 0, 12): # what's left of the swallowed enemies
		var size := Vector3(0.075, 0.075, randf_range(0.2, 0.42))
		var paint := Arena.matte(Color(["c9bd9a", "a89a78", "8a1a14"][k % 3]))
		arena.gib_body(Arena.mesh_box(size, paint), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * 6), mouth()), AABB(-size / 2, size), Vector3(randfn(0, 3), randf_range(4, 9), randfn(0, 3)), paint)
	for k in 3 if eaten or from_friend else 0:
		arena.spray(mouth() + Vector3.UP * 0.3 * k, (Vector3.UP + Vector3(randfn(0, 0.3), 0, randfn(0, 0.3))).normalized(), 2.6)

func swept(_way: Vector3) -> void:
	pass

func _process(delta: float) -> void:
	if t < 0:
		return
	var rest := OPENS + lasts - t
	# The box: the box slams down, jumps with every knock, and in the end the box swells.
	var u := clampf(t / GROWS, 0, 1)
	var size := lerpf(0.36, 1.0, u) * (1 + 0.16 * sin(u * PI))
	var swells := smoothstep(0.2, SHUTS, -rest)
	coffin.scale = Vector3.ONE * (size + swells * 0.14)
	var shakes := 0.012 * float(rest > 0) + 0.05 * swells + 0.02 * float(t > 0.36 and t < OPENS)
	coffin.position = Vector3(randfn(0, 1), absf(randfn(0, 1)), randfn(0, 1)) * shakes
	coffin.rotation = Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1)) * shakes * 0.5
	# The lid: a heavy lid, on a hinge.
	var wants := -1.95 if t >= OPENS and rest > 0 else 0.0
	swing += ((wants - angle) * (60.0 if wants else 90.0) - swing * (7.0 if wants else 3.0)) * delta
	angle += swing * delta
	if angle > 0: # shut
		angle = 0
		if rest < 0 and once("slams"):
			arena.play("snap_shut", mouth())
			arena.player.rattle(0.5)
		swing *= -0.3 if absf(swing) > 0.6 else 0.0
	lid.rotation.z = angle
	seam.visible = t > 0.3 and t < OPENS or rest < 0
	var open_by := smoothstep(OPENS, OPENS + 0.3, t) * smoothstep(-0.15, 0.1, rest)
	glow.light_energy = (5 * open_by + 2.5 * float(seam.visible) * absf(sin(t * 27)) + 5 * swells) * (0.8 + 0.2 * sin(t * 23))
	abyss().set_shader_parameter("hungry", 1.0)
	for i in BITS:
		var d: Array = dust[i]
		d[0] -= delta * d[2] * (0.45 + 0.7 * (1 - d[0]))
		if d[0] <= 0 and rest > 0.3:
			d[0] = 1.0
		d[1] += delta * d[2] * (1.4 if i % 2 else 5.0) / (0.3 + d[0])
		var near_pit: float = 1 - d[0]
		var out: float
		var high: float
		if i % 2 == 0: # along the floor, up over the edge and in
			out = 0.2 + pow(d[0], 1.2) * (5.0 if not deep else 8.0)
			high = 0.08 + d[3] * 0.25 + (RIM + 0.45) * smoothstep(0.6, 0.85, near_pit) - 0.8 * smoothstep(0.88, 1.0, near_pit)
		else: # out of the air, down a funnel
			out = 0.12 + d[0] * d[0] * 1.5
			high = RIM - 0.2 + d[0] * (2.0 + d[3])
		var big: float = (0.05 + 0.05 * d[0] if i % 2 == 0 else 0.035 + 0.02 * d[0]) * open_by * float(d[0] > 0)
		var spot := Vector3(cos(d[1]) * out, high, sin(d[1]) * out * 1.15)
		rings[i % 2].multimesh.set_instance_transform(i / 2, Transform3D(Basis(Vector3.UP, -d[1] + (0.0 if i % 2 else PI / 2)).scaled_local(Vector3(big * 0.6, big * (0.6 if i % 2 == 0 else 3.0 + 3 * near_pit), big * (2.2 + 3 * near_pit if i % 2 == 0 else 0.8))), spot))
