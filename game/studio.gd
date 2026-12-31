extends Node3D
# LIVE ON AIR (issue 84, `arena.studio`): a TV studio on a floor of the studio's own. A round stage under spotlights, cameras on cranes that follow the player, two screens with a needle
# for the applause, painted scenery (`wall_flat` in dressing.gd), and rows of dead people behind a rope. This script builds all of that and moves the cameras, the
# light and the dead. What the audience thinks of the player, and what the audience throws, is in live.gd. The map is in floors.gd (`studio`).

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Dressing := preload("res://game/dressing.gd")
const Horde := preload("res://game/horde.gd")
const Live := preload("res://game/live.gd")
const ROPE := 10.25 # metres from the middle of the stage to the rope,
const FIRST := 11.35 # and to the first row
const DEEP := 1.4 # from one row to the next
const STEP := 0.22 # how high the first row sits,
const RISE := 0.36 # and how much higher the next row
const WALL := 18.2 # metres from the middle of the stage to behind the last row, inside the wall there
const ROWS := 3
const FINE := 2 # rows of dead whose faces the player sees from close by: finer bodies
const APART := 0.82 # from one seat to the next
const EMPTY := 0.14 # of the seats
const WIDE := Vector2(5.0, 1.36) # a screen
const NEEDLE := 1.05 # how far the needle turns to each side
const VELVET := ["6e1a24", "7a2029"]
# A dead spectator sits, claps, shakes a fist, turns the head to the player, and falls forward when shot. The body comes from horde.gd: which arm or leg a corner
# belongs to is in UV.x, and whether the corner glows in UV.y. INSTANCE_CUSTOM: the number, how far the body has slumped, 1 without a head, 1 for the host.
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
#include "res://game/around.gdshaderinc"
render_mode diffuse_burley, specular_disabled;
uniform float now = 0.0;
uniform float claps = 0.0;
uniform float boos = 0.0;
uniform float cheers = 0.0;
uniform vec3 star = vec3(0.0); // the player's head
varying vec3 dye;
varying float eye;
const vec3 AT[11] = { vec3(0.0, 0.1, 0.0), vec3(0.0, 0.5, -0.03), vec3(-0.125, -0.05, 0.0), vec3(-0.37, 0.42, 0.0), vec3(0.125, -0.05, 0.0), vec3(0.37, 0.42, 0.0), vec3(0.0, 0.0, 0.0),
	vec3(0.0, -0.32, 0.0), vec3(0.0, -0.31, 0.0), vec3(0.0, -0.32, 0.0), vec3(0.0, -0.31, 0.0) };
#include "res://game/dice.gdshaderinc"
#include "res://game/turns.gdshaderinc"
void vertex() {
	vec3 r = rnd(INSTANCE_CUSTOM.x), q = rnd(INSTANCE_CUSTOM.x + 5003.0), w = rnd(INSTANCE_CUSTOM.x + 90001.0);
	float slump = INSTANCE_CUSTOM.y, host = INSTANCE_CUSTOM.w, lives = 1.0 - slump;
	float beat = 0.5 + 0.5 * sin(now * (9.0 + 6.0 * r.x) + r.y * 40.0), slow_ = sin(now * (0.7 + 0.6 * w.x) + w.y * 40.0);
	float clap = claps * lives * (1.0 - host), boo = boos * lives * (1.0 - host) * step(0.35, q.z);
	float stands = max(host, smoothstep(0.55, 0.9, cheers) * step(0.45, w.z) * lives);
	int part = int(UV.x + 0.5);
	vec3 v = VERTEX, n = NORMAL;
	float side = (part == 4 || part == 5 || part == 9 || part == 10) ? 1.0 : -1.0;
	bool lost = host < 0.5 && ((part == 3 || part == 8) && w.x < 0.1 || (part == 10) && w.x > 0.93); // some have only one arm left to clap with
	mat3 turn;
	if (part == 1) { // the head
		vec3 to = (star - (MODEL_MATRIX * vec4(0.0, 1.25, 0.0, 1.0)).xyz) * mat3(MODEL_MATRIX);
		float yaw = clamp(atan(-to.x, -to.z), -1.5, 1.5), high = clamp(atan(to.y, length(to.xz)), -0.6, 0.6);
		if (q.x < 0.14) { turn = rz(0.9 * sign(w.y - 0.5)) * rx(0.2 + 0.08 * slow_); } // a broken neck
		else { turn = rz(0.25 * (w.y - 0.5) + 0.05 * slow_) * ry(yaw * lives) * rx(high * lives - 0.7 * slump + 0.12 * beat * clap); }
		v = turn * v * (1.0 - INSTANCE_CUSTOM.z) + AT[1]; n = turn * n; part = 0;
	}
	if (part == 7 || part == 9) { turn = rx(mix(-1.5 + 0.25 * (r.z - 0.5), -0.04, stands)); v = turn * v + AT[part]; n = turn * n; part = part == 7 ? 2 : 4; }
	if (part == 8 || part == 10) { // the forearms, and the hands on the ends come together
		float bend = mix(0.75, 1.15, clap), in_ = mix(0.35, mix(0.15, 0.95, beat), clap);
		if (side > 0.0) { bend = mix(bend, 0.5, boo); in_ = mix(in_, 0.0, boo); }
		if (host > 0.5) { bend = side > 0.0 ? 2.0 : 0.5; in_ = side > 0.0 ? 0.55 : 0.1; }
		turn = ry(side * in_ * lives) * rx(mix(bend, 0.12, slump)); v = turn * v + AT[part]; n = turn * n; part = part == 8 ? 3 : 5;
	}
	if (part == 3 || part == 5) {
		float up = mix(0.42, 0.62 + 0.12 * beat, clap);
		if (side > 0.0) { up = mix(up, 2.55 + 0.35 * sin(now * (7.0 + 3.0 * r.y) + r.x * 9.0), boo); }
		if (stands > 0.5 && host < 0.5) { up = 2.75 + 0.25 * beat; }
		if (host > 0.5) { up = side > 0.0 ? 0.75 : 0.25 + 0.3 * slow_; }
		turn = rz(side * mix(0.14, 0.55, stands * (1.0 - host))) * rx(mix(up, 1.0, slump)); v = turn * v + AT[part]; n = turn * n; part = 0;
	}
	if (part == 2 || part == 4) { turn = rz(side * mix(0.2 * r.y, 0.05, stands)) * rx(mix(1.5, 0.02, stands)); v = turn * v + AT[part]; n = turn * n; part = 6; }
	if (part == 0) { turn = rx(mix(0.1 - 0.16 * boo - 0.05 * slow_, -1.0, slump)) * rz(0.12 * (r.z - 0.5) + 0.04 * slow_ + 0.35 * slump * (r.x - 0.5)); v = turn * v + AT[0]; n = turn * n; }
	if (lost) { v *= 0.0; }
	v.y += mix(0.58, 0.72, stands) + 0.1 * cheers * lives * abs(sin(now * 6.0 + r.x * 20.0)) * (1.0 - host);
	v.z += mix(0.1, 0.0, stands);
	VERTEX = v * (0.95 + 0.15 * r.z);
	NORMAL = n;
	eye = UV.y;
	float skin = step(0.6, COLOR.a) * step(COLOR.a, 0.9);
	dye = COLOR.rgb * mix(mix(vec3(1.0), vec3(0.6) + 0.7 * q, 0.7), vec3(0.95, 1.0, 0.95), skin);
	if (host > 0.5 && COLOR.a > 0.9) { dye = vec3(0.86, 0.62, 0.2) * (0.6 + 0.6 * fract(dot(floor(VERTEX * 14.0), vec3(0.37, 0.61, 0.83)))); } // a jacket of gold sequins
}
void fragment() {
	ALBEDO = to_light(dye);
	ROUGHNESS = 0.95;
	EMISSION = to_light(vec3(0.95, 0.9, 0.7) * 1.4 * eye);
	IRRADIANCE = from_all_sides((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, mat3(INV_VIEW_MATRIX) * NORMAL);
}
"""

var arena: Node3D
var middle := Vector3.ZERO # of the stage
var way := Vector3.RIGHT # from there to the seats
var seats: Array[Dictionary] = [] # {at, turn, kind, i: which copy, gone: how far the spectator has fallen forward, or -1 for one who sits, host}
var crowd: Array[MultiMeshInstance3D] = []
var skin: ShaderMaterial
var cameras: Array[Dictionary] = [] # {arm, head, lamp, inward}
var screens: Array[Dictionary] = [] # {needle, says, air}
var signs: Array[Node3D] = [] # APPLAUSE, lit
var follow: SpotLight3D # the light that never leaves the player
var star := Vector3.ZERO # where the cameras and the dead look: the player's head, a little late
var clock := 0.0
var placed := false
var live: Live # the show

func spot(angle: float, far: float, high := 0.0) -> Vector3:
	return middle + way.rotated(Vector3.UP, angle) * far + Vector3.UP * high

# How something at that angle is turned that looks at the stage.
func turn_at(angle: float) -> float:
	var out := way.rotated(Vector3.UP, angle)
	return atan2(out.x, out.z)

# How high the steps are at a place in the world.
func step_at(at: Vector3) -> float:
	var row := floori((((to_local(at) - middle) * Vector3(1, 0, 1)).length() - FIRST) / DEEP + 0.5)
	return STEP + RISE * mini(row, ROWS - 1) if row >= 0 else 0.0

func setup(from: Node3D, number: int, b: Arena.Mason.Site) -> void:
	arena = from
	name = "studio"
	var at := Floors.stage_of(Floors.area(arena.tower_seed, number))
	middle = Vector3(at[0].x, 0, at[0].y) * Arena.CELL
	way = Vector3.RIGHT * at[1]
	star = middle
	var d := Dressing.new({}, hash([arena.tower_seed, number, "studio"]))
	lays_stage(d)
	if b.tired(): await b.go
	await builds_seats(d, b)
	builds_rope(d)
	if b.tired(): await b.go
	await arena.builder.batch_slowly(self, d.boxes, b)
	for side: float in [-1.0, 1.0]:
		builds_crane(side * 0.99)
	hangs_camera()
	if b.tired(): await b.go
	builds_screen(middle - way * 9.8 + Vector3.UP * 3.24, turn_at(PI) + PI)
	builds_screen(spot(0, ROPE + 1.6, 3.26), turn_at(0) + PI)
	for side: float in [-1.0, 1.0]:
		builds_sign(side * 0.52)
	if not b.how.has("dark"):
		builds_lights()
	live = Live.new()
	live.dark = b.how.has("dark")
	live.studio = self
	live.arena = arena
	add_child(live)

# Boards in a circle, a pale star in the middle, and bulbs around the edge.
func lays_stage(d: Dressing) -> void:
	var wide := Floors.STAGE * Arena.CELL
	for k in 24:
		var z := (k + 0.5) * wide / 12 - wide
		d.add(Vector3(2 * sqrt(wide * wide - z * z), 0.024, wide / 12 - 0.012), middle + Vector3(0, 0.012, z), d.paint(["4c2a1e", "57321f", "452519"][k % 3], 0.35))
	for k in 5:
		var a := TAU * k / 5
		d.add(Vector3(0.42, 0.008, 1.7), middle + Vector3(sin(a) * 0.75, 0.029 + k * 0.0006, cos(a) * 0.75), d.paint("d8c48a"), Vector3(0, a, 0))
	for k in 48:
		var a := TAU * k / 48
		d.add(Vector3(wide * TAU / 48 + 0.02, 0.076, 0.16), middle + Vector3(sin(a), 0, cos(a)) * (wide + 0.04) + Vector3.UP * 0.038, d.paint("8a6420", 0.8), Vector3(0, a, 0))
		if k % 2:
			d.add(Vector3(0.08, 0.06, 0.08), middle + Vector3(sin(a), 0, cos(a)) * (wide + 0.04) + Vector3.UP * 0.1, Arena.glow(Color("ffd48a"), 3.0), Vector3(0, a, 0))

# Steps, and on each step a row of red seats that all look at the stage. In the middle an aisle, and in the aisle the host.
func builds_seats(d: Dressing, b: Arena.Mason.Site) -> void:
	var solid := []
	for row in ROWS:
		var far := FIRST + DEEP * row
		var high := STEP + RISE * row
		var parts := 12
		var each := 2 * Floors.ARC / parts
		for k in parts:
			var a := -Floors.ARC + (k + 0.5) * each
			var deep := DEEP if row < ROWS - 1 else WALL - far + DEEP / 2 # the last step goes on to the wall: a thrown player fell behind the seats, and never came out
			var at := spot(a, far + (deep - DEEP) / 2, high / 2)
			var size := Vector3(2 * (far + deep - DEEP / 2) * tan(each / 2) + 0.03, high, deep)
			if absf(spot(a, far).z - middle.z) > 14.4:
				continue
			d.add(size, at, d.paint(["1d1c22", "24232a"][(row + k) % 2] if row < ROWS - 1 else "1d1c22"), Vector3(0, turn_at(a), 0))
			d.add(Vector3(size.x, 0.03, 0.05), spot(a, far - DEEP / 2 - 0.01, high - 0.03), d.paint("8a6420", 0.8), Vector3(0, turn_at(a), 0))
			solid.append([at, size, turn_at(a)])
		var most := Floors.ARC - 0.1
		var many := int(2 * most * far / APART)
		for k in many:
			var a := -most + (k + 0.5) * 2 * most / many
			if absf(a) * far < 0.75 or absf(spot(a, far).z - middle.z) > 13.2 or row == 0 and absf(a) > 0.86:
				continue
			seat(d, Transform3D(Basis(Vector3.UP, turn_at(a)), spot(a, far, high)))
			if d.rng.randf() > EMPTY:
				seats.append({at = spot(a, far, high), turn = turn_at(a) + d.some(-0.12, 0.12), kind = d.rng.randi() % 3 + 3 * int(row >= FINE), gone = -1.0, host = false})
		if b.tired(): await b.go
	d.add(Vector3(0.95, 0.34, 0.8), spot(0, ROPE + 0.62, 0.17), d.paint("8a6420", 0.8), Vector3(0, turn_at(0), 0)) # the host's box, and the microphone at the host's mouth
	var stands := Transform3D(Basis(Vector3.UP, turn_at(0)), spot(0, ROPE + 0.62, 0.34))
	for p: Array in [[Vector3(0.09, 1.4, -0.3), Vector3(0.05, 0.05, 0.17), "3a3c42"], [Vector3(0.09, 1.42, -0.2), Vector3(0.085, 0.085, 0.085), "b8bcc2"]]:
		d.boxes.append([stands * Transform3D(Basis(Vector3.RIGHT, 0.4), p[0]), p[1], d.paint(p[2], 0.8)])
	seats.append({at = stands.origin, turn = turn_at(0), kind = 0, gone = -1.0, host = true})
	Arena.hard(self, solid)

func seat(d: Dressing, at: Transform3D) -> void:
	for p: Array in [[Vector3(0, 0.46, 0), Vector3(0.58, 0.11, 0.5), 0], [Vector3(0, 0.82, 0.28), Vector3(0.58, 0.64, 0.1), 1], [Vector3(0, 1.15, 0.28), Vector3(0.62, 0.05, 0.13), 2], [Vector3(0, 0.2, 0.05), Vector3(0.44, 0.4, 0.34), 3], [Vector3(-0.32, 0.5, 0.05), Vector3(0.07, 0.36, 0.46), 3], [Vector3(0.32, 0.5, 0.05), Vector3(0.07, 0.36, 0.46), 3]]:
		d.boxes.append([at * Transform3D(Basis(), p[0]), p[1], d.paint([VELVET[0], VELVET[1], "8a6420", "1a171b"][p[2]])])

# Brass posts with a red rope between the posts, and an invisible wall that only holds players and enemies who walk.
func builds_rope(d: Dressing) -> void:
	var posts := 13
	var each := 2 * Floors.ARC / (posts - 1)
	var fence := StaticBody3D.new()
	fence.collision_layer = Arena.FENCE
	add_child(fence)
	for k in posts:
		var a := -Floors.ARC + k * each
		for p: Array in [[0.02, 0.24, 0.05], [0.46, 0.055, 0.88], [0.93, 0.12, 0.1]]:
			d.add(Vector3(p[1], p[2], p[1]), spot(a, ROPE, p[0]), d.paint(["8a6420", "b8892f", "d8a848"][int(p[0] * 2.5)], 0.8), Vector3(0, turn_at(a), 0))
		if k == posts - 1:
			break
		for j in 6:
			var ends := []
			for t: float in [j / 6.0, (j + 1) / 6.0]:
				ends.append(spot(a, ROPE, 0.84).lerp(spot(a + each, ROPE, 0.84), t) + Vector3.DOWN * 0.26 * sin(PI * t))
			d.boxes.append([Transform3D(Basis.looking_at(ends[1] - ends[0]), (ends[0] + ends[1]) / 2), Vector3(0.06, 0.06, ends[0].distance_to(ends[1]) + 0.02), d.paint("7a1420")])
		var wall := Arena.box_shape(Vector3(2 * ROPE * tan(each / 2) + 0.1, 4.0, 0.16), spot(a + each / 2, ROPE, 2.0))
		wall.rotation.y = turn_at(a + each / 2)
		fence.add_child(wall)
	for side: float in [-1.0, 1.0]: # and beside the seats
		var wall := Arena.box_shape(Vector3(0.16, 4.0, 8.4), spot(side * Floors.ARC, ROPE + 4.2, 2.0))
		wall.rotation.y = turn_at(side * Floors.ARC)
		fence.add_child(wall)

# A camera: the box, the lens with a hood, a handle, and the red lamp that says who is on air.
func camera() -> Dictionary:
	var head := Node3D.new()
	var d := Dressing.new({}, 1)
	for p: Array in [[Vector3(0, 0, 0.05), Vector3(0.3, 0.34, 0.6), "26272d"], [Vector3(0, 0.02, -0.34), Vector3(0.22, 0.22, 0.2), "0e0e11"], [Vector3(0, 0.02, -0.48), Vector3(0.36, 0.28, 0.1), "17181c"], [Vector3(0, 0.02, -0.535), Vector3(0.2, 0.16, 0.012), "3a5a78"],
			[Vector3(0, 0.23, 0.08), Vector3(0.05, 0.05, 0.4), "3a3c42"], [Vector3(-0.19, 0.06, 0.24), Vector3(0.08, 0.16, 0.2), "3a3c42"], [Vector3(0.16, -0.05, 0.1), Vector3(0.012, 0.14, 0.3), "c8403a"]]:
		d.add(p[1], p[0], d.paint(p[2], 0.4))
	Arena.batch(head, d.boxes)
	var lamp := Arena.mesh_box(Vector3(0.1, 0.09, 0.1), Arena.glow(Color("ff1a10"), 5), Vector3(0, 0.3, -0.12))
	head.add_child(lamp)
	add_child(head)
	return {head = head, lamp = lamp}

# On the end of a long arm that swings after the player. The base stands behind the rope.
func builds_crane(angle: float) -> void:
	var base := Node3D.new()
	base.position = spot(angle, ROPE + 0.75)
	base.rotation.y = turn_at(angle)
	add_child(base)
	var d := Dressing.new({}, 2)
	d.add(Vector3(0.95, 0.16, 0.95), Vector3(0, 0.08, 0), d.paint("2a2b31", 0.5))
	d.add(Vector3(0.16, 1.5, 0.16), Vector3(0, 0.85, 0), d.paint("6a6d74", 0.8))
	for k in 3:
		d.add(Vector3(0.4, 0.1, 0.4), Vector3(0, 0.22 + k * 0.105, 0), d.paint("17181c", 0.4))
	Arena.batch(base, d.boxes)
	var arm := Node3D.new()
	arm.position.y = 1.62
	base.add_child(arm)
	var a := Dressing.new({}, 3)
	a.add(Vector3(0.12, 0.16, 5.0), Vector3(0, 0, -1.3), a.paint("55585f", 0.8))
	for k in 9: # struts under the beam
		a.add(Vector3(0.05, 0.3, 0.05), Vector3(0, -0.14, 0.9 - k * 0.5), a.paint("3a3c42", 0.8), Vector3(0.7 if k % 2 else -0.7, 0, 0))
	a.add(Vector3(0.06, 0.06, 4.6), Vector3(0, -0.27, -1.2), a.paint("55585f", 0.8))
	a.add(Vector3(0.44, 0.44, 0.34), Vector3(0, -0.04, 1.2), a.paint("17181c", 0.4)) # the weight at the other end
	Arena.batch(arm, a.boxes)
	var c := camera()
	c.merge({arm = arm, base = base, long = 3.95, hangs = -0.42})
	cameras.append(c)

# And one under the ceiling on the other side of the stage.
func hangs_camera() -> void:
	var c := camera()
	add_child(Arena.mesh_box(Vector3(0.07, 0.42, 0.07), Arena.matte(Color("3a3c42")), spot(PI, 6.6, 3.8)))
	c.merge({arm = null, at = spot(PI, 6.6, 3.36)})
	cameras.append(c)

# --- The screens ---

func label(on: Node3D, text: String, at: Vector3, big: float, color: String, wide := 0.0) -> Label3D:
	var s := Label3D.new()
	s.text = text
	s.font_size = 40
	s.outline_size = 10
	s.pixel_size = big
	s.modulate = Color(color)
	s.position = at
	s.double_sided = false
	if wide:
		s.width = wide / big
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		s.line_spacing = -12
	s.add_to_group("writing")
	on.add_child(s)
	return s

# ON AIR, a needle from BOO to ROAR, and what the show thinks of the player. Hangs from two rods.
func builds_screen(at: Vector3, turn: float) -> void:
	var s := Node3D.new()
	s.position = at
	s.rotation.y = turn
	add_child(s)
	var d := Dressing.new({}, 4)
	d.add(Vector3(WIDE.x, WIDE.y, 0.16), Vector3.ZERO, d.paint("121216", 0.4))
	for y: float in [-1.0, 1.0]:
		d.add(Vector3(WIDE.x + 0.08, 0.07, 0.24), Vector3(0, y * WIDE.y / 2, 0), d.paint("b8892f", 0.8))
		d.add(Vector3(0.07, WIDE.y, 0.24), Vector3(y * WIDE.x / 2, 0, 0), d.paint("b8892f", 0.8))
		d.add(Vector3(0.05, 0.5, 0.05), Vector3(y * 1.9, WIDE.y / 2 + 0.2, 0), d.paint("3a3c42", 0.8))
	d.add(Vector3(2.0, 1.16, 0.02), Vector3(-1.42, 0, 0.085), Arena.glow(Color("d9cba0"), 0.55)) # the paper behind the needle
	for k in 13:
		var a := lerpf(-NEEDLE, NEEDLE, k / 12.0)
		var hot := Color("35506a").lerp(Color("c8321e"), k / 12.0)
		d.add(Vector3(0.05 if k % 3 else 0.08, 0.13 if k % 3 else 0.22, 0.015), Vector3(-1.42 + sin(a) * 0.93, -0.5 + cos(a) * 0.93, 0.1), Arena.glow(hot, 0.7), Vector3(0, 0, -a))
	for k in 20: # bulbs along the top
		d.add(Vector3(0.09, 0.09, 0.06), Vector3(lerpf(-WIDE.x / 2 + 0.16, WIDE.x / 2 - 0.16, k / 19.0), WIDE.y / 2, 0.13), Arena.glow(Color("ffd48a"), 2.6))
	Arena.batch(s, d.boxes)
	label(s, "BOO", Vector3(-2.18, -0.42, 0.11), 0.0042, "35506a")
	label(s, "ROAR", Vector3(-0.68, -0.42, 0.11), 0.0042, "c8321e")
	var needle := Node3D.new()
	needle.position = Vector3(-1.42, -0.5, 0.12)
	s.add_child(needle)
	needle.add_child(Arena.mesh_box(Vector3(0.035, 0.9, 0.012), Arena.glow(Color("1a1512"), 0.2), Vector3(0, 0.43, 0)))
	needle.add_child(Arena.mesh_box(Vector3(0.16, 0.16, 0.02), Arena.matte(Color("8a6420")), Vector3.ZERO))
	var air := Node3D.new()
	s.add_child(air)
	air.add_child(Arena.mesh_box(Vector3(1.3, 0.36, 0.03), Arena.glow(Color("ff2a1a"), 1.9), Vector3(1.62, 0.38, 0.09)))
	label(air, "ON AIR", Vector3(1.62, 0.375, 0.12), 0.0084, "2a0402").outline_size = 0
	screens.append({needle = needle, says = label(s, "STAND BY", Vector3(1.08, -0.2, 0.11), 0.0078, "ffe9b0", 2.55), air = air})

# A sign that tells the audience to clap. Dark until then.
func builds_sign(angle: float) -> void:
	var s := Node3D.new()
	s.position = spot(angle, ROPE - 0.4, 3.42)
	s.rotation.y = turn_at(angle)
	add_child(s)
	s.add_child(Arena.mesh_box(Vector3(2.1, 0.52, 0.18), Arena.matte(Color("17181c"))))
	for x: float in [-0.8, 0.8]:
		s.add_child(Arena.mesh_box(Vector3(0.05, 0.36, 0.05), Arena.matte(Color("3a3c42")), Vector3(x, 0.42, 0)))
	var lit := Node3D.new()
	s.add_child(lit)
	lit.add_child(Arena.mesh_box(Vector3(1.98, 0.42, 0.2), Arena.glow(Color("ffc23a"), 2.2)))
	for back: float in [0.0, PI]: # the audience reads the sign, and the player on the stage does, too
		for on: Node3D in [s, lit]:
			var word := label(on, "APPLAUSE", Vector3(0, 0, 0.115 if on == lit else 0.1).rotated(Vector3.UP, back), 0.0088, "2a1808" if on == lit else "4a4a50")
			word.rotation.y = back
			word.outline_size = 0
	lit.hide()
	signs.append(lit)

# --- The light ---

func builds_lights() -> void:
	for k in 4: # four colours on the stage, straight through the smoke
		var a := TAU * (k + 0.5) / 4
		var from := middle + Vector3(sin(a), 0, cos(a)) * 4.6 + Vector3.UP * 3.72
		var lamp := beam(Color(["ffe2b0", "ff5a9a", "ffe2b0", "5a9aff"][k]), 7.5, 34, 8.0 if k % 2 else 10.0)
		lamp.light_volumetric_fog_energy = 1.2
		lamp.position = from
		lamp.look_at_from_position(from, middle - Vector3(sin(a), 0, cos(a)) * 1.2, Vector3.UP)
		add_child(lamp)
		add_child(Arena.mesh_box(Vector3(0.36, 0.36, 0.36), Arena.matte(Color("17181c")), from + Vector3.UP * 0.12))
	for side: float in [-0.5, 0.5]: # lamps at the feet of the first row: the light comes from below, as on no living face
		add_child(Arena.lamp_of(Color("ff9a5a"), 4.4, 1.3, spot(side, ROPE + 0.2, 0.35)))
		add_child(Arena.lamp_of(Color("8a7aff"), 4.4, 1.0, spot(side * 1.1, FIRST + DEEP * 2, 3.3)))
	follow = beam(Color("fff6e0"), 34.0, 6.5, 14.0)
	follow.light_volumetric_fog_energy = 0.35 # or the player only sees white fog where the audience sits
	follow.position = spot(0.75, FIRST + DEEP * 1.5, 3.85)
	add_child(follow)

func beam(color: Color, far: float, wide: float, bright: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.add_to_group("bare") # no shadows: such lamps move, or many stand together
	lamp.light_color = color
	lamp.spot_range = far
	lamp.spot_angle = wide
	lamp.light_energy = bright
	return lamp

# --- The dead ---

static func looking() -> ShaderMaterial: # also for warmup.gd
	return Arena.shaded(LOOK)

func fills_seats() -> void:
	skin = looking()
	for k in Horde.KINDS.size() * 2:
		var here := seats.filter(func(s: Dictionary) -> bool: return s.kind == k)
		var copies := Arena.many_of(Horde.made[[k % 3, 1 + k / 3]], maxi(here.size(), 1), "custom")
		for i in here.size():
			here[i].i = i
			copies.set_instance_transform(i, Transform3D(Basis(Vector3.UP, here[i].turn), here[i].at))
			copies.set_instance_custom_data(i, Color(seats.find(here[i]) + 1, 0, 0, float(here[i].host)))
		var all := Arena.drawn(copies, skin)
		all.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		all.layers = Arena.SEEN | 1
		add_child(all)
		crowd.append(all)

func _process(delta: float) -> void:
	if not placed: # also on a floor in the dark, where no camera follows the player
		placed = true
		star = to_global(middle + Vector3.UP * 1.3)
		for c in cameras:
			aims(c, 9.0)
	if not crowd:
		if Horde.made.get([0, 2]) == null:
			Horde.prepare()
		if range(Horde.KINDS.size() * 2).all(func(k: int) -> bool: return Horde.made.get([k % 3, 1 + k / 3]) != null):
			fills_seats()
		return
	if not arena.player.is_inside_tree():
		return
	clock += delta
	for s in seats: # a spectator who has been shot falls forward
		if s.gone >= 0 and s.gone < 1:
			s.gone = minf(s.gone + delta * 3.2, 1)
			crowd[s.kind].multimesh.set_instance_custom_data(s.i, Color(seats.find(s) + 1, smoothstep(0, 1, s.gone), float(s.head), 0))
	var eyes: Vector3 = arena.player.camera.global_position
	var near := eyes.distance_to(global_transform * middle) < 34 and absf(eyes.y - global_position.y) < 5
	if follow:
		follow.visible = near and live.on
	if not near:
		return
	star = star.lerp(eyes + Vector3.DOWN * 0.25, 1 - exp(-delta * 5))
	for c in cameras if follow else []: # no camera has power in the dark
		aims(c, delta)
	if follow:
		follow.look_at(star + Vector3.DOWN * 0.5)
	for s in screens:
		s.needle.rotation.z = lerpf(s.needle.rotation.z, NEEDLE * (1 - 2 * live.mood) + 0.03 * sin(clock * 21) * live.claps, 1 - exp(-delta * 6))
	skin.set_shader_parameter("now", clock)
	skin.set_shader_parameter("claps", live.claps)
	skin.set_shader_parameter("boos", live.boos)
	skin.set_shader_parameter("cheers", live.cheers)
	skin.set_shader_parameter("star", star)

# The arm swings after the player, slowly, and the camera on the end turns faster than the arm.
func aims(c: Dictionary, delta: float) -> void:
	var from: Vector3 = c.at if not c.arm else Vector3.ZERO
	if c.arm:
		var to: Vector3 = c.base.to_local(star) * Vector3(1, 0, 1)
		var wants := clampf(atan2(-to.x, -to.z), -1.0, 1.0)
		if absf(c.arm.rotation.y - wants) > 0.27 and Time.get_ticks_msec() - arena.heard.get("camera_arm", -2000) > 1350:
			arena.play("camera_arm", c.head.global_position, randf_range(0.82, 1.07))
		c.arm.rotation.y = lerp_angle(c.arm.rotation.y, wants, 1 - exp(-delta * 1.3))
		c.arm.rotation.x = 0.27 + 0.05 * sin(clock * 0.6 + c.base.position.x)
		from = to_local(c.arm.to_global(Vector3(0, c.hangs, -c.long)))
	c.head.position = from
	var look: Vector3 = star - c.head.global_position
	if look.length() > 0.8 and absf(look.normalized().y) < 0.95:
		c.head.global_basis = c.head.global_basis.orthonormalized().slerp(Basis.looking_at(look), 1 - exp(-delta * 4)).orthonormalized()
	c.lamp.visible = live != null and live.on
