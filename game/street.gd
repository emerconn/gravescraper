extends Node3D
# What lies at the foot of the tower, 120 metres and more below: parked cars, street lamps, the stalls of a night market. And everybody
# and everything that goes over the edge, whatever the cause: the bodies fall, turning, smaller and smaller, for four or five seconds, and then
# the bodies hit something. A car's roof caves in and the car's lights go on blinking, a lamp goes out, an awning tears. The damage stays.
# So the more enemies the player has thrown down there, the more blinks when the player looks over the edge. Cars that were hit on an earlier floor
# are still wrecks, but silent. A zombie that hangs on a ledge instead, or climbs back up, belongs to debt.gd.
# Two draw calls: everything solid is boxes in one multimesh, and light on the ground in another. The street is part of the city (city.gd).

const Arena := preload("res://game/arena.gd")
const Kaboom := preload("res://game/kaboom.gd")
const ROADS := [41.0, 57.0] # metres from the middle of the tower: between the two numbers is a street (STREETS in city.gd)
const ROW := 13.0 # from one row of parked cars to the next
const SPOT := 3.2 # and from one car to the next
const CLEAR := 1.4 # metres that everything keeps from the walls of the tower
const LAMPS := 15.0
const FALLS := {pull = 14.0, most = 39.0} # metres a second², and how fast bodies fall in the end
const AT_ONCE := 9 # falling, that you can see
const LIE := 44 # bodies down there, before the oldest goes
const PER_BODY := 13 # boxes: the body and the blood
const AIMS := 8.5 # metres: the nearest thing worth hitting this close to where a body would land is where the body lands
const RINGS := 16.0 # seconds a car can be heard anywhere on the roof. then six more by the edge facing the car
const PASSES := 46.0 # metres below the player, while the player looks: until then the enemy's real body falls, and takes along any zombie that climbs there (debt.gd)

const BOXES := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
varying vec3 at;
varying vec3 way;
varying flat vec4 tint;
varying flat vec4 look; // when the box blinks, whether the box blinks, which light the box is, and how much light falls on the box
""" + Kaboom.NOISE + Kaboom.LOOK + """
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	tint = COLOR;
	look = INSTANCE_CUSTOM;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
void fragment() {
	float power_on = lit(at.xz) * (1.0 - glare * 0.8);
	float face = way.y > 0.5 ? 1.0 : 0.45 + 0.2 * abs(way.x);
	vec3 color = tint.rgb * face * (0.07 + look.w * power_on) + tint.rgb * (vec3(1.5, 0.42, 0.1) * fire * 0.4 + vec3(5.0, 3.6, 2.2) * glare) * face;
	float alarm = max(look.y, step(1.0, front) * passed(at.xz) * step(0.15, fire)); // the blast sets all alarms off
	float blinks = step(0.5, fract(TIME * (1.2 + look.x * 0.5) + look.x * 7.0));
	if (look.z > 2.5) { color = tint.rgb * (0.06 + 2.6 * power_on); }
	else if (look.z > 1.5) { color = mix(tint.rgb * 0.12, vec3(3.2, 3.0, 2.4), alarm * (1.0 - blinks)); }
	else if (look.z > 0.5) { color = mix(tint.rgb * 0.12, vec3(4.2, 1.7, 0.1), alarm * blinks); }
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	ALBEDO = through_air(color, eye, normalize(to), length(to));
	ALBEDO = to_light(ALBEDO);
}
"""
const LIGHT := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 at;
varying vec2 spot;
varying flat vec4 tint;
varying flat vec4 look;
""" + Kaboom.NOISE + Kaboom.LOOK + """
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot = UV * 2.0 - 1.0;
	tint = COLOR;
	look = INSTANCE_CUSTOM;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
void fragment() {
	float cells = look.z > 0.5 ? 14.0 : 9.0;
	vec2 p = (floor(spot * cells) + 0.5) / cells; // in blocks
	float far = length(p);
	float alarm = max(look.y, step(1.0, front) * passed(at.xz) * step(0.15, fire));
	float blinks = step(0.5, fract(TIME * (1.2 + look.x * 0.5) + look.x * 7.0));
	float much = smoothstep(1.0, 0.1, far);
	if (look.z > 1.5) { // two beams, in front of a car
		much = smoothstep(1.0, -0.6, p.y) * smoothstep(0.55 + 0.35 * p.y, 0.1, abs(abs(p.x) - 0.3)) * alarm * (1.0 - blinks);
	} else if (look.z > 0.5) {
		much *= much * alarm * (0.15 + 0.85 * blinks);
	} else {
		much *= much * lit(at.xz) * (1.0 - glare);
	}
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	float long = length(to);
	float left = exp(-long * thick * 0.7);
	if (front > 0.0 && front < 1500.0) { left *= wall(eye, to / long, long).a; }
	ALBEDO = tint.rgb * much * left;
	ALPHA = 1.0;
	ALBEDO = to_light(ALBEDO);
}
"""
const PAINTS := ["d8a010", "d8a010", "d8a010", "c8ccd0", "9aa2a8", "1c2024", "2a3038", "7a1614", "1c3a6a", "e4e4e0", "33443a"] # one in four is a taxi
const STRIPES := [["b01c1c", "e8e0d0"], ["1c5a8a", "e8e0d0"], ["1c7a4a", "e8dcc0"], ["c86a14", "f0e4c8"]]
const CLOTHES := {walker = ["7f9a68", "4a5f70", "2c3340"], runner = ["d8cfae", "b0541c", "3a2c28"], spitter = ["9ab054", "5a6a34", "38402a"], host = ["b8937c", "6e3440", "3c2a30"], brute = ["8f7a66", "5c3a2c", "2e2420"]} # skin, shirt and trousers

var arena: Node3D
var middle := Vector3.ZERO
var ground := 0.0
var boxes := MultiMeshInstance3D.new()
var lights := MultiMeshInstance3D.new()
var spots: Array[Dictionary] = [] # everything one can land on
var all := [] # while the street is being built: [transform, colour, look]
var glows := []
var falling: Array[Dictionary] = []
var air := Node3D.new() # the bodies on the way down: real nodes, so the bodies lean along with the city (city.gd). All places in here are the city's
var bodies := 0 # so far
var first_body := 0 # the box where the bodies begin
var fell := 0 # so many bodies have been on the way down here
var walls: Array[Rect2] = [] # of the tower, down there
var bright: Array[Dictionary] = [] # the lamps and the stalls
var todo := 0 # spots that don't know yet whether the tower stands on the spot
var near_boxes := [] # towers next to ours
var wreck := PackedVector2Array() # where a fallen tower lies (topple.gd)

func setup(from: Node3D, city: Node3D) -> void:
	arena = from
	add_child(air)
	middle = city.middle
	ground = city.STREET
	boxes.material_override = city.shaded(BOXES, {})
	lights.material_override = city.shaded(LIGHT, {})
	lights.sorting_offset = -100
	for mesh: MultiMeshInstance3D in [boxes, lights]:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000) # always drawn, or the street needs another shader the first time the player looks down
		add_child(mesh)
		city.inks.append(mesh.material_override)
	lay_down(city)

# The whole street, for this tower. The numbers of the spots mean the same for every player on the tower.
func lay_down(city: Node3D) -> void:
	for f in falling:
		if f.node:
			f.node.queue_free()
	falling.clear()
	fell = 0
	spots.clear()
	near_boxes.clear()
	wreck.clear()
	boxes.multimesh = null
	bodies = 0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["street", arena.tower_seed])
	lay_out(rng)
	first_body = all.size()
	for i in LIE * PER_BODY:
		all.append([Transform3D(Basis.from_scale(Vector3.ZERO), middle), Color.BLACK, Color(0, 0, 0, 0)])
	boxes.multimesh = pile(all, BoxMesh.new())
	boxes.multimesh.visible_instance_count = first_body
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	lights.multimesh = pile(glows, plane)
	for b: Array in city.list:
		if Vector2(b[1].x - middle.x, b[1].z - middle.z).length() < 150:
			near_boxes.append([b[1], b[0] / 2, b[2], Vector2(b[0].x, b[0].z).length() / 2])
	all = []
	glows = []

static func pile(from: Array, mesh: Mesh) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = from.size()
	for i in from.size():
		m.set_instance_transform(i, from[i][0])
		m.set_instance_color(i, from[i][1])
		m.set_instance_custom_data(i, from[i][2])
	return m

# --- What's there ---

func lay_out(rng: RandomNumberGenerator) -> void:
	var lot: float = ROADS[0] - 3.0
	var z := -lot
	while z < lot: # rows of cars with a lane between the rows, lamps in the lanes, and here and there a market stall
		var x := -lot
		while x < lot:
			var roll := rng.randf()
			if roll < 0.075:
				add_stall(Vector3(x + 1.4, 0, z), rng)
				x += SPOT
			elif roll < 0.72:
				add_car(Vector3(x, 0, z), (0.0 if rng.randf() < 0.7 else PI) + rng.randf_range(-0.05, 0.05), rng)
			x += SPOT
		x = -lot + 4
		while x < lot:
			add_lamp(Vector3(x + rng.randf_range(-1, 1), 0, z + ROW / 2))
			x += LAMPS
		z += ROW
	for side in 4: # and at the kerbs of the four streets
		for kerb: float in [ROADS[0] + 1.3, ROADS[1] - 1.3]:
			var along := -ROADS[1]
			while along < ROADS[1]:
				if rng.randf() < 0.5 and (absf(along) < ROADS[0] - 3): # not where the streets cross
					add_car(Vector3(along, 0, kerb).rotated(Vector3.UP, side * PI / 2), side * PI / 2 + PI / 2 * (1 if kerb < 50 else -1), rng)
				along += 6.4
	bright = spots.filter(func(s: Dictionary) -> bool: return s.kind != "car")
	for s in spots:
		shine_on(s)

func add_box(size: Vector3, at: Transform3D, off: Vector3, paint: Color, light := 0.0, blink := 0.0) -> void:
	all.append([at * Transform3D(Basis.from_scale(size), off), paint, Color(blink, 0, light, 0.4)])

func new_spot(kind: String, at: Vector3, turn: float) -> Dictionary:
	var here := Transform3D(Basis(Vector3.UP, turn), Vector3(middle.x, ground, middle.z) + at)
	var s := {kind = kind, i = spots.size(), at = here, first = all.size(), many = 0, glow = glows.size(), glow_many = 0, hits = 0, aimed = 0, alarm = -1.0, hidden = false, lit = 0.4, blink = 0.0}
	spots.append(s)
	return s

func done(s: Dictionary) -> void:
	s.many = all.size() - s.first
	s.glow_many = glows.size() - s.glow
	s.boxes = all.slice(s.first).map(func(b: Array) -> Array: return b.duplicate())
	s.lights = glows.slice(s.glow).map(func(b: Array) -> Array: return b.duplicate())

func add_glow(at: Transform3D, off: Vector3, size: Vector2, paint: Color, kind := 0.0, blink := 0.0) -> void:
	glows.append([at * Transform3D(Basis.from_scale(Vector3(size.x, 1, size.y)), off), paint, Color(blink, 0, kind, 0)])

func add_car(at: Vector3, turn: float, rng: RandomNumberGenerator) -> void:
	var s := new_spot("car", at, turn)
	var k: Transform3D = s.at
	var which := rng.randi() % PAINTS.size()
	var paint := Color(PAINTS[which])
	var van := which > 6 and rng.randf() < 0.35
	var long := 5.9 if van else 5.0
	s.blink = rng.randf()
	s.high = 2.5 if van else 1.6
	add_box(Vector3(2.2, 0.75, long), k, Vector3(0, 0.7, 0), paint)
	if van:
		add_box(Vector3(2.1, 1.3, long * 0.7), k, Vector3(0, 1.72, 0.7), paint.lightened(0.05))
		add_box(Vector3(1.9, 0.8, 0.3), k, Vector3(0, 1.5, -1.5), Color("0c1216"))
	else:
		add_box(Vector3(1.9, 0.55, long * 0.56), k, Vector3(0, 1.3, 0.25), Color("0c1216"))
		add_box(Vector3(1.7, 0.1, long * 0.32), k, Vector3(0, 1.62, 0.3), paint)
	if which < 3: # what makes a taxi
		add_box(Vector3(0.9, 0.24, 0.35), k, Vector3(0, 1.8, 0.2), Color("fff0b0"), 3.0)
	for side: float in [-0.75, 0.75]:
		add_box(Vector3(0.6, 0.34, 0.24), k, Vector3(side, 0.75, -long / 2), Color("d8d8cc"), 2.0, s.blink)
		add_box(Vector3(0.6, 0.34, 0.24), k, Vector3(side, 0.8, long / 2), Color("a01810"), 1.0, s.blink)
		add_box(Vector3(0.4, 0.3, 0.5), k, Vector3(side * 1.36, 0.82, -long / 2 + 0.3), Color("8a4a10"), 1.0, s.blink)
	add_glow(k, Vector3(0, 0.2, 0), Vector2(30, 30), Color(0.95, 0.35, 0.02), 1.0, s.blink)
	add_glow(k, Vector3(0, 0.26, -long / 2 - 8), Vector2(10, 17), Color(1.1, 1.0, 0.8), 2.0, s.blink)
	done(s)

func add_lamp(at: Vector3) -> void:
	var s := new_spot("lamp", at, 0)
	var k: Transform3D = s.at
	s.high = 7.0
	add_box(Vector3(0.24, 7, 0.24), k, Vector3(0, 3.5, 0), Color("3a4046"))
	add_box(Vector3(0.7, 0.3, 2.6), k, Vector3(0, 7, 0), Color("ffce80"), 3.0)
	add_glow(k, Vector3(0, 0.14, 0), Vector2(19, 19), Color(0.62, 0.36, 0.13))
	done(s)

func add_stall(at: Vector3, rng: RandomNumberGenerator) -> void:
	var s := new_spot("stall", at, 0.0)
	var k: Transform3D = s.at
	var paints: Array = STRIPES[rng.randi() % STRIPES.size()]
	s.high = 3.0
	for n in 8: # the awning, in stripes that hang down to both sides
		for side: float in [-1, 1]:
			var strip := k * Transform3D(Basis(Vector3.RIGHT, side * 0.22), Vector3(-2.45 + n * 0.7, 3.0, side * 1.05))
			add_box(Vector3(0.7, 0.08, 2.2), strip, Vector3.ZERO, Color(paints[n % 2]))
	for x: float in [-2.6, 2.6]:
		for y: float in [-1.9, 1.9]:
			add_box(Vector3(0.12, 2.7, 0.12), k, Vector3(x, 1.35, y), Color("6a5a48"))
	add_box(Vector3(4.6, 0.9, 1.2), k, Vector3(0, 0.45, 0), Color("6b4424"))
	add_glow(k, Vector3(0, 0.16, 0), Vector2(15, 14), Color(0.85, 0.42, 0.12))
	done(s)

# How much of all that light falls on the spot.
func shine_on(s: Dictionary) -> void:
	var much := 0.22
	for l in bright:
		if not l.hits and not l.hidden and l != s:
			much += 0.75 * pow(clampf(1 - l.at.origin.distance_to(s.at.origin) / 11, 0, 1), 1.4)
	s.lit = minf(much + (0.75 if s.kind == "stall" and not s.hits else 0.0), 1.3)
	for k: int in s.many:
		var b: Array = s.boxes[k]
		b[2].a = s.lit
		if boxes.multimesh:
			boxes.multimesh.set_instance_custom_data(s.first + k, b[2])
		else:
			all[s.first + k][2] = b[2]

# The tower stands in another place on every floor, because the floors do. What would be in the tower's walls isn't there.
func make_way(plan: Array) -> void:
	walls.assign(plan)
	todo = spots.size() * 2
	for s in spots:
		s.alarm = -1.0 # the cars go on blinking, but the horns are done for

# A tower has fallen across the street: what stood there is gone, and nobody lands on the side of a tower that isn't there any more.
func lies_on(from: Vector3, way: Vector3, long: float, wide: float) -> void:
	var a := Vector2(from.x, from.z)
	var to := Vector2(way.x, way.z)
	var aside := to.orthogonal() * wide
	wreck = PackedVector2Array([a - to * wide + aside, a + to * long + aside, a + to * long - aside, a - to * wide - aside])
	near_boxes = near_boxes.filter(func(b: Array) -> bool: return b[0].y < ground + 40 or not Geometry2D.is_point_in_polygon(Vector2(b[0].x, b[0].z), wreck))
	todo = spots.size() * 2

# A few in each step: first what's in the tower's walls, and then how much light that leaves.
func look_after(s: Dictionary) -> void:
	if todo < spots.size():
		if not s.hidden:
			shine_on(s)
		return
	var at := Vector2(s.at.origin.x, s.at.origin.z)
	var wide := CLEAR + (2.4 if s.kind != "lamp" else 0.2)
	var hidden := walls.any(func(r: Rect2) -> bool: return r.grow(wide).has_point(at)) or Geometry2D.is_point_in_polygon(at, wreck)
	if hidden != s.hidden:
		s.hidden = hidden
		show_spot(s)

func show_spot(s: Dictionary) -> void:
	var none := Transform3D(Basis.from_scale(Vector3.ZERO), s.at.origin)
	for k: int in s.many:
		boxes.multimesh.set_instance_transform(s.first + k, s.boxes[k][0] if not s.hidden else none)
		boxes.multimesh.set_instance_color(s.first + k, s.boxes[k][1])
		boxes.multimesh.set_instance_custom_data(s.first + k, s.boxes[k][2])
	for k: int in s.glow_many:
		lights.multimesh.set_instance_transform(s.glow + k, s.lights[k][0] if not s.hidden else none)
		lights.multimesh.set_instance_color(s.glow + k, s.lights[k][1])
		lights.multimesh.set_instance_custom_data(s.glow + k, s.lights[k][2])

# --- Who falls ---

# An enemy has gone over the edge, dead or alive, and is on the way down. The machine that owns the enemy says where the body will land.
func takes(e: CharacterBody3D) -> void:
	if e.pieces.size() < 11 or e.giant or e.follows: # a friend's doing, so we'll be told
		return
	var at: Vector3 = e.parts[0].global_position if e.parts else e.position + Vector3.UP * 0.9
	var speed: Vector3 = e.parts[0].linear_velocity if e.parts else e.velocity
	at = arena.lean.out_of(at) # your floor may lean, or hang from a crane somewhere else
	speed = arena.lean.laid.basis.inverse() * speed
	var to := where(at, speed)
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("plunge", [e.tag, at, speed, to.i, to.at, float(to.secs), e.health > 0])
	drops(e, at, speed, to, e.health > 0)

# Where the fall ends: {i, at, secs}. i is what the body lands on, -1 for the ground and -2 for the side of another tower.
func where(at: Vector3, speed: Vector3) -> Dictionary:
	var flat := (speed * Vector3(1, 0, 1)).limit_length(30)
	var secs := time_to(at.y, speed.y)
	if flat.length() > 9 and not arena.city.kaboom.sweeping(): # and not twenty bodies at once
		var a := Vector2(at.x, at.z)
		var maybe := near_boxes.filter(func(b: Array) -> bool:
			var c := Vector2(b[0].x, b[0].z)
			return Geometry2D.get_closest_point_to_segment(c, a, a + Vector2(flat.x, flat.z) * secs).distance_to(c) < b[3])
		var p := at
		var v := maxf(-speed.y, 0)
		for n in int(secs / 0.1):
			v = minf(v + FALLS.pull * (1 - pow(v / FALLS.most, 2)) * 0.1, FALLS.most)
			p += (flat + Vector3.DOWN * v) * 0.1
			for b: Array in maybe:
				var off: Vector3 = (p - b[0]).rotated(Vector3.UP, -b[2])
				if absf(off.x) < b[1].x and absf(off.y) < b[1].y and absf(off.z) < b[1].z:
					return {i = -2, at = p - flat * 0.1, secs = (n + 1) * 0.1}
	var end := at + flat * secs * 0.8
	end.y = ground
	var best := -1
	var least := AIMS
	for s in spots:
		if s.hidden:
			continue
		var far: float = Vector2(s.at.origin.x - end.x, s.at.origin.z - end.z).length() + (3.5 if s.hits or s.aimed else 0.0) + (1.5 if s.kind == "lamp" else 0.0)
		if far < least:
			least = far
			best = s.i
	if best >= 0:
		end = spots[best].at.origin
		secs = time_to(at.y - spots[best].high, speed.y)
	else: # not into our own walls
		for r in walls:
			if r.grow(1.0).has_point(Vector2(end.x, end.z)):
				end = Vector3(at.x, ground, at.z) + flat.normalized() * 1.5
				break
	return {i = best, at = end, secs = secs}

func time_to(high: float, speed: float) -> float:
	var y := high
	var v := maxf(-speed, 0)
	var secs := 0.0
	while y > ground and secs < 30:
		v = minf(v + FALLS.pull * (1 - pow(v / FALLS.most, 2)) * 0.05, FALLS.most)
		y -= v * 0.05
		secs += 0.05
	return secs

func drops(e: CharacterBody3D, at: Vector3, speed: Vector3, to: Dictionary, alive: bool) -> void:
	var f := {t = 0.0, secs = maxf(to.secs, 0.1), from = at, to = to.at, i = to.i, at = at, v = maxf(-speed.y, 0), kind = e.kind, alive = alive, node = null,
		axis = Vector3(randfn(0, 1), randfn(0, 0.5), randfn(0, 1)).normalized(), spin = randf_range(2.0, 4.5), skin = e.skin, body = e if e.goes_down and e.parts else null, small = at.y}
	fell += 1
	if f.body:
		if alive:
			arena.play("long_drop", at, e.throat * (0.74 if e.kind == "host" else 1.0), 0, e.parts[0])
	elif falling.filter(func(o: Dictionary) -> bool: return o.node != null).size() < AT_ONCE:
		f.node = figure(e, at)
		e.skin.emission = Color("b9b8a0")
		if alive:
			arena.play("long_drop", at, e.throat * (0.74 if e.kind == "host" else 1.0), 0, f.node)
	falling.append(f)
	if f.i >= 0 and f.i < spots.size():
		spots[f.i].aimed += 1 # the next one gets another

# What the player sees of the falling body: the same pieces as now, without any of the rest.
func figure(e: CharacterBody3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	air.add_child(node)
	var into: Transform3D = Transform3D(Basis.IDENTITY, -at) * arena.lean.laid.affine_inverse()
	for piece: Dictionary in e.pieces:
		if piece.has("gone") or not is_instance_valid(piece.mesh):
			continue
		var m := MeshInstance3D.new()
		m.mesh = piece.mesh.mesh
		m.material_override = e.skin
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.transform = into * piece.mesh.global_transform
		node.add_child(m)
		if e.pieces.find(piece) == 1:
			for eye: MeshInstance3D in e.eyes:
				if is_instance_valid(eye) and eye.visible:
					var lit := MeshInstance3D.new()
					lit.mesh = eye.mesh
					lit.material_override = eye.material_override
					lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					lit.transform = into * eye.global_transform
					node.add_child(lit)
	return node

func _physics_process(delta: float) -> void:
	for k in mini(todo, 10):
		todo -= 1
		look_after(spots[todo % spots.size()])
	for f: Dictionary in falling.duplicate():
		if f.body and follows(f):
			continue
		f.t += delta
		f.v = minf(f.v + FALLS.pull * (1 - pow(f.v / FALLS.most, 2)) * delta, FALLS.most)
		var u: float = clampf(f.t / f.secs, 0, 1)
		f.at = Vector3(lerpf(f.from.x, f.to.x, u), f.at.y - f.v * delta, lerpf(f.from.z, f.to.z, u))
		if f.node:
			f.node.position = f.at
			f.node.rotate(f.axis, f.spin * delta)
			f.skin.emission_energy_multiplier = 1.0 * smoothstep(0, 0.4, u) # paler the further down, or the player would lose the body in the dark
			f.node.scale = Vector3.ONE * bigger(f.small - f.at.y, u)
		if u >= 1:
			falling.erase(f)
			arena.only_here(lands.bind(f))
	for s in spots:
		if s.alarm >= 0:
			ring(s, delta)

# The real body still falls. Returns whether the real body goes on falling for now.
func follows(f: Dictionary) -> bool:
	var there: bool = is_instance_valid(f.body) and not f.body.parts.is_empty() and is_instance_valid(f.body.parts[0]) # the way down is long, and the floor above may tidy up meanwhile
	if there:
		f.at = arena.lean.out_of(f.body.parts[0].global_position)
		f.v = clampf(f.body.parts[0].linear_velocity.dot(arena.lean.down), 0, FALLS.most)
		if f.at.y > f.small - PASSES:
			return true
		f.node = figure(f.body, f.at)
		f.skin.emission = Color("b9b8a0")
		f.body.queue_free()
	f.body = null
	f.from = f.at
	f.small = f.at.y
	f.secs = maxf(time_to(f.at.y - (spots[f.i].high if f.i >= 0 and f.i < spots.size() else f.to.y - ground), -f.v), 0.1)
	return false

# And bigger than real, so the player can follow the body all the way. For the last bit the body is nearly the size of a man again, or the body would be as long as the car.
static func bigger(deep: float, u: float) -> float:
	return 1 + minf(deep / 27, 3.0) * (1 - 0.6 * smoothstep(0.8, 1, u))

# A zombie that let go of the wall is down (debt.gd). With friends the zombie lands in a different place on every machine, so then the fall leaves nothing.
func comes_down(at: Vector3, kind: String) -> void:
	if arena.coop:
		return
	var to := where(arena.lean.out_of(at) + Vector3.UP * 3, Vector3.DOWN)
	fell += 1
	arena.only_here(lands.bind({node = null, i = to.i, to = to.at, kind = kind}))

# --- And lands ---

func lands(f: Dictionary) -> void:
	if f.node:
		f.node.queue_free()
	if f.i == -2: # through a window
		var glass = arena.burst(arena.lean.seen(f.to), Color("ffd9a0"), 40, 0.35)
		glass.fastest = 9
		glass.life = 2.0
		heard("street_glass", f.to, 1.0, 1)
		return
	var s: Dictionary = spots[f.i] if f.i >= 0 and f.i < spots.size() else {}
	var at: Vector3 = f.to
	if s and not s.hidden:
		at = hits(s)
	else:
		heard("street_body", at, 1.0, 2)
	lies(at, f.kind, 1.0 if not s or s.kind != "car" else 0.8)

# What the body does to what's there. Returns where the body comes to lie.
func hits(s: Dictionary, loud := true) -> Vector3:
	s.hits += 1
	var into: Transform3D = s.at
	var top := into.origin
	match s.kind:
		"car":
			s.alarm = 0.0
			var crushed := maxf(0.42 - s.hits * 0.12, 0.12)
			for k: int in s.many:
				var b: Array = s.boxes[k]
				var off: Vector3 = into.affine_inverse() * b[0].origin
				if off.y > 1.1: # the roof caves in, and the windows are gone
					off.y = 1.05 + (off.y - 1.05) * crushed
					b[0] = into * Transform3D(Basis(Vector3.FORWARD, randf_range(-0.12, 0.12)) * Basis.from_scale(b[0].basis.get_scale() * Vector3(1.08, crushed, 1.04)), off)
				if b[2].b < 2.5:
					b[2].g = 1.0
			for b: Array in s.lights:
				b[2].g = 1.0
			top += Vector3.UP * (1.05 + (s.high - 1.05) * crushed + 0.1)
			if loud:
				heard("car_caves", top, 1.0, 3)
		"lamp":
			if s.hits == 1:
				var bends := Transform3D(Basis(Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized(), randf_range(0.6, 1.1)), Vector3.ZERO)
				for k: int in s.many: # the lamp leans over and goes out
					s.boxes[k][0] = into * bends * into.affine_inverse() * s.boxes[k][0]
				s.boxes[1][1] = Color("2a2622")
				s.boxes[1][2].b = 0.0
				s.lights[0][1] = Color.BLACK
				top += bends.basis * Vector3.UP * 3 * Vector3(1, 0, 1)
			if loud:
				heard("pole_folds", top, 1.0, 2)
		"stall":
			if s.hits == 1:
				for n in 16: # the middle of the stall goes down with the body
					var b: Array = s.boxes[n]
					var off: Vector3 = into.affine_inverse() * b[0].origin
					var deep := 1.0 - absf(off.x) / 2.8
					b[0] = into * Transform3D(Basis(Vector3.FORWARD, signf(off.x) * 0.55 * deep) * Basis(Vector3.RIGHT, signf(off.z) * -0.5 * deep) * Basis.from_scale(b[0].basis.get_scale()), off + Vector3.DOWN * 1.7 * deep)
				s.lights[0][1] = Color(0.3, 0.06, 0.03)
			top += Vector3.UP * 1.0
			if loud:
				heard("stall_roof", top, 1.0, 2)
	show_spot(s)
	if s.kind != "car":
		for o in spots:
			if not o.hidden and o.at.origin.distance_to(into.origin) < 12:
				shine_on(o)
	return top

# A broken body and what came out of the body, in a few boxes. The oldest body makes room for the new body.
func lies(at: Vector3, kind: String, wide: float) -> void:
	var from := first_body + bodies % LIE * PER_BODY
	bodies += 1
	var paint: Array = CLOTHES.get(kind, CLOTHES.walker)
	var turn := randf() * TAU
	var here := Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * 0.2)
	var parts := [[Vector3(0.62, 0.3, 0.75), Vector3.ZERO, paint[1]], [Vector3(0.38, 0.34, 0.36), Vector3(0.08, 0.02, -0.6), paint[0]]]
	for side: float in [-1, 1]: # nothing points the right way
		parts.append([Vector3(0.26, 0.24, 0.95), Vector3(side * 0.24, -0.02, 0.8), paint[2], side * randf_range(0.0, 0.9)])
		parts.append([Vector3(0.2, 0.2, 0.8), Vector3(side * 0.55, 0, -0.25), paint[0], side * randf_range(0.4, 2.2)])
	for k in PER_BODY:
		var t := Transform3D(Basis.from_scale(Vector3.ZERO), at)
		var color := Color("5a0606")
		if k < parts.size():
			var p: Array = parts[k]
			t = here * Transform3D(Basis(Vector3.UP, p[3] if p.size() > 3 else 0.0) * Basis.from_scale(p[0] * 1.15), p[1])
			color = Color(p[2])
		else: # flat, all around
			var way := randf() * TAU
			var far := (0.3 + (k - parts.size()) * 0.42) * wide
			var big := randf_range(0.5, 1.7) * wide
			t = Transform3D(Basis(Vector3.UP, randf() * TAU) * Basis.from_scale(Vector3(big, 0.05, big * randf_range(0.4, 1))), Vector3(at.x + cos(way) * far, (at.y if far < 1.0 else ground) + 0.06 + k * 0.004, at.z + sin(way) * far))
			color = color.darkened(randf_range(0, 0.4))
		boxes.multimesh.set_instance_transform(from + k, t)
		boxes.multimesh.set_instance_color(from + k, color)
		boxes.multimesh.set_instance_custom_data(from + k, Color(0, 0, 0, 0.8))
	boxes.multimesh.visible_instance_count = first_body + mini(bodies, LIE) * PER_BODY

# --- What the player hears of the landing, from that far down ---

# The sound takes time to get up to the player, and there isn't much left of the sound. The sound comes over the edge nearest to the landing.
func heard(sound: String, at: Vector3, pitch: float, louder: float) -> void:
	var secs: float = maxf(arena.lean.out_of(arena.player.position).y - at.y, 0) / 343.0
	get_tree().create_timer(secs, false).timeout.connect(func() -> void:
		arena.play(sound, from_below(at), pitch, louder - 7))

func from_below(at: Vector3) -> Vector3:
	var me: Vector3 = arena.player.position
	at = arena.lean.seen(at)
	return me + ((at - me) * Vector3(1, 0, 1)).limit_length(7) + Vector3.DOWN * 4

# In time with the car's lights. After a while the player only hears the car from where the player could see the car.
func ring(s: Dictionary, delta: float) -> void:
	var before: float = s.alarm
	s.alarm += delta
	if s.alarm >= RINGS + 6.0:
		s.alarm = -1.0
		return
	var often: float = 1.2 + s.blink * 0.5
	if int(before * often) == int(s.alarm * often):
		return
	var at := from_below(s.at.origin)
	var edge := at_edge(at)
	var much := maxf(1 - s.alarm / RINGS, 0) * 0.54 + edge * (1 - smoothstep(RINGS, RINGS + 6.0, s.alarm))
	if much > 0.05 and not s.hidden:
		var yelp := int(s.alarm * often) % 8 >= 5
		var call: Node = arena.play("car_yelp" if yelp else "car_horn", at, often / 1.45, linear_to_db(minf(much, 1)) - 14)
		if call is AudioStreamPlayer3D:
			call.pitch_scale = often / 1.45 # The same sweep on every flash of this car.
			call.panning_strength = 1.8

# Only the edge on the car's side brings the alarm into the foreground.
func at_edge(at: Vector3) -> float:
	var me: Vector3 = arena.player.position
	var way := ((at - me) * Vector3(1, 0, 1)).normalized()
	for far: float in [1.2, 2.6]:
		if not arena.is_roof(me + way * far):
			return 1.0 if far < 2 else 0.4
	return 0.0

# --- For friends who come later ---

func broken() -> Array:
	return spots.filter(func(s: Dictionary) -> bool: return s.hits > 0).map(func(s: Dictionary) -> int: return s.i)

func again(list: Array) -> void:
	for b: Variant in list.slice(0, 100):
		if b is int and b >= 0 and b < spots.size() and spots[b].hits == 0:
			lies(hits(spots[b], false), "walker", 0.8)
			spots[b].alarm = -1.0
