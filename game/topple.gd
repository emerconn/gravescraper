extends Node3D
# The skyscraper beside the player's tower, which comes down once in a run (issue #39). Six seconds of warnings, then the tower breaks a little over
# the player's floor, leans over, slowly and then faster, breaks into big parts and falls past the floor into the street. Dust climbs out of the street, over the edge
# and over the whole city. The stump and the gap in the skyline stay. Nothing here touches or hurts anybody.
# The falling parts are the same boxes as all towers, painted by the same shader: `cut_up` lays the tower's boxes anew, in parts, and `falls` says where each
# part is (TOWERS in city.gd). The whole fall is worked out from the clock, so every friend sees the same fall. Seconds: 0 the first crack, 1 to 5 the
# lamps go out, 6 the tower breaks, 12 the parts come apart and fall past the player's floor, 14 the first part hits the street, 17 the dust is up here.

const Ruins := preload("res://game/ruins.gd")
const TALL := 400.0
const WIDE := Vector2(27, 21)
const KINDS := [0, 2, 5, 6] # shapes (building in city.gd) that look good in the air
const SPARE := 230 # boxes of the city that are kept for the parts
const FROM := 6 # the first floor where the tower may fall, or up to three floors later
const DAWNS := 51.0 # seconds after a KABOOM: 20 after the last lamp of the city is back
const BREAKS := 6.0
const LEANS := {first = 0.012, grows = 0.8, most = 0.8} # radians in the beginning, how fast the lean grows, and when the parts come apart
const PARTS := 5
const PULL := 11.0 # metres a second²
const OVER := 13.0 # metres over the player's floor: there the tower breaks, so the player sees the break over the parapet, and the stump for good
const ROOM := 4.0 # metres between the player's floor and what falls past
const JETS := [1.3, 2.7, 3.9, 5.1] # dust shoots out of the storey that is about to break
const DUST := Color("7d7365") # what the city drowns in
const LUMPS := 420
const BLOCKS := 300
const PAPERS := 260
const FIRES := 16
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
uniform int kind = 0; // 0 lumps of dust, 1 rubble, 2 sheets of paper, 3 fires
uniform float since = 0.0;
uniform float much = 0.0; // how much paper is in the air
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
varying vec3 at;
varying vec3 faces;
varying flat vec2 dice;
varying float high_up;
varying vec3 spot; // on the lump
varying flat float gone; // how much of the lump has come apart into small blocks
""" + "%s" + """
mat3 turned(vec3 way, float a) {
	float s = sin(a), c = cos(a), o = 1.0 - c;
	return mat3(vec3(o * way.x * way.x + c, o * way.x * way.y + way.z * s, o * way.z * way.x - way.y * s),
		vec3(o * way.x * way.y - way.z * s, o * way.y * way.y + c, o * way.y * way.z + way.x * s),
		vec3(o * way.z * way.x + way.y * s, o * way.y * way.z - way.x * s, o * way.z * way.z + c));
}
void vertex() {
	vec3 middle_of = MODEL_MATRIX[3].xyz, off = mat3(MODEL_MATRIX) * VERTEX, speed = INSTANCE_CUSTOM.xyz;
	dice = vec2(hash(middle_of.xz + middle_of.y), hash(middle_of.zx * 1.7 + 3.0));
	float s = max(since - INSTANCE_CUSTOM.w, 0.0), wide = length(MODEL_MATRIX[1].xyz);
	vec3 axis = normalize(vec3(dice.x - 0.5, 0.35, dice.y - 0.5));
	mat3 turn = mat3(1.0);
	float big = step(INSTANCE_CUSTOM.w, since);
	gone = 0.0;
	if (kind == 0) { // shoots up or out, slower and slower, swells, and comes apart. The big lumps stay longest
		float lasts = 4.5 + wide * 0.22;
		big *= smoothstep(0.0, 0.16 * lasts, s) * (0.8 + 0.5 * s / lasts) * step(s, lasts);
		gone = smoothstep(0.4 * lasts, lasts, s);
		middle_of += speed * (1.0 - exp(-1.2 * s)) / 1.2;
	} else if (kind == 1) {
		middle_of += speed * s - vec3(0.0, 5.5 * s * s, 0.0);
		turn = turned(axis, s * (1.5 + 4.0 * dice.x));
		big *= step(street, middle_of.y);
	} else if (kind == 2) { // always around the player, like rain
		vec3 room = vec3(30.0, 16.0, 30.0);
		vec3 p = middle_of + vec3(sin(since * 1.1 + dice.x * 40.0), -since * (0.9 + dice.y), cos(since * 0.9 + dice.y * 40.0)) - vec3(since * 2.6, 0.0, -since * 1.4);
		vec3 you = out_there(CAMERA_POSITION_WORLD);
		p = mod(p - you + room * 0.5, room) - room * 0.5;
		big = step(dice.x, much) * smoothstep(0.7, 1.6, length(p));
		middle_of = you + p;
		turn = turned(axis, since * (2.0 + 5.0 * dice.y) + dice.x * 20.0);
	} else {
		float lick = 0.55 + 0.45 * sin(floor(since * 9.0 + dice.x * 30.0) * 2.4) * dice.y;
		off.y = (off.y + wide * 0.5) * lick;
		big *= smoothstep(0.0, 3.0, s);
	}
	high_up = VERTEX.y + 0.5;
	faces = turn * normalize(mat3(MODEL_MATRIX) * NORMAL);
	spot = off * big;
	at = middle_of + turn * spot;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
void fragment() {
	float light = 0.42 + 0.3 * faces.y + 0.55 * max(dot(faces, moon), 0.0);
	vec3 color = mix(haze, vec3(0.88, 0.8, 0.69), 0.85) * COLOR.rgb * light * mix(0.4, 1.2, high_up);
	if (kind == 0) { // small blocks in the big blocks
		vec3 cell = floor((spot - faces * 0.05) / 0.9);
		float grain = hash(cell.xz + cell.y * 1.37 + dice);
		if (grain < gone) { discard; }
		color *= 0.78 + 0.44 * grain;
	}
	if (kind == 1) { color = mix(vec3(0.33, 0.31, 0.29), vec3(0.5, 0.4, 0.31), dice.x) * light * (0.7 + 0.6 * hash(floor(spot.xz / 0.22) + floor(spot.y / 0.22) * 1.7 + dice)); }
	else if (kind == 2) { color = vec3(0.72, 0.69, 0.6) * (0.35 + 0.65 * abs(faces.y)); }
	else if (kind == 3) { color = mix(vec3(2.6, 1.5, 0.4), vec3(1.5, 0.5, 0.06), high_up); }
	color += color * (vec3(1.4, 0.55, 0.15) * fire + PALE * flash);
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	float far = length(to);
	ALBEDO = to_light(through_air(color, eye, to / far, far));
}
"""

var city: Node3D
var arena: Node3D
var t := -1.0 # seconds since the first crack. Below 0 the tower still stands
var fell_at := 0 # on which floor the player was then
var tower := {} # the tower that will fall, one of city.tops
var due := FROM
var foot := Vector3.ZERO # what the falling tower turns around, on the edge of the break
var way := Vector3.BACK # and which way the tower falls
var over := Vector3.RIGHT # what the tower turns around, lying
var parts: Array[Dictionary] = [] # middle, long, and once the parts are loose: at, speed, turn, spins, lands
var loose := 0.0 # when the parts come apart,
var hits := 0.0 # when the first part hits the street,
var swallows := 0.0 # and when the dust is up here
var spare := 0 # the first of the city's boxes for the parts, and how many of the boxes are used
var used := 0
var plans := {} # of two floors
var under: Array[Dictionary] = [] # towers in the way: {tower, along, top}
var swarms: Array[MultiMeshInstance3D] = [] # dust, rubble, paper, fires
var counts := [0, 0, 0, 0]
var coming: Array[Array] = [] # copies that are still to be laid out, a few in each step: [which swarm, place, size, speed, when]
var shadows: Array[MeshInstance3D] = [] # nobody sees the shadows' boxes, but the moon does
var veil := 0.0 # how deep in dust the city is
var opens := 0.0 # how far the sea of clouds has torn open (clouds.gd)

func setup(from: Node3D, moon: Vector3) -> void:
	city = from
	arena = city.arena
	for k in 4:
		var swarm := MultiMeshInstance3D.new()
		swarm.multimesh = MultiMesh.new()
		swarm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		swarm.multimesh.use_custom_data = true
		swarm.multimesh.mesh = Ruins.lump() if k == 0 else BoxMesh.new()
		swarm.multimesh.instance_count = [LUMPS, BLOCKS, PAPERS, FIRES][k]
		swarm.material_override = city.shaded(LOOK % (city.Kaboom.NOISE + city.Kaboom.LOOK), {kind = k, moon = moon}) if k == 0 else swarms[0].material_override.duplicate()
		swarm.material_override.set_shader_parameter("kind", k)
		city.add(swarm)
		city.inks.append(swarm.material_override)
		swarms.append(swarm)
	for k in PAPERS:
		swarms[2].multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(0.21, 0.004, 0.3)), Vector3(randf() * 30, randf() * 16, randf() * 30)))
	for k in PARTS:
		var box := MeshInstance3D.new()
		box.mesh = arena.box_mesh(Vector3.ONE)
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		box.material_override = arena.plain()
		box.hide()
		add_child(box)
		shadows.append(box)
	stands()

# Another tower, or the same tower again: the skyscraper stands.
func stands() -> void:
	t = -1.0
	fell_at = 0
	tower = city.tops[city.falls_one]
	spare = city.list.size() - SPARE
	due = FROM + hash(["topple", arena.tower_seed]) % 4
	coming.clear()
	under.clear()
	parts.clear()
	plans.clear()
	counts = [0, 0, 0, 0]
	for k in 4: # drawn once behind the loading screen, and then not before the first crack
		swarms[k].multimesh.visible_instance_count = PAPERS if k == 2 else 1
		swarms[k].show()
	veil = 0.0
	opens = 0.0
	tell(PackedVector4Array([]), Vector4(1e6, 0, 0, 0))

# --- When ---

# In the middle of a fight, between two crowds, on an open floor, and never on top of something else that is big.
func wants() -> bool:
	if t >= 0 or arena.wave < 1 or arena.next or arena.over or arena.collapse or arena.coop and not arena.coop.leads():
		return false
	var since: float = city.kaboom.since
	if since < DAWNS or arena.wave < due and city.kaboom.count == 0:
		return false
	if is_instance_valid(arena.mast) and arena.mast.number > arena.wave: # the crane has come for the next floor, and the tower would fall through the crane
		return false
	var rush: Node3D = arena.rush
	if arena.shell or arena.crane or arena.slab or arena.goal and arena.goal.bridge or arena.is_dark() or arena.boss_due or is_instance_valid(arena.boss) or arena.timer > rush.STOPPED or arena.stage.now() != "":
		return false
	if arena.player.edge.how or arena.player.flight.how or arena.player.down or not arena.get_tree().get_nodes_in_group("drones").is_empty():
		return false
	return rush.mood == "lull" and rush.t > 1.0 or rush.mood == "stream" and rush.swell == 0 and rush.rests > 1.0 and rush.tide > 0

# The leader says when. The next crowd comes out of the dust.
func goes() -> bool:
	if t >= 0:
		return false
	if arena.coop:
		arena.coop.net.tell("topple", [maxi(arena.wave, 1), 0.0])
	begin(maxi(arena.wave, 1))
	arena.rush.lasts = maxf(arena.rush.lasts, arena.rush.t + hits + 1.5)
	if arena.rush.mood == "stream":
		arena.rush.rests = hits + 1.5
	return true

# since: a friend who comes later sees what is left of the fall.
func begin(floor_number: int, since := 0.0) -> void:
	if t >= 0:
		return
	fell_at = floor_number
	if is_instance_valid(arena.mast) and arena.mast.number <= floor_number: # an old crane with chains stands where the tower falls, and sinks away while the tower still cracks
		arena.mast.goes = true
	aim(floor_number)
	cut_up()
	think_out()
	t = 0.0
	if since > 0:
		while t < minf(since, swallows + 40):
			step(1.0 / 20, true)

# --- Which way ---

# As close past the player's floor as the floor lets the tower. The tower stands at a corner, so the tower falls along one side of the floor.
func aim(floor_number: int) -> void:
	var half: Vector2 = WIDE / 2
	var corners := []
	for n: int in [floor_number, floor_number + 1]:
		for r: Rect2 in plan_of(n):
			corners.append_array([r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)])
	var here := Vector2(tower.at.x, tower.at.z)
	for k in 60:
		var a := deg_to_rad(k * 0.75)
		var to := Vector2(-sin(a), cos(a))
		var aside := Vector2(-to.y, to.x) # towards the player's tower
		var least := INF
		for q: Vector2 in corners:
			least = minf(least, (q - here).dot(aside))
		if least < half.x * cos(a) + half.y * sin(a) + ROOM and k:
			break
		way = Vector3(to.x, 0, to.y)
	over = Vector3.UP.cross(way)
	var high := clampf(arena.floor_y(floor_number) + OVER, city.STREET + 70, city.STREET + TALL * 0.55)
	foot = Vector3(tower.at.x, high, tower.at.z) + way * half.y

# From a finished map a plan takes a millisecond or two, so the plans of this floor and the next floor are ready before the first crack.
func plan_of(n: int) -> Array:
	if n not in plans:
		plans[n] = arena.ground_plan(arena.tower_seed, n, 99)
	return plans[n]

# How far along the way of the fall a place is, and how far beside.
func along(at: Vector3) -> Vector2:
	return Vector2((at - foot).dot(way), (at - foot).dot(over))

# --- The parts ---

# The tower's boxes once more, cut at the break and between the parts. In the joints stand the floors and beams that show when the joints open: until
# then the boxes around the joint hide what's inside.
func cut_up() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["parts", arena.tower_seed])
	var top: float = city.STREET + TALL
	var long := (top - foot.y) / PARTS
	var cuts := [city.STREET - 1]
	for k in PARTS + 1:
		cuts.append(foot.y + k * long)
	cuts[-1] = top + 200 # the mast too
	used = 0
	var boxes: Array = city.list.slice(tower.first, tower.first + tower.many)
	for i: int in tower.many:
		put(tower.first + i, Vector3.ZERO, Vector3.ZERO)
	for b: Array in boxes:
		var low: float = b[1].y - b[0].y / 2
		for k in PARTS + 1:
			var from := maxf(low, cuts[k])
			var to := minf(low + b[0].y, cuts[k + 1])
			if to > from + 0.01 and used < SPARE:
				put(spare + used, Vector3(b[0].x, to - from, b[0].z), Vector3(b[1].x, (from + to) / 2, b[1].z), Basis(Vector3.UP, b[2]), Color(b[3].r, fposmod(b[3].g, 1) + k + 1, b[3].b, b[3].a))
				used += 1
	for k in PARTS:
		var y: float = cuts[k + 1]
		var widest := Vector3.ZERO
		for b: Array in boxes:
			if absf(b[1].y - y) < b[0].y / 2 - 0.1 and b[0].x * b[0].z > widest.x * widest.z:
				widest = b[0]
		for i in 26 if k == 0 else 12:
			var beam := i % 3 == 0 # steel, bent
			var big := Vector3(rng.randf_range(0.5, 0.9), rng.randf_range(8, 17), rng.randf_range(0.5, 0.9)) if beam else Vector3(rng.randf_range(2, 6), rng.randf_range(3, 11), rng.randf_range(2, 6))
			var at: Vector3 = Vector3(tower.at.x, y, tower.at.z) + Vector3(rng.randf_range(-0.5, 0.5) * (widest.x - big.x - 1), rng.randf_range(-0.1, 0.25) * big.y, rng.randf_range(-0.5, 0.5) * (widest.z - big.z - 1))
			if used < SPARE:
				put(spare + used, big, at, Basis(over.rotated(Vector3.UP, rng.randf() * 0.8), rng.randf_range(0.05, 0.3)) if beam else Basis(), Color(tower.look.r, 0.1 + (k + 1 if i % 2 == 0 or k == 0 else k + 2), 0, 9999))
				used += 1
	parts.clear()
	for k in PARTS:
		parts.append({middle = Vector3(tower.at.x, (cuts[k + 1] + minf(cuts[k + 2], top)) / 2, tower.at.z), long = long})
	for tip: int in range(tower.tip, tower.tip + tower.tips):
		city.beacons.multimesh.set_instance_transform(tip, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

func put(i: int, size: Vector3, at: Vector3, turn := Basis(), look := Color()) -> void:
	city.towers.multimesh.set_instance_transform(i, Transform3D(turn * Basis.from_scale(size), at))
	city.towers.multimesh.set_instance_custom_data(i, look)

# Where each part goes, when what lands, and all the dust, before anything moves.
func think_out() -> void:
	loose = BREAKS + acosh(LEANS.most / LEANS.first) / LEANS.grows
	var whole := Transform3D(Basis(over, LEANS.most), foot) * Transform3D(Basis(), -foot)
	var turns: float = LEANS.grows * sqrt(LEANS.most ** 2 - LEANS.first ** 2)
	hits = INF
	for k in PARTS:
		var p := parts[k]
		p.at = whole * p.middle
		p.speed = (over * turns).cross(p.at - foot)
		p.spins = turns * [1.25, 0.7, 1.05, 0.65, 0.9][k]
		p.lands = 0.0
		while spot(p, p.lands).y > city.STREET + lies(p, p.lands) and p.lands < 9:
			p.lands += 0.05
		p.down = spot(p, p.lands)
		hits = minf(hits, loose + p.lands)
	swallows = hits + 2.6
	under.clear()
	for o: Dictionary in city.tops:
		var a := along(o.at)
		if o.at != tower.at and a.x > 0 and a.x < TALL * 0.75 and absf(a.y) < WIDE.x * 0.5 + o.half * 0.8:
			under.append({tower = o, along = a.x, top = o.foot.y, stub = city.STREET + 8 + fposmod(o.at.x * 1.7 + o.at.z, 14)})
	coming.clear()
	lay_dust()

func spot(p: Dictionary, s: float) -> Vector3:
	return p.at + p.speed * Vector3(1, 0, 1) * (1 - exp(-0.75 * s)) / 0.75 + Vector3.UP * (p.speed.y * s - PULL / 2 * s * s)

func lean(p: Dictionary, s: float) -> float:
	return LEANS.most + p.spins * s

# How high over the street the middle of the part is, when the part lands and crumples.
func lies(p: Dictionary, s: float) -> float:
	var a := lean(p, s)
	return (absf(cos(a)) * p.long + absf(sin(a)) * WIDE.y) * 0.3

func place(p: Dictionary) -> Transform3D:
	if t < loose:
		var a: float = minf(LEANS.first * cosh((t - BREAKS) * LEANS.grows), LEANS.most) - LEANS.first if t > BREAKS else 0.0
		return Transform3D(Basis(over, a), foot) * Transform3D(Basis(), -foot)
	var s := minf(t - loose, p.lands)
	var at := spot(p, s)
	var a := lean(p, s)
	var lain := smoothstep(0, 0.8, t - loose - p.lands)
	if lain > 0: # on the street, on one side, and half as thick
		at.y = lerpf(at.y, city.STREET + WIDE.y * 0.16, lain)
		a = lerpf(a, PI / 2 + (p.spins - 0.6) * 0.3, lain)
	return Transform3D(Basis(over, a) * Basis(Vector3.UP, s * (p.spins - 0.55) * 0.25), at) * Transform3D(Basis(), -p.middle)

# --- Dust, rubble and paper ---

func add(which: int, at: Vector3, size: float, speed: Vector3, when: float) -> void:
	coming.append([which, at, size, speed, when])

func around(much: float) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * much

# In the order in which the copies are needed.
func lay_dust() -> void:
	var here := Vector3(tower.at.x, foot.y, tower.at.z)
	for when: float in JETS + [BREAKS, BREAKS + 0.25]: # out of all four sides of one storey
		for k in 12:
			var out := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12 + randf() * 0.3)
			add(0, here + out * 11 + around(2), randf_range(5, 11) * (1.4 if when >= BREAKS else 1.0), out * randf_range(12, 42) + Vector3.UP * randf_range(-5, 12), when + randf() * 0.2)
	for k in 70: # the front comes off
		var out: Vector3 = [way, -over, over, -way][k % 4]
		var high := randf_range(-10, 190) if k < 50 else randf_range(-4, 4)
		add(1, here + out * randf_range(10, 13) + out.cross(Vector3.UP) * randf_range(-11, 11) + Vector3.UP * high, randf_range(1.0, 3.4), out * randf_range(2, 9), randf_range(0.8, BREAKS + 0.4) if k < 50 else BREAKS + randf() * 0.4)
	for k in PARTS: # the joints burst
		var p := parts[k]
		var joint: Vector3 = p.at - Basis(over, LEANS.most) * Vector3.UP * p.long / 2
		for i in 40:
			add(1, joint + around(12), randf_range(0.8, 4.0), p.speed * randf_range(0.6, 1.05) + around(13), loose + randf() * 0.25)
		for i in 9:
			add(0, joint + around(9), randf_range(6, 12), p.speed * randf_range(0.5, 1.1) + around(9), loose + randf() * 0.3)
		for i in 22: # and the parts hit the street
			var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 22)
			add(0, p.down + out * randf_range(6, 20), randf_range(13, 26), out * randf_range(14, 46) + Vector3.UP * randf_range(16, 85), loose + p.lands + randf() * 0.5)
	# The wall between the towers climbs up to the player's floor, and rolls over the edge.
	var ground: float = arena.floor_y(fell_at)
	var area: Rect2 = plan_of(fell_at).reduce(func(a: Rect2, b: Rect2) -> Rect2: return a.merge(b))
	var middle := Vector3(area.get_center().x, ground, area.get_center().y)
	for k in 150:
		var close := k % 3 == 0
		var out := (-over if k % 5 < 2 else way if k % 5 < 4 else over).rotated(Vector3.UP, randf_range(-0.9, 0.9))
		out = -out if out.dot(foot - middle) < -40 and k % 5 < 2 else out
		var rim := minf(area.size.x / 2 / maxf(absf(out.x), 0.01), area.size.y / 2 / maxf(absf(out.z), 0.01))
		if close:
			add(0, middle + out * (rim + randf_range(6, 9)) + Vector3.DOWN * 30, randf_range(5, 9), -out * randf_range(5, 11) + Vector3.UP * randf_range(37, 45), swallows - 1.0 + randf() * 1.4)
		else:
			add(0, middle + out * (rim + randf_range(22, 55)) + Vector3.DOWN * 70, randf_range(19, 34), -out * randf_range(0, 12) + Vector3.UP * randf_range(92, 148), swallows - 1.9 + randf() * 1.2)
	for k in FIRES:
		add(3, here + Vector3(randf_range(-11, 11), randf_range(-1, 5), randf_range(-8, 8)), randf_range(1.2, 3.8), Vector3.ZERO, loose + 2 + randf() * 3)

# So many copies in this step.
func lay_out(many: int) -> void:
	for c: Array in coming.slice(0, many):
		var all := swarms[c[0]].multimesh
		if counts[c[0]] < all.instance_count:
			var size := Vector3(randf_range(0.8, 1.25), randf_range(0.75, 1), randf_range(0.8, 1.25)) if c[0] != 1 else Vector3(randf_range(0.5, 1), randf_range(0.2, 0.7), randf_range(0.4, 1))
			all.set_instance_transform(counts[c[0]], Transform3D((Basis(Vector3.UP, randf() * TAU) if c[0] else Basis()) * Basis.from_scale(size * c[2]), c[1]))
			all.set_instance_custom_data(counts[c[0]], Color(c[3].x, c[3].y, c[3].z, c[4]))
			counts[c[0]] += 1
	coming = coming.slice(many)
	for k in 4:
		swarms[k].visible = counts[k] > 0 and (k == 3 or t < swallows + 30) or k == 2 and t > swallows - 1 and t < swallows + 17
		if k != 2:
			swarms[k].multimesh.visible_instance_count = counts[k]

# --- The clock ---

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if t < 0 and swarms[0].visible and arena.loaded:
		for swarm in swarms:
			swarm.hide()
	if t < 0 and arena.wave > 0:
		if arena.wave not in plans:
			plans.clear()
			plan_of(arena.wave)
		elif arena.wave + 1 not in plans and arena.Floors.is_drawn(arena.tower_seed, arena.wave + 1): # on another thread: a whole map takes 10 to 20 ms
			plan_of(arena.wave + 1)
	if wants():
		goes()
	if t >= 0 and t < swallows + 40:
		step(delta)
	elif t >= 0: # only the stump burns on
		t += delta
		tears(delta)
		swarms[3].material_override.set_shader_parameter("since", t)

func passes(at: float, before: float) -> bool:
	return before < at and t >= at

func step(delta: float, silent := false) -> void:
	var before := t
	t += delta
	lay_out(9 if not silent else 90)
	var where := PackedVector4Array([Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)])
	for k in PARTS:
		var at := place(parts[k])
		for row in 3:
			where.append(Vector4(at.basis.x[row], at.basis.y[row], at.basis.z[row], at.origin[row]))
		shadows[k].visible = t > BREAKS + 3 and t < loose + parts[k].lands
		shadows[k].transform = at * Transform3D(Basis.from_scale(Vector3(WIDE.x, parts[k].long, WIDE.y) * 0.92), parts[k].middle)
	var top: float = city.STREET + TALL
	var dark := lerpf(top, city.STREET, clampf((t - 1.0) / 4.0, 0, 1) ** 1.3)
	tell(where, Vector4(dark, smoothstep(0, 0.3, t) * (1 - smoothstep(hits - 1, hits + 1, t)), smoothstep(BREAKS - 0.2, BREAKS + 0.4, t) * lerpf(1, 0.62, smoothstep(hits, swallows + 8, t)), foot.y), smoothstep(loose - 1.2, loose, t) * (1 - smoothstep(hits + 1, hits + 4, t)))
	if t > loose:
		crush()
	veil = smoothstep(swallows + 0.4, swallows + 2.6, t) * (1 - smoothstep(swallows + 5, swallows + 17, t))
	tears(delta)
	swarms[2].material_override.set_shader_parameter("much", smoothstep(swallows - 0.8, swallows + 1, t) * (1 - smoothstep(swallows + 9, swallows + 16, t)))
	for swarm in swarms:
		swarm.material_override.set_shader_parameter("since", t)
	if passes(hits + 1.5, before): # nobody lands on what isn't there any more, and no lightning strikes there
		city.street.lies_on(foot, way, TALL * 0.75, WIDE.x * 0.55)
		tower.foot.y = foot.y + 6
	if not silent:
		feels(before, delta)

# The sea of clouds tears open, and on the floors below the sea stays open until the player leaves the floor, or the clouds would hide the gap.
func tears(delta: float) -> void:
	var stays := 0.75 if arena.wave <= fell_at and arena.floor_y(fell_at) < arena.City.Clouds.LEVEL - 9 else 0.0
	opens = smoothstep(0, 4, t) if t < swallows + 12 else move_toward(opens, stays, delta / 20)

func tell(where: PackedVector4Array, doom: Vector4, rips := 0.0) -> void:
	if where.is_empty():
		for k in PARTS + 1:
			where.append_array([Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0)])
	city.towers.material_override.set_shader_parameter("falls", where)
	city.towers.material_override.set_shader_parameter("doom", doom)
	city.towers.material_override.set_shader_parameter("rips", rips)

# What stands in the way goes down under the parts, as far as the parts have come.
func crush() -> void:
	for u: Dictionary in under:
		var low: float = u.top
		for p in parts:
			var s := minf(t - loose, p.lands)
			var at := spot(p, s)
			var a := lean(p, s)
			var off: float = u.along - along(at).x
			if absf(off) < absf(sin(a)) * p.long / 2 + WIDE.y / 2 + u.tower.half:
				low = minf(low, at.y + clampf(off * cos(a) / maxf(sin(a), 0.2), -p.long / 2, p.long / 2) - WIDE.y / 2)
		low = maxf(low, u.stub)
		if low > u.top - 2:
			continue
		u.top = low
		u.tower.foot.y = low
		for i: int in range(u.tower.first, u.tower.first + u.tower.many):
			var b: Array = city.list[i]
			var bottom: float = b[1].y - b[0].y / 2
			var top := minf(bottom + b[0].y, low)
			put(i, Vector3(b[0].x, top - bottom, b[0].z) if top > bottom else Vector3.ZERO, Vector3(b[1].x, (top + bottom) / 2, b[1].z), Basis(Vector3.UP, b[2]), b[3])
		for tip: int in range(u.tower.tip, u.tower.tip + u.tower.tips):
			city.beacons.multimesh.set_instance_transform(tip, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

# --- Up here ---

func feels(before: float, _delta: float) -> void:
	var me: CharacterBody3D = arena.player
	var there := (Vector3(tower.at.x, me.position.y, tower.at.z) - me.position).normalized()
	var near: Vector3 = me.camera.global_position + there * 9
	var on_floor: bool = arena.wave > 0 and not arena.over and arena.level.position.y > city.STREET + 1
	if passes(0.01, before):
		arena.play("crown_break", near, 0.55, 4)
		shake(0.95)
	for k in JETS.size():
		if passes(JETS[k], before):
			arena.play(["groan_steel", "front_tear", "groan_steel", "above_gives"][k], near, [0.6, 0.7, 0.5, 0.6][k], 3)
			shake(0.45 + k * 0.1)
	if passes(BREAKS, before):
		arena.play("crown_break", near, 0.75, 6)
		arena.play("front_tear", near, 0.5, 5)
		shake(1.35)
		look_there()
	if t > BREAKS and t < hits:
		shake(0.2 + 0.55 * smoothstep(BREAKS + 3, loose + 1, t))
	if passes(loose - 1.6, before):
		arena.play("groan_steel", near + Vector3.UP * 5, 0.42, 6)
	if passes(loose, before):
		arena.play("floor_rips", near + Vector3.UP * 4, 0.6, 6)
		arena.play("backdraft", near, 0.7, 6)
	for p in parts:
		if passes(loose + p.lands, before):
			arena.play("slab_slam", me.camera.global_position + (p.down - me.position).normalized() * 8, randf_range(0.42, 0.6), 6)
			shake(1.5)
			staggers(5.5 if loose + p.lands == hits else 2.5)
	if passes(hits, before):
		arena.play("rumble", null, 0.6, 5)
		arena.rush.dip = 1.0
		city.bolt.dip()
		me.neck.speed += Vector3(-1.5, randf_range(-0.6, 0.6), 0.9) * arena.hud.movement.value
	if passes(swallows - 0.3, before):
		arena.play("backdraft", near, 0.8, 4)
	if passes(swallows + 1.2, before) and on_floor and not arena.shell:
		arena.play("dust_cough")
	if t > swallows - 0.4 and t < swallows + 3.5 and int(before / 0.12) != int(t / 0.12) and not arena.shell:
		arena.only_here(hail)

func shake(much: float) -> void:
	arena.player.shake = maxf(arena.player.shake, much)

# Everybody looks at the falling tower for a moment, and goes on.
func look_there() -> void:
	arena.rush.heeds = ((tower.at - arena.player.position) * Vector3(1, 0, 1)).normalized()
	arena.rush.looks = 3.5
	arena.rush.listen_to(Vector3(tower.at.x, foot.y + 60, tower.at.z), 1.7)

func staggers(power: float) -> void:
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if not arena.coop or arena.coop.mine(e):
			e.stagger((e.position - arena.player.position).normalized() if randf() < 0.5 else way, power)

# Rubble and dust fly in over the edge, low over the floor.
func hail() -> void:
	var me: Vector3 = arena.player.position
	for k in 5:
		var out := (-over if k % 2 else way).rotated(Vector3.UP, randf_range(-0.8, 0.8))
		var from: Vector3 = me + out * randf_range(7, 14) + out.cross(Vector3.UP) * randf_range(-8, 8) + Vector3.UP * randf_range(0.8, 4)
		var b = arena.burst(from, Color(["a89c8a", "8a8072", "7a7164", "b0a591", "988c7a"][k]), 12, [0.2, 0.09, 0.14, 0.07, 0.24][k])
		b.direction = -out + Vector3.UP * 0.1
		b.spread = 16
		b.slowest = 4
		b.fastest = 15
		b.gravity = -9.0 if k in [1, 2, 3] else -0.6
		b.smallest = 0.3
		b.life = 0.9
		b.shrinks = k in [0, 4]
