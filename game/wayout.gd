extends Node3D
# The end of the way down (collapse.gd): from floor 1 to your grave. The front of the tower comes off and hangs out over the street like
# a tongue. The player goes out through the hole the front leaves and down the front on the seat of the trousers, 120 metres, over windows with dead
# people behind the glass who want the player to stay, with the tower coming down after the player. Down there light stands up out of the player's own open grave. The
# front ends in the air: the player is flung off the end, over the stones, and into that hole, the only place where the whole tower goes over the player.
# Black, and quiet, for longer than the player likes. Then morning comes, where the tower stood there's a gap, and the player's stone says so.
# The player is moved along a curve (`at`), measured in metres (`s`), and steering is how far the player is from the curve's middle (`aside`). Then the player
# flies (`flies`), and then lies there (`since`) while the whole tower goes over the player (`buries`) and the sun comes up (`morning`).

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const Wreck := preload("res://game/wreck.gd")
const City := preload("res://game/city.gd")
const Kaboom := preload("res://game/kaboom.gd")
const Ruins := preload("res://game/ruins.gd")
const WIDE := 7 # windows
const BAY := 4.0
const ROW := 3.6
const LEAP := 17.0 # metres the player flies at the end of the front
const LIP := 3.0 # how high over the cemetery that is
const FLIES := 1.4 # seconds
const FALLS := 24.0 # m/s² meanwhile: up over the player's own headstone, and steeply down behind the stone
const DARK := [1.5, 2.3] # seconds in your grave until you see nothing any more, first and last
const HUSH := 2.45 # until everything is quiet
const LIGHT := [4.4, 8.4] # until the morning gets light, first and last
const PULLS := 13.0 # m/s² down there
const FASTEST := 30.0
const LOOKS := 0.75 # seconds
const DUSTS := 130
const ROCKS := 46
const DAWN := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 sun = vec3(0.0, 0.5, 0.8);
uniform float day = 0.0;
varying vec3 dir;
""" + Kaboom.NOISE + """
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float up = max(d.y, 0.0), near = max(dot(d, sun), 0.0);
	vec3 color = mix(vec3(1.0, 0.46, 0.2), vec3(0.16, 0.27, 0.5), pow(up, 0.55));
	color += vec3(1.0, 0.55, 0.22) * (pow(near, 5.0) * 0.45 + pow(near, 40.0) * 0.8);
	color = mix(color, vec3(5.0, 3.6, 1.9), smoothstep(0.9972, 0.9978, near));
	vec2 q = floor(d.xz / (up + 0.22) * 9.0) / 9.0; // clouds, block by block
	float c = noise(q * 1.3 + 4.0) * 0.6 + noise(q * 3.4) * 0.4;
	color = mix(color, mix(vec3(0.5, 0.25, 0.27), vec3(1.6, 0.8, 0.42), pow(near, 3.0)), smoothstep(0.55, 0.7, c) * 0.75 * smoothstep(0.02, 0.2, up));
	ALBEDO = color * day;
	ALBEDO = to_light(ALBEDO);
}
"""

static var sky_shader: Shader

var run: Node3D # collapse.gd
var arena: Node3D
var door: Dictionary
var from := Vector3.ZERO # the edge you go over
var grave := Vector3.ZERO # the middle of the grave's bottom
var points: Array[Vector3] = [] # of the curve, half a metre apart
var s := 0.0
var fast := 7.0
var aside := 0.0
var drift := 0.0
var chase := -26.0 # where the tower is by now
var t := 0.0
var knocked := 0.0
var opened := false
var holes: Array[Dictionary] = [] # {s, aside, arms, met}
var clouds := MultiMeshInstance3D.new()
var slabs := MultiMeshInstance3D.new()
var puffs: Array[Dictionary] = []
var rocks: Array[Dictionary] = []
var face := Node3D.new()
var sky: MeshInstance3D
var since := -1.0 # seconds you've been home
var sun := Vector3(0.38, 0.5, 0.75).normalized() # towards the sun, beside the player's stone
var roar: Node
var looks := [0.0, 0.0] # which way you looked
var flown := -1.0 # seconds since the player left the end of the front
var off_from := Vector3.ZERO
var tomb: Node3D # grave.gd
var shines: OmniLight3D
var low := [] # what's left of the towers that went with the player's tower: [which, how the tower stands then]
var quiet := false
var mask := 0 # what you run into, usually

# Where the front opens on floor 1: a cell at the edge towards the cemetery, as near the edge's middle as there is.
static func opening(arena: Node3D, map: Dictionary) -> Dictionary:
	var best := Vector2i.ZERO
	var least := INF
	for c: Vector2i in map:
		if map[c] != "." or map.get(c + Vector2i.UP, " ") != " ":
			continue
		var clear := 0.0
		for y in range(1, 30):
			if map.get(c + Vector2i(0, -y), " ") != " ":
				clear = 40.0 # a part of the floor sticks out in front of the cell
		for side: int in [-1, 1]:
			if map.get(c + Vector2i(side, 0), " ") in "# c":
				clear += 2.5
		var far: float = absf(c.x + 0.5 - Arena.COLS / 2.0) + clear
		if far < least:
			least = far
			best = c
	return {kind = "out", cells = Rect2i(best, Vector2i.ONE), enter = best, lands = best, way = Vector2i.UP, at = Vector3((best.x + 0.5) * Arena.CELL, 0, best.y * Arena.CELL)}

static func dawn_look() -> ShaderMaterial:
	if not sky_shader:
		sky_shader = Shader.new()
		sky_shader.code = DAWN
	var m := ShaderMaterial.new()
	m.shader = sky_shader
	m.render_priority = -127
	return m

func _init(of: Node3D, where: Dictionary) -> void:
	run = of
	arena = of.arena
	door = where

func _ready() -> void:
	from = door.at
	grave = Vector3(arena.city.middle.x, City.STREET, arena.city.middle.z - City.GRAVE)
	var ends := grave.z + LEAP
	var reach := from.z - ends
	var high := -(City.STREET + 1.5 + LIP)
	var all: Array[Vector3] = []
	for i in 401:
		var u := i / 400.0
		all.append(Vector3(lerpf(from.x, grave.x, smoothstep(0.0, 0.85, u)), -0.4 - (high - 0.4) * (1 - pow(1 - u, 1.25)), from.z - 0.6 - (reach - 0.6) * u))
	points.append(all[0])
	for i in all.size() - 1: # so that every step is as long as the last
		var to := all[i + 1]
		while points[-1].distance_to(to) > 0.5:
			points.append(points[-1].move_toward(to, 0.5))
	add_child(face)
	face.hide()
	build()
	for batch: Array in [[clouds, "cloud", DUSTS, Ruins.lump()], [slabs, "shard", ROCKS, null]]:
		batch[0].multimesh = Ruins.many(batch[2], batch[3])
		batch[0].material_override = Ruins.look(batch[1])
		batch[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch[0].custom_aabb = AABB(Vector3.ONE * -500, Vector3.ONE * 1000)
		add_child(batch[0])
		batch[0].hide()
	sky = MeshInstance3D.new()
	sky.mesh = SphereMesh.new()
	sky.mesh.radius = 1390
	sky.mesh.height = 2780
	sky.material_override = dawn_look()
	sky.position = grave
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	sky.hide()

func long() -> float:
	return (points.size() - 1) * 0.5

func at(where: float) -> Vector3:
	var i := clampi(int(where * 2), 0, points.size() - 2)
	return points[i].lerp(points[i + 1], clampf(where * 2 - i, 0, 1))

# How the front lies there: x to the right as the player goes down, y out of the wall, z back up.
func lies(where: float) -> Basis:
	var down := (at(where + 0.7) - at(maxf(where - 0.7, 0))).normalized()
	var right := down.cross(Vector3.UP).normalized()
	return Basis(right, right.cross(down), -down)

# The front of the building, storey by storey, a few each frame.
func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([arena.tower_seed, "front"])
	var stone := Color(Arena.Floors.theme(arena.tower_seed, 1).stone).lerp(Color("4a4c4e"), 0.5)
	var glass := Arena.matte(Color("1c2c36"))
	var lit := Arena.glow(Color("c87a34"), 0.55)
	var black := Arena.matte(Color("050403"))
	var rows := int(long() / ROW)
	var last := 0
	for j in rows:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		var here := (j + 0.5) * ROW
		var turn := lies(here)
		var middle := at(here)
		var worn := smoothstep(0.55, 1.0, float(j) / rows) # further down the front is more rubble than wall
		var all := []
		var place := func(x: float, y: float, z: float, size: Vector3, look: Material, tilt := Vector3.ZERO) -> void:
			all.append([Transform3D(turn * Basis.from_euler(tilt), middle + turn * Vector3(x, y, z)), size, look])
		var paint := func(dark := 1.0) -> Material: return Arena.matte((stone * dark * rng.randf_range(0.8, 1.1)).clamp())
		place.call(0.0, -0.34, 0.0, Vector3(WIDE * BAY, 0.3, ROW + 0.25), paint.call(0.55))
		for k in WIDE: # the ledge under each window, broken in places
			if rng.randf() > 0.08 + worn * 0.4:
				place.call((k - (WIDE - 1) / 2.0) * BAY, -0.09, ROW / 2 - 0.2, Vector3(BAY, 0.22, 0.4), paint.call(1.25))
		var hole := -1
		if j > 6 and j < rows - 3 and j - last > 2 and rng.randf() < 0.75:
			hole = rng.randi_range(1, WIDE - 2)
			last = j
		for k in WIDE:
			var x := (k - (WIDE - 1) / 2.0) * BAY
			place.call(x - BAY / 2, -0.07, 0.0, Vector3(0.5, 0.2, ROW), paint.call(1.0), Vector3(0, rng.randfn(0, 0.05) * worn, 0))
			if k == hole:
				place.call(x, -0.1, 0.0, Vector3(BAY - 0.7, 0.06, ROW - 0.7), black)
				for i in 9:
					var a := rng.randf() * TAU
					place.call(x + cos(a) * 1.7, 0.05, sin(a) * 1.5, Vector3(rng.randf_range(0.2, 0.7), 0.25, rng.randf_range(0.2, 0.6)), paint.call(0.8), Vector3(rng.randfn(0, 0.5), a, rng.randfn(0, 0.5)))
				var arms := []
				for i in 3:
					var arm := Node3D.new()
					arm.transform = Transform3D(turn, middle + turn * Vector3(x + rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-0.9, 0.9)))
					var look: int = rng.randi() % Bodies.LOOKS
					for bit: Array in [["arm0", 0.18, 1.0], ["hand0", 0.62, 1.0]]:
						var m := MeshInstance3D.new()
						m.mesh = Bodies.model("walker", look, bit[0]).mesh
						m.material_override = Arena.flesh
						m.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, bit[1], 0)).scaled_local(Vector3.ONE * 1.35)
						arm.add_child(m)
					face.add_child(arm)
					arms.append({node = arm, turn = turn, phase = rng.randf() * 9})
				holes.append({s = here, aside = x, arms = arms, met = false})
			else:
				var broken := rng.randf() < 0.12 + worn * 0.55
				place.call(x, -0.13, 0.0, Vector3(BAY - 0.6, 0.06, ROW - 0.6), black if broken else lit if rng.randf() < 0.2 else glass)
				if not broken: # the window's cross
					place.call(x, -0.08, 0.0, Vector3(0.09, 0.08, ROW - 0.6), paint.call(0.5))
					place.call(x, -0.08, -0.5, Vector3(BAY - 0.6, 0.08, 0.09), paint.call(0.5))
		for i in int(worn * 13): # the rubble that lies on the front
			place.call(rng.randf_range(-1, 1) * WIDE * BAY / 2, 0.05, rng.randf_range(-1, 1) * ROW / 2, Vector3(rng.randf_range(0.3, 1.5), rng.randf_range(0.2, 0.5), rng.randf_range(0.3, 1.2)), paint.call(0.75), Vector3(rng.randfn(0, 0.3), rng.randf() * 3, rng.randfn(0, 0.3)))
		Arena.batch(face, all)

# The player is on floor 1: the front of the floor breaks away.
func open_up() -> void:
	await get_tree().create_timer(0.9, false).timeout
	if run.how != "run" or arena.wave != 1:
		return
	opened = true
	appear()
	var middle := from + Vector3.UP * 1.0
	arena.quiet = true
	arena.player.shake = 1.4
	Wreck.gap(arena, from, 3.4)
	arena.quiet = false
	if arena.shell:
		for p: Dictionary in arena.shell.panes:
			if not p.broken and p.out.z < -0.5 and absf(p.at.x - from.x) < 5 and absf(p.at.z - from.z) < 1.5:
				arena.shell.break_pane(p.i, Vector3.FORWARD, false)
	arena.play("front_tear", middle)
	for k in 14:
		run.ruins.cloud(middle + Vector3(randfn(0, 2.0), randf_range(-2.2, -0.9), randfn(-1.2, 0.5)), Vector3(randfn(0, 2), 0, randf_range(-6, -1)), randf_range(1.4, 2.6))
	run.ruins.ring(middle, 50, 6.0)

# A few meshes each frame, because the graphics chip has never seen any part of the front.
func appear() -> void:
	var all := face.get_children()
	for n in all:
		n.hide()
	face.show()
	for i in all.size():
		all[i].show()
		if i % 5 == 4:
			await get_tree().process_frame

func is_at(p: Vector3) -> bool:
	return opened and absf(p.x - from.x) < 2.2 and p.z < from.z + 1.35 and p.y < 3

# Out, and down.
func go() -> void:
	var me = arena.player
	if me.suit:
		me.suit.leave()
	if me.edge.how:
		me.edge.let_go()
	if me.leech:
		me.leech.slip()
	me.holds.take("slope", run)
	mask = me.collision_mask
	me.collision_mask = 0
	fast = maxf(-me.velocity.z, 6.5)
	looks = [me.rotation.y, me.camera.rotation.x]
	arena.play("last_chase", me.position + Vector3(0, 4, 6))
	arena.city.turn_to("clear")
	arena.lean.reset() # out there the player is going down, not the floor
	run.quiet()
	roar = arena.play_on("fall_wind", null, 0.75, -7)
	for i in DUSTS:
		puffs.append({off = randf_range(-26, 0), aside = randfn(0, 9), high = absf(randfn(0, 3.2)), size = randf_range(2.0, 5.5), spin = Vector3(randf(), randf(), randf()) * 6, color = Ruins.dust()})
	for i in ROCKS:
		rocks.append({s = randf_range(-30, 5), fast = randf_range(18, 34), aside = randfn(0, 8), high = randf() * 3, up = 0.0, size = Vector3(randf_range(0.4, 2.2), randf_range(0.3, 0.9), randf_range(0.4, 1.8)), spin = Vector3(randf(), randf(), randf()) * 6, color = Color("5c5a55").darkened(randf() * 0.5)})
	clouds.show()
	slabs.show()
	open_grave()
	make_room()

# The grave lies down there in the cemetery as the player left the grave, with the enemies the player threw off all around, and light stands up out of the grave.
func open_grave() -> void:
	if not arena.hud.grave and DisplayServer.get_name() != "headless":
		arena.hud.lie_down()
	tomb = arena.hud.grave
	if not tomb:
		return
	tomb.waits_for_you()
	var up: float = tomb.DEEP
	run.ruins.shaft(self, grave + Vector3.UP * up, Vector2(2.5, 3.0), up, 34, 2.2, Color(1, 0.62, 0.26))
	shines = OmniLight3D.new()
	shines.position = grave + Vector3.UP * (up + 1.2)
	shines.light_color = Color("ffa850")
	shines.light_energy = 7.0
	shines.omni_range = 17.0
	add_child(shines)
	run.ruins.lamps = [shines]

# What stood behind the tower goes with the tower, or at least the top, so that there's a gap where the sun comes up. A few towers each frame, while
# you're looking the other way.
func make_room() -> void:
	var city = arena.city
	for i in city.list.size():
		if i % 60 == 0:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		var b: Array = city.list[i]
		var off: float = b[1].x - grave.x - (b[1].z - grave.z) * 0.24 # a little to the side, where the sun is
		if absf(off) < 40 + (b[1].z - grave.z) * 0.24 and b[1].z > city.middle.z:
			var top: float = b[1].y + b[0].y / 2 - City.STREET
			var most := 34.0 + 9.0 * sin(i * 7.0)
			var lowest: float = b[1].y - b[0].y / 2 - City.STREET
			var high := maxf(minf(top, most) - lowest, 0.0)
			low.append([i, Transform3D(Basis(Vector3.UP, b[2]) * Basis.from_scale(Vector3(b[0].x, high, b[0].z) if high > 0 else Vector3.ZERO), Vector3(b[1].x, City.STREET + lowest + high / 2, b[1].z))])

func _physics_process(delta: float) -> void:
	if run.how != "slide":
		return
	t += delta
	knocked -= delta
	var me = arena.player
	me.safe = 1.0
	if tomb and not tomb.visible: # the player had a break in the grave, and got out again
		tomb.waits_for_you()
	if flown >= 0:
		flies(delta)
		return
	var ends := long()
	var goes_there: float = smoothstep(ends - 34, ends, s) * minf(arena.hud.movement.value, 1)
	if t < LOOKS: # the player sees where the front goes, and then the player turns the head again
		var much := smoothstep(0, LOOKS, t)
		me.rotation.y = lerp_angle(looks[0], 0.0, much)
		me.camera.rotation.x = lerpf(looks[1], -0.78, much)
	elif goes_there > 0: # until you see what you're going to land in
		look_at_grave(goes_there * (1 - exp(-delta * 7)))
	var steep := lies(s).z.y
	fast = clampf(fast + (PULLS * steep - 2.6) * delta, 6, FASTEST)
	s += fast * delta
	var home := smoothstep(ends - 42, ends - 4, s) # your grave is where everything goes
	var steer: float = Input.get_axis("left", "right")
	drift = lerpf(drift, steer * 9.5, 1 - exp(-delta * 3.2))
	aside = clampf(aside + drift * delta, -WIDE * BAY / 2 + 1.5, WIDE * BAY / 2 - 1.5)
	aside = lerpf(aside, 0.0, home * (1 - exp(-delta * 6)))
	for h in holes:
		if not h.met and absf(h.s - s) < 1.6 and absf(h.aside - aside) < 1.9:
			h.met = true
			fast *= 0.55
			chase += 5
			knocked = 0.5
			me.shake = maxf(me.shake, 1.5)
			me.neck.speed += Vector3(-3, 0, randf_range(-4, 4))
			me.body.speed += Vector3(randf_range(-2, 2), 2.5, 0)
			me.arms.speed.y += 3
			if not me.god:
				me.health = maxi(me.health - 9, mini(me.health, 1))
				arena.hud.hurt_flash(randf() * TAU)
			arena.play("last_hand", null, randf_range(0.81, 1.09))
	chase = maxf(chase + fast * delta * 0.7, s - lerpf(24, 1.0, smoothstep(0.1, 0.95, s / ends)))
	var turn := lies(s)
	var to := at(s) + turn.x * aside * float(s > 1)
	me.dragged = (to - me.position) / delta
	me.edge.left_at = me.dragged
	me.body.speed.y -= 150 * delta
	me.neck.speed += Vector3(randfn(0, 9), 0, randfn(0, 9) - drift * 0.4) * delta * 4
	me.shake = maxf(me.shake, 0.35 + 0.5 * smoothstep(0.5, 1, s / ends))
	if Engine.get_physics_frames() % 2 == 0 and s < long():
		var sparks = arena.burst(to + turn.x * randf_range(-0.3, 0.3) - turn.z * 0.9 + turn.y * 0.1, Color("ffb050") if Engine.get_physics_frames() % 4 else Color("9a8f80"), 9, 0.05)
		sparks.direction = turn.y - turn.z * 2
		sparks.slowest = 4
		sparks.fastest = fast
		sparks.life = 0.6
	if is_instance_valid(roar):
		roar.pitch_scale = lerpf(0.7, 1.35, fast / FASTEST)
		roar.volume_db = lerpf(-6, 4, s / ends)
	if Engine.get_physics_frames() % 11 == 0:
		arena.play(["trouser_skid", "window_skim", "floor_folds"].pick_random(), null, randf_range(0.74, 1.06))
	arena.city.shaft.position.y -= delta * minf(t * 9, 40) # the tower goes down behind the player
	if s >= ends - 0.6: # nothing under you any more
		flown = 0.0
		off_from = me.position
		me.shake = maxf(me.shake, 1.2)
		me.body.speed += Vector3(0, 3, 0)
		me.arms.speed += Vector3(0, 3.5, 1)
		arena.hush(roar)
		arena.play("last_air")

func look_at_grave(quick: float) -> void:
	var me = arena.player
	var to: Vector3 = grave + Vector3.UP * 1.2 - me.camera.global_position
	me.rotation.y = lerp_angle(me.rotation.y, atan2(-to.x, -to.z), quick)
	me.camera.rotation.x = lerpf(me.camera.rotation.x, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.25, 0.2), quick)

# Off the end of the front: up over the stones, and down into the hole.
func flies(delta: float) -> void:
	var me = arena.player
	flown = minf(flown + delta, FLIES)
	var to := grave + Vector3(0, 0.25, -0.1)
	var way := (to - off_from) / FLIES + Vector3.UP * FALLS * FLIES / 2 # how fast you left
	me.dragged = (off_from + way * flown + Vector3.DOWN * FALLS / 2 * flown * flown - me.position) / delta
	me.edge.left_at = me.dragged
	me.neck.speed += Vector3(randfn(0, 7), 0, randfn(0, 7)) * delta * 4
	look_at_grave((1 - exp(-delta * 9)) * minf(arena.hud.movement.value, 1))
	chase += 40 * delta
	arena.city.shaft.position.y -= delta * 40
	if flown >= FLIES:
		home_at_last()

func show_step(delta: float) -> void:
	if since >= 0:
		since += delta
		buries(delta)
		morning()
		return
	if run.how != "slide" or arena.city.is_below():
		return
	var env: Environment = arena.air
	arena.gloom = 0.0
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_emission = Color("3a3a3c")
	env.ambient_light_energy = 1.25
	env.ambient_light_color = Color("a8b4bc")
	light_windows()
	var all := clouds.multimesh
	all.visible_instance_count = DUSTS
	for i in DUSTS:
		var p := puffs[i]
		p.spin += Vector3(1.1, 0.7, 0.9) * delta * (1 + i % 3)
		var here: float = chase + p.off + sin(t * 2 + i) * 1.5
		var big := clampf(here / 5, 0, 1) * smoothstep(1.5, 5.0, absf(here - s) + absf(p.aside * (1.3 + 0.03 * here) - aside)) # not there yet, or right in your face
		here = clampf(here, 0, long())
		var turn := lies(here)
		put(all, i, Transform3D(Basis.from_euler(p.spin).scaled_local(Vector3(1, 0.8, 0.9) * maxf(p.size * big, 0.001) * (1 + 0.15 * sin(t * 5 + i * 2))), at(here) + turn.x * p.aside * (1.3 + 0.03 * here) + turn.y * (p.high + 0.4)), p.color)
	slabs.multimesh.visible_instance_count = ROCKS
	for i in ROCKS:
		var r := rocks[i]
		r.s += r.fast * delta
		r.up -= 20 * delta
		r.high += r.up * delta
		if r.high < 0:
			r.high = 0.0
			r.up = randf_range(2, 9)
		if r.s > s + 46 or r.s > long() - 2:
			r.s = s - randf_range(4, 16)
			r.fast = fast * randf_range(1.0, 1.35) + 3
			r.aside = aside + randf_range(2.2, 11) * (1 if randf() < 0.5 else -1) # never through you
		r.spin += Vector3(4, 1, 3) * delta
		var here: float = maxf(r.s, 0)
		var turn := lies(here)
		put(slabs.multimesh, i, Transform3D(Basis.from_euler(r.spin).scaled_local(r.size), at(here) + turn.x * r.aside + turn.y * (r.high + 0.3)), r.color)
	for h in holes:
		if absf(h.s - s) < 40:
			for a: Dictionary in h.arms:
				a.node.basis = a.turn * Basis.from_euler(Vector3(sin(t * 5 + a.phase) * 0.5 - 0.3, a.phase, sin(t * 3.7 + a.phase * 2) * 0.6))

# A piece that this script moves, and not the piece's shader.
func put(all: MultiMesh, i: int, where: Transform3D, color: Color) -> void:
	var eye: Vector3 = arena.player.camera.global_position
	if since < 0 and where.origin.distance_squared_to(eye) < 12.0: # or the piece would be all the player sees
		where = where.scaled_local(Vector3.ONE * 0.001)
	all.set_instance_transform(i, where)
	all.set_instance_color(i, color)
	all.set_instance_custom_data(i, Color(0, 0, 0, 0))

func light_windows(below := 0.0) -> void:
	for batch in [clouds, slabs]:
		run.ruins.lit_by(batch.material_override)
		batch.material_override.set_shader_parameter("clock", 1.9)
		if below: # by the lamp in your grave
			var lamps := PackedVector4Array()
			lamps.resize(run.ruins.LAMPS)
			lamps[0] = Vector4(grave.x, grave.y + 1.0, grave.z - 0.5, below)
			batch.material_override.set_shader_parameter("lamps", lamps)
	if not below: # the lamps only light stone, and the street is far off
		slabs.material_override.set_shader_parameter("air", Vector3(0.45, 0.48, 0.5))

# --- Out ---

# In the player's grave. The whole tower is still on the way.
func home_at_last() -> void:
	run.how = "out"
	since = 0.0
	var me = arena.player
	me.collision_mask = mask
	me.dragged = Vector3.ZERO
	me.velocity = Vector3.ZERO
	me.holds.end("slope")
	me.fall.how = ""
	arena.play("home_earth")
	arena.over = true
	arena.over_time = 0.0
	arena.hud.keep_best.call()
	if run.counts:
		arena.hud.keep_out.call(run.top)
	if arena.coop:
		arena.coop.net.tell("fate", [true])
	run.gone()
	face.hide()
	me.position = from # the player lies in the grave, and what's left of the player up here is in nobody's way
	if shines:
		shines.light_energy = 1.6
	for m in run.ruins.shafts:
		m.set_shader_parameter("much", 0.5)
	arena.gloom = 0.0
	arena.cover = 0.0
	arena.dry = 0.0
	for i in DUSTS: # over you from your feet to your head, for as long as you still see something
		puffs[i] = {when = 1.9 * sqrt(randf()), aside = randfn(0, 2.8), high = randf_range(0.9, 4.0), size = randf_range(1.6, 3.8), fast = randf_range(17, 30), spin = Vector3(randf(), randf(), randf()) * 6, color = Ruins.dust()}
	for i in ROCKS:
		rocks[i] = {when = randf_range(-0.2, 1.9), aside = randfn(0, 3.2), high = randf_range(0.8, 3.6), fast = randf_range(20, 36), size = Vector3(randf_range(0.4, 2.2), randf_range(0.3, 0.7), randf_range(0.4, 1.8)), spin = Vector3(randf(), randf(), randf()) * 6, color = Color("5c5a55").darkened(randf() * 0.5)}

# What the player sees from down there: slabs and dust, right over the edge, faster than the player can look, until the grave is shut.
func buries(delta: float) -> void:
	if since > HUSH:
		return
	light_windows(lerpf(3.2, 1.0, since / HUSH))
	clouds.show()
	slabs.show()
	for set: Array in [[clouds.multimesh, puffs], [slabs.multimesh, rocks]]:
		for i: int in set[1].size():
			var p: Dictionary = set[1][i]
			p.spin += Vector3(3.1, 1.7, 2.3) * delta
			var gone: float = (since - p.when) * p.fast
			var size: Variant = Vector3(1.1, 0.8, 1) * p.size if p.size is float else p.size
			var where := grave + Vector3(p.aside, 1.5 + p.high - 0.02 * gone, 15 - gone)
			put(set[0], i, Transform3D(Basis.from_euler(p.spin).scaled_local(size if gone > 0 and gone < 34 else Vector3.ONE * 0.001), where), p.color)
	if tomb:
		tomb.shock = maxf(tomb.shock, 0.75 + 0.5 * sin(since * 2.2))
		if Engine.get_process_frames() % 3 == 0:
			tomb.crumble(3, 1.6)
	run.veil.color = Color(0.012, 0.01, 0.008, smoothstep(DARK[0], DARK[1], since))
	if since > 0.35 and since - delta <= 0.35:
		arena.play("over_grave")
	if since > 0.9 and since - delta <= 0.9:
		arena.play("front_tear", null, 0.75, -2)
	if since > 1.6 and since - delta <= 1.6:
		arena.play("tower_lid")

# The whole tower has gone over the player. In the dark, everything is put where everything will be in the morning.
func still_now() -> void:
	quiet = true
	for p in get_tree().get_nodes_in_group("playing"):
		arena.hush(p)
	arena.hush(roar)
	arena.ambience.stop()
	arena.rain.stop()
	clouds.hide()
	slabs.hide()
	if shines:
		shines.hide()
	for m in run.ruins.shafts:
		m.set_shader_parameter("much", 0.0)
	arena.city.turn_to("snow") # dust, coming down
	arena.city.sky.hide()
	sky.show()
	for n in arena.get_children(): # the moon's time is over
		if n is MeshInstance3D and n.material_override == arena.moonlit:
			n.hide()
	for b: Array in low:
		arena.city.towers.multimesh.set_instance_transform(b[0], b[1])
	if tomb:
		tomb.is_over()
		var bell := Bodies.prop("bell", Bodies.Giants.bell()) # the bell went down ahead of the player, all the way
		bell.transform = Transform3D(Basis.from_euler(Vector3(0.3, 0.5, -0.42)), Vector3(1.75, tomb.DEEP + 0.78, -3.3)).scaled_local(Vector3.ONE * 2.5)
		tomb.add_child(bell)

# First nothing at all, then only white. Then the sun.
func morning() -> void:
	if since < HUSH:
		return
	if not quiet:
		still_now()
	var day := smoothstep(LIGHT[0], LIGHT[1], since)
	sun = Vector3(0.38, lerpf(0.4, 0.74, smoothstep(LIGHT[0], LIGHT[1] + 7, since)), 0.75).normalized()
	sky.material_override.set_shader_parameter("sun", sun)
	run.veil.color = Color(0.012, 0.01, 0.008).lerp(Color("fff0dc"), smoothstep(LIGHT[0] - 0.9, LIGHT[0] + 0.7, since)) # light gets in through the dust
	run.veil.color.a = 1 - smoothstep(LIGHT[0] + 0.7, LIGHT[1] - 0.6, since)
	sky.material_override.set_shader_parameter("day", 0.35 + 0.65 * day)
	var env: Environment = arena.air
	env.ambient_light_color = Color("ffd9b8")
	env.ambient_light_energy = 0.25 + 0.4 * day
	env.background_color = Color("d9894e")
	env.adjustment_color_correction = arena.city.film.stock[arena.city.Film.YOURS] # no floor's colours any more
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_emission = Color("e0a878")
	env.adjustment_brightness = 1.0 / arena.city.film.peak
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.0
	var light: DirectionalLight3D = arena.moonlight
	light.basis = Basis.looking_at(-sun)
	light.light_color = Color("ffb877")
	light.light_energy = 2.4 * day
	for ink: ShaderMaterial in arena.city.inks:
		ink.set_shader_parameter("haze", Vector3(0.9, 0.6, 0.38) * (0.35 + 0.65 * day))
		ink.set_shader_parameter("power", 0.25)
		ink.set_shader_parameter("thick", 0.0032)
		ink.set_shader_parameter("moon", sun)

func _exit_tree() -> void:
	if is_instance_valid(roar):
		arena.hush(roar)
