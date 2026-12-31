extends Node3D
# The mirror balls over the dance floor of THE NIGHTCLUB. A ball hangs from a small motor and turns, three lamps at the ceiling shine on the ball, and each tile throws a square of light
# through the room. One lamp in the ball that never moves lights the room, so no shadow is drawn anew while the ball turns: the shader works out for each spot which tile throws light there
# (disco.gdshaderinc, asked by light() in paint.gd). A tide, a power cut and a KABOOM put the lamps out, and the ball runs down. The shell of each nightclub has one such node (shell.gd).

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const RINGS := 24 # of tiles, and how many in the widest ring. The same numbers stand in disco.gdshaderinc
const ROUND := 48
const LAMPS: Array[Vector3] = [Vector3(0.7593, 0.5893, 0.2763), Vector3(-0.6189, 0.5893, 0.5194), Vector3(-0.1403, 0.5893, -0.7957)] # which way each lamp is, from the ball
const HUES := ["ff4ad0", "3ae0ff", "ffd24a"]
const OFF := 1.05 # metres from the middle of the ball to a lamp, so that the lamps hang on the same piece of ceiling
const WIDE := 0.32 # from the middle of the ball to a tile
const LOW := 0.76 # from the ceiling to the middle of the ball
const MOST := 3 # balls on a floor
const APART := 8 # cells between two balls
const REACH := 14.0 # metres that the light goes
const BRIGHT := 0.35 # of that lamp. The squares are many times brighter (paint.gd)
const TURNS := 0.2 # how far a ball turns in a second: a real ball goes round two times a minute
const HOLDS := 8 # hits until a ball comes down
const HURTS := 90 # the enemy a ball falls on

static var whole: ArrayMesh
static var shot_up: ArrayMesh # after some hits
static var shards: Array[ArrayMesh] = [] # what the ball breaks into
static var rays: ArrayMesh
static var silver: Arena.Paint
static var haze: Shader

# Light in the haze: a thin ribbon from some of the tiles to where the tile's square lands, and a wide one from each lamp to the ball. The points move with the ball, and only here.
const HAZE := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/disco.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float which = 0.0;
varying float strong;
varying vec3 hue;
void vertex() {
	int lamp = int(UV2.x);
	float turned = mirrors[int(which)].w;
	vec3 faces = vec3(NORMAL.x * cos(turned) + NORMAL.z * sin(turned), NORMAL.y, NORMAL.z * cos(turned) - NORMAL.x * sin(turned));
	float shines = dot(faces, LAMPS[lamp]);
	vec3 way = 2.0 * shines * faces - LAMPS[lamp];
	vec3 from = faces * 0.3, to = way * 5.5;
	vec2 wide = vec2(0.02, 0.075);
	strong = 0.16 * smoothstep(0.1, 0.4, shines) * (1.0 - UV.y);
	if (UV2.y > 0.5) { // from the lamp to the ball
		from = LAMPS[lamp] * 1.0;
		to = LAMPS[lamp] * 0.25;
		wide = vec2(0.05, 0.27);
		strong = 0.34 * (1.0 - 0.55 * UV.y);
	}
	VERTEX = mix(from, to, UV.y);
	vec3 aside = cross(to - from, CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += aside / max(length(aside), 0.001) * UV.x * mix(wide.x, wide.y, UV.y) * step(0.001, strong + UV.y);
	hue = HUES[lamp];
}
void fragment() {
	float middle = 1.0 - abs(UV.x);
	ALBEDO = hue * strong * middle * middle;
}
"""

var arena: Node3D
var shell: Node3D
var balls: Array[Dictionary] = [] # {cell, at, ball, light, lenses, rays, turned, spin: how much of the full speed, lit, since: seconds since the power came or went, on, hits, falls, speed, lamp, i}
var cells := {} # where a ball hung when the floor was built
var clock := 0.0
var here := false # the player is on this floor

# --- Where ---

# Over the widest open places, one to three, and the same places for every friend.
static func spots(tower: int, number: int) -> Array[Vector2i]:
	var map := Floors.generate(tower, number)
	var covered := Floors.covered(tower, number)
	var area := Floors.area(tower, number)
	var room := {} # cell: how many cells to the nearest wall, door or gap in the ceiling
	for back: bool in [false, true]: # once down and once up again
		for j in area.size.y:
			for i in area.size.x:
				var at := area.position + (Vector2i(area.size.x - 1 - i, area.size.y - 1 - j) if back else Vector2i(i, j))
				if map[at] in "# D" or at not in covered:
					continue
				var least: int = room.get(at, 99)
				for way: Vector2i in [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]:
					least = mini(least, room.get(at - way if back else at + way, 0) + 1)
				room[at] = least
	var good := room.keys().filter(func(at: Vector2i) -> bool: return map[at] in ".S")
	var worth := {}
	for at: Vector2i in good:
		worth[at] = room[at] * 10 + room.get(at + Vector2i.LEFT, 0) + room.get(at + Vector2i.RIGHT, 0) + room.get(at + Vector2i.UP, 0) + room.get(at + Vector2i.DOWN, 0) + absi(hash([tower, number, at])) % 100 * 0.01
	good.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return worth[a] > worth[b])
	var out: Array[Vector2i] = []
	for at: Vector2i in good:
		if out.size() < MOST and (not out or room[at] > 1 and out.all(func(o: Vector2i) -> bool: return o.distance_to(at) >= APART)):
			out.append(at)
	return out

# --- What a ball is made of ---

# What hangs in the haze, on the walls and in the air is drawn once before the first picture (warmup.gd).
static func sample() -> Node3D:
	make()
	var all := Node3D.new()
	for mesh: Mesh in [whole, rays]:
		var m := Arena.shown(mesh, silver if mesh == whole else thin(0))
		all.add_child(m)
	return all

static func make() -> void:
	if whole:
		return
	silver = Arena.plain()
	silver.metallic = 1.0
	silver.roughness = 0.06
	whole = tiles(1.0)
	shot_up = tiles(0.62)
	for k in 8:
		shards.append(tiles(0.8, k))
	rays = ribbons()

static func thin(which: int) -> ShaderMaterial:
	return Arena.shaded(HAZE, {which = float(which)})

# Calls back for each tile: which way the tile faces, half the tile's width and height, and the tile's number, as in the shader.
static func each_tile(what: Callable) -> void:
	for ring in RINGS:
		var tilt := ((ring + 0.5) / RINGS - 0.5) * PI
		var many := maxi(floori(cos(tilt) * ROUND + 0.5), 3)
		for k in many:
			var turn := (k + 0.5) * TAU / many
			what.call(Vector3(cos(turn) * cos(tilt), sin(tilt), sin(turn) * cos(tilt)), Vector2(cos(tilt) * PI / many, PI / 2 / RINGS) * WIDE * 0.88, (ring * 73 + k * 151 + ring * k * 13) % 97)

# left: how many of the tiles are still there. part: only one of eight pieces, or all.
static func tiles(left: float, part := -1) -> ArrayMesh:
	var points := PackedVector3Array()
	var faces := PackedVector3Array()
	var paints := PackedColorArray()
	var order := PackedInt32Array()
	var dice := Arena.seeded(11)
	var is_in := func(out: Vector3) -> bool: return part < 0 or part == int(out.x > 0) + 2 * int(out.y > 0) + 4 * int(out.z > 0)
	each_tile(func(out: Vector3, half: Vector2, id: int) -> void:
		var crooked := Vector2(dice.randfn(0, 0.035), dice.randfn(0, 0.035)) # glued on by hand
		var kept := dice.randf() < left
		var shade := dice.randf_range(0.72, 0.97)
		if id < 9 or not kept or not is_in.call(out): # the first nine tiles have fallen off
			return
		var across := Vector3(-out.z, 0, out.x).normalized()
		var up := out.cross(across) * -1
		var n := (out + across * crooked.x + up * crooked.y).normalized()
		across = (across - n * across.dot(n)).normalized() * half.x
		up = (up - n * up.dot(n)).normalized() * half.y
		var paint := Color(shade, shade, minf(shade * 1.04, 1))
		var bloody := out.distance_to(Vector3(0.62, -0.55, 0.56)) + 0.25 * sin(id * 1.7)
		if bloody < 0.42: # dried on, and nobody will ever clean the ball
			paint = Color(0.34, 0.02, 0.015) * (0.7 + shade * 0.5)
		elif id < 24: # blind
			paint = paint.darkened(0.6)
		var first := points.size()
		for c: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
			points.append(out * WIDE + across * c.x + up * c.y)
			faces.append(n)
			paints.append(paint)
		order.append_array([first, first + 1, first + 2])
		if id < 9 or id > 15: # a broken tile has lost a corner
			order.append_array([first, first + 2, first + 3]))
	for ring in 16: # the dark ball that the tiles are glued to
		for k in 24:
			var corner := func(i: int, j: int) -> Vector3: return Vector3(cos(TAU * j / 24) * sin(PI * i / 16), -cos(PI * i / 16), sin(TAU * j / 24) * sin(PI * i / 16))
			var middle: Vector3 = (corner.call(ring, k) + corner.call(ring + 1, k + 1)).normalized()
			if not is_in.call(middle):
				continue
			var first := points.size()
			for c: Vector3 in [corner.call(ring + 1, k + 1), corner.call(ring + 1, k), corner.call(ring, k), corner.call(ring, k + 1)]:
				points.append(c * (WIDE - 0.007))
				faces.append(c)
				paints.append(Color(0.035, 0.03, 0.045))
			order.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
			if part >= 0: # and the inside of a piece
				order.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	return built(points, faces, paints, order)

static func ribbons() -> ArrayMesh:
	var points := PackedVector3Array()
	var faces := PackedVector3Array()
	var along := PackedVector2Array()
	var lamps := PackedVector2Array()
	var order := PackedInt32Array()
	var put := func(out: Vector3, lamp: int, wide: float) -> void:
		var first := points.size()
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(out * WIDE)
			faces.append(out)
			along.append(c)
			lamps.append(Vector2(lamp, wide))
		order.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	each_tile(func(out: Vector3, _half: Vector2, id: int) -> void:
		if id % 7 == 3:
			for lamp in 3:
				put.call(out, lamp, 0.0))
	for lamp in 3:
		put.call(Vector3.UP, lamp, 1.0)
	return built(points, faces, PackedColorArray(), order, along, lamps)

static func built(points: PackedVector3Array, faces: PackedVector3Array, paints: PackedColorArray, order: PackedInt32Array, along := PackedVector2Array(), lamps := PackedVector2Array()) -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_NORMAL] = faces
	all[Mesh.ARRAY_INDEX] = order
	if paints:
		all[Mesh.ARRAY_COLOR] = paints
	if along:
		all[Mesh.ARRAY_TEX_UV] = along
		all[Mesh.ARRAY_TEX_UV2] = lamps
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return out

# --- Hanging ---

func setup(from: Node3D) -> void:
	shell = from
	arena = from.arena
	name = "disco"
	make()
	clock = fmod(Time.get_unix_time_from_system(), 3600.0) if arena.coop else 0.0 # so the balls of all friends turn alike
	for at: Vector2i in spots(arena.tower_seed, shell.number):
		if at in shell.covered:
			hang(at)

func hang(cell: Vector2i) -> void:
	var root: Node3D = shell.get_parent()
	var up := Vector3.UP * Arena.WALL_H
	var at: Vector3 = arena.cell_center(cell.x, cell.y) + up + Vector3.DOWN * LOW
	var under := at + Vector3.UP * LOW
	var parts := [[Transform3D(Basis(), under + Vector3.DOWN * 0.07), Vector3(0.3, 0.17, 0.24), arena.slate], [Transform3D(Basis(), under + Vector3.DOWN * 0.17), Vector3(0.12, 0.08, 0.12), Arena.matte(Color("5a5678"))],
		[Transform3D(Basis(), at + Vector3.UP * (LOW + WIDE - 0.16) / 2), Vector3(0.026, LOW - WIDE - 0.1, 0.026), Arena.matte(Color("5a5678"))]]
	var lenses: Array[MeshInstance3D] = []
	for k in LAMPS.size():
		var turned := Basis.looking_at(-LAMPS[k])
		var lamp := at + LAMPS[k] * OFF
		parts.append([Transform3D(turned, lamp + LAMPS[k] * 0.09), Vector3(0.15, 0.15, 0.2), arena.slate])
		parts.append([Transform3D(Basis(), lamp + LAMPS[k] * 0.11 + Vector3.UP * 0.06), Vector3(0.05, 0.14, 0.05), arena.slate])
		var lens := Arena.mesh_box(Vector3(0.11, 0.11, 0.03), arena.slate, lamp - LAMPS[k] * 0.015)
		lens.basis = turned
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lens)
		lenses.append(lens)
	Arena.batch(root, parts)
	shell.get_or_add_panels(root, cell).append_array(parts) # and all of that comes down with the piece of ceiling
	var ball := Arena.shown(whole, silver.duplicate())
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # what turns all the time throws no shadow (notes/light.md)
	ball.position = at
	root.add_child(ball)
	var air := Arena.shown(rays, thin(balls.size()))
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air.custom_aabb = AABB(-Vector3.ONE * 5.6, Vector3.ONE * 11.2)
	air.position = at
	air.visible = false
	root.add_child(air)
	var light := Arena.lamp_of(Color("fff4fa"), REACH, BRIGHT, at)
	light.omni_attenuation = 0.25
	light.light_specular = 8.0 + balls.size() # by this number the shader knows a mirror ball, and which of the balls
	light.light_volumetric_fog_energy = 0.0 # the haze would know nothing of the squares
	light.shadow_caster_mask = 0xFFFFFFFF & ~Arena.SEEN # only what stands still. With enemies all six sides were drawn anew in every frame: 1,600 draw calls instead of 320
	light.visible = false
	root.add_child(light)
	cells[cell] = true
	balls.append({cell = cell, at = at, ball = ball, light = light, lenses = lenses, rays = air, parts = parts, turned = 0.0, spin = 1.0, lit = false, since = 9.0, on = not arena.unlit, unlit = arena.unlit, hits = 0, falls = false, speed = 0.0, lamp = {}, i = balls.size()})

# No lamp of the shell and no neon tube hangs there.
func is_near(at: Vector2i) -> bool:
	return balls.any(func(b: Dictionary) -> bool: return maxi(absi(b.cell.x - at.x), absi(b.cell.y - at.y)) < 2)

# --- Turning ---

# An old motor: the ball drags, and catches up.
static func turned_by(secs: float) -> float:
	return TURNS * (secs + 0.35 * sin(secs * 0.9) + 0.1 * sin(secs * 3.7))

func _process(delta: float) -> void:
	for b in balls:
		if b.falls and is_instance_valid(b.ball):
			drops(b, delta)
	if arena.level != shell.get_parent():
		if here:
			here = false
			for b in balls:
				if is_instance_valid(b.ball):
					arena.hush(b.ball.get_node_or_null("motor_mirror_drive"))
				shines(b, false)
		return
	if not here:
		here = true
		for b in balls:
			b.since = 0.0 # the lamps come on when the player comes
			b.turned = turned_by(clock)
	clock += delta
	var by := turned_by(clock) - turned_by(clock - delta)
	var all := Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO)
	for b in balls:
		if not is_instance_valid(b.ball):
			continue
		var on := has_power(b)
		if on != b.on:
			if not b.falls and not arena.over:
				arena.play("mirror_lit" if on else "mirror_dark", b.ball.global_position)
			b.on = on
			b.since = 0.0
		b.since += delta
		b.spin = move_toward(b.spin, float(on), delta * (0.4 if on else 0.16))
		if not b.falls and not arena.over and b.spin > 0.04:
			arena.sounds.engine(b.ball, "mirror_drive", 0.36 + 0.66 * b.spin + 0.019 * sin(3 * b.turned), linear_to_db(b.spin) - arena.danger.hush_db)
		else:
			arena.hush(b.ball.get_node_or_null("motor_mirror_drive"))
		b.turned = fposmod(b.turned + by * b.spin, TAU)
		b.ball.rotation.y = b.turned
		shines(b, on if b.since > 0.5 else sin(b.since * 61 + b.i) > (0.1 if on else -0.2))
		var at: Vector3 = b.ball.global_position
		all[b.i] = Vector4(at.x, at.y, at.z, b.turned)
	RenderingServer.global_shader_parameter_set("mirrors", all)

# The same current as for the lamp nearest to the ball: a tide, the bell, a power cut, the hand of the tower.
func has_power(b: Dictionary) -> bool:
	if b.unlit or arena.rush.dusk > 0.3 or arena.city.kaboom.power < 0.5:
		return false
	if not b.lamp:
		for l: Dictionary in shell.lamps:
			if not b.lamp or l.at.distance_to(b.at) < b.lamp.at.distance_to(b.at):
				b.lamp = l
	return not (b.lamp.get("cut", false) or b.lamp.get("doused", false) or b.lamp.get("gripped", false))

func shines(b: Dictionary, on: bool) -> void:
	if b.lit == on or not is_instance_valid(b.ball):
		return
	b.lit = on
	b.light.visible = on
	b.rays.visible = on and not b.falls
	b.ball.material_override.set_shader_parameter("mirror", float(on))
	for k in b.lenses.size():
		b.lenses[k].material_override = Arena.glow(Color(HUES[k]), 5.0) if on and not b.falls else arena.slate

# --- Breaking ---

# Something flies through the air there: a bullet, a thrown body, a drone. The ball has no solid body, or blood would stick to an invisible surface around the ball.
func pierced(from: Vector3, to: Vector3) -> void:
	for b in balls:
		if not b.falls and Geometry3D.get_closest_point_to_segment(b.at, from, to).distance_to(b.at) < WIDE + 0.02:
			hit(b, (to - from).normalized())

# On the machine of every friend.
func hit(b: Dictionary, way: Vector3, told := true) -> void:
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [shell.number, "ball", b.cell, way])
	b.hits += 1
	b.turned += 0.05 * signf(way.x + way.z)
	b.ball.mesh = shot_up if b.hits > 2 else whole
	var at: Vector3 = b.ball.global_position
	arena.only_here(func() -> void:
		for k in 2:
			var bits: Variant = arena.burst(at - way * WIDE * 0.8, [Color("eef0ff"), Color(HUES[b.hits % 3])][k], [16, 9][k], [0.035, 0.05][k])
			bits.direction = Vector3.UP * 0.3 - way * 0.7
			bits.spread = 70
			bits.fastest = 4.5
			bits.shine = 1.2 if b.lit else 0.0
			bits.life = 1.3)
	arena.play("mirror_chip", at, randf_range(0.81, 1.24))
	if b.hits >= HOLDS:
		falls(b)

func hear(cell: Vector2i, way: Vector3) -> void:
	for b in balls:
		if b.cell == cell and not b.falls:
			hit(b, way, false)

# The piece of ceiling over the ball comes down (shell.gd).
func lets_go(cell: Vector2i) -> void:
	for b in balls:
		if b.cell == cell and not b.falls:
			falls(b)
			b.lenses.map(func(l: Node) -> void: l.queue_free())
			b.lenses = []

func falls(b: Dictionary) -> void:
	b.falls = true
	b.speed = 0.01
	b.rays.hide()
	for lens: MeshInstance3D in b.lenses:
		lens.material_override = arena.slate
	arena.hush(b.ball.get_node_or_null("motor_mirror_drive"))
	arena.play("mirror_rod", b.ball.global_position)

# The lamp in the ball goes along, so all squares of light race up the walls.
func drops(b: Dictionary, delta: float) -> void:
	b.speed += 9.8 * delta
	b.ball.position.y -= b.speed * delta
	b.ball.rotate_object_local(Vector3.RIGHT, delta * 1.5)
	b.light.position = b.ball.position
	var under: String = arena.map.get(b.cell, " ") if here else "."
	if b.ball.position.y < -9:
		clears(b)
	elif under not in " O" and b.ball.position.y <= WIDE * 0.7 + (Arena.CRATE_H if under == "c" else 0.0):
		bursts(b)

func bursts(b: Dictionary) -> void:
	var at: Vector3 = b.ball.global_position
	var from: Basis = b.ball.global_basis.orthonormalized()
	clears(b)
	for part in shards:
		var box := part.get_aabb()
		var out := from * box.get_center().normalized()
		var m := MeshInstance3D.new()
		m.mesh = part
		arena.gib_body(m, Transform3D(from, at), box.grow(-0.03), out * randf_range(1.5, 3.5) + Vector3.UP * randf_range(1.5, 3.0), silver)
	arena.only_here(func() -> void:
		for k in 5:
			var bits: Variant = arena.burst(at, [Color("eef0ff"), Color(HUES[0]), Color(HUES[1]), Color(HUES[2]), Color("9a9cb8")][k], [70, 26, 26, 26, 40][k], [0.04, 0.045, 0.045, 0.045, 0.06][k])
			bits.direction = Vector3.UP
			bits.spread = 82
			bits.slowest = 1.5
			bits.fastest = 8.0
			bits.life = 1.8
			bits.shine = [1.0, 3.0, 3.0, 3.0, 0.0][k])
	arena.play("mirror_burst", at)
	arena.player.rattle(clampf(0.6 - at.distance_to(arena.player.position) / 16, 0, 0.4))
	for e in arena.near(at, 1.3):
		if arena.is_ours(e) and e.rising <= 0 and not e.parts:
			e.hurt(HURTS)
			if e.health > 0:
				e.stagger(Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized(), 5)

# Nothing is left of the ball but the motor and the dark lamps.
func clears(b: Dictionary) -> void:
	shines(b, false)
	for n: Node in [b.ball, b.light, b.rays]:
		n.queue_free()
	b.ball = null
	b.light = null
	b.rays = null

# The ball came down long ago: the player comes back to the floor, or a friend joins late. ceiling: and so did the piece of ceiling.
func is_gone(cell: Vector2i, ceiling := false) -> void:
	for b in balls:
		if b.cell != cell or b.falls:
			continue
		b.falls = true
		clears(b)
		for lens: MeshInstance3D in b.lenses if ceiling else []:
			lens.hide()
		for p: Array in b.parts if ceiling else []:
			p[3].set_instance_transform(p[4], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

func fallen() -> Array:
	return balls.filter(func(b: Dictionary) -> bool: return b.falls).map(func(b: Dictionary) -> Vector2i: return b.cell)
