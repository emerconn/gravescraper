extends Node3D
# THE GIANT ON THE HORIZON (issue 84, number 7): a dead giant as tall as a skyscraper, with a whole cemetery on the back. Nothing is ever announced. On floor 3
# a shape walks behind the city, on floor 6 straight through the city, on floor 9 beside the tower, where the giant bends down and looks in. On floor 12 a hand
# comes over the edge (colossus_hand.gd). Where a floor has the outside for something else, the visit waits for the next floor.
# A whole visit is worked out from the clock `t`, so all friends see the same step at the same moment, and the leader only says when a visit begins.
# The giant walks along a row of blocks, one block with each step, and what stands in that row stays flat for the rest of the run.

const Arena := preload("res://game/arena.gd")
const Giants := preload("res://game/giants.gd")
const Hand := preload("res://game/colossus_hand.gd")
# From which floor on, how many blocks away the row is, how many seconds the giant stands and looks, how deep the giant bends then, and how big the giant is, times 240 metres:
# far away bigger, or the towers beside the player's tower would hide even the head. Nobody can compare.
const VISITS := [
	{floor = 3, row = 7, looks = 0.0, bows = 0.0, big = 1.9}, {floor = 6, row = 4, looks = 10.0, bows = 0.5, big = 1.55}, {floor = 9, row = 3, looks = 13.0, bows = 1.0, big = 1.3}, {floor = 12, row = 3, looks = 0.0, bows = 0.75, big = 1.3}]
const BLOCKS := 9 # from the edge of the city to the middle of the row
const LUMPS := 220 # of dust
const HANDS := 3 # the visit with the hand
const NEVER := 9999.0 # seconds. A message takes no endless number (fits in coop.gd)
const LEANS := 0.48 # radians, how far the dead giant leans back
const LAST := 22 # the last floor that an arm of the giant reaches
const WAITS := 9.0 # seconds of an ordinary floor before the first step
const SIDE := Vector3.RIGHT # where the giant always walks: on that SIDE the towers stay low (`view` in city.gd), and neither the player's grave nor a tower that falls is there
const PACE := 4.8 # seconds for one step
const TALL := {hips = 126.0, chest = 40.0, neck = 45.0} # metres over the street, and from one joint to the next
const LEG := [62.0, 66.0] # thigh, and shin with the foot
const ARM := [64.0, 66.0]
const WIDE := 13.0 # from the middle to each hip
const SOUND := 343.0 # metres a second: far away the blow comes after the step
const PARTS := { # metres, and how many blocks
	chest = [Vector3(64, 54, 38), Vector3i(32, 27, 19)], head = [Vector3(27, 33, 29), Vector3i(27, 33, 29)], jaw = [Vector3(23, 11, 22), Vector3i(23, 11, 22)], hips = [Vector3(44, 24, 30), Vector3i(22, 12, 15)],
	upper = [Vector3(16, 16, 64), Vector3i(8, 8, 32)], fore = [Vector3(14, 14, 66), Vector3i(8, 8, 33)], thigh = [Vector3(22, 22, 62), Vector3i(11, 11, 31)], shin = [Vector3(17, 18, 60), Vector3i(8, 9, 30)],
	foot = [Vector3(20, 9, 36), Vector3i(10, 5, 18)], hand = [Vector3(13, 6, 26), Vector3i(13, 6, 26)]}
const EARTH := Color("2b2a24")
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded;
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
uniform float comes = 0.0; // how far the giant has come out of the haze
uniform float lamp = 0.0; // how bright, for the two eyes
uniform float face = 0.0; // how much of that falls on the head around the eyes
varying vec3 here; // in the part's own metres
varying vec3 at;
varying vec3 faces;
%s
void vertex() {
	here = VERTEX;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	faces = normalize(mat3(MODEL_MATRIX) * NORMAL);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * seen_at(at);
}
void fragment() {
	vec3 eye = out_there(CAMERA_POSITION_WORLD), to = at - eye;
	float far = length(to);
	float facing = max(dot(faces, normalize(vec3(zero.x - at.x, 60.0, zero.y - at.z))), 0.0);
	vec3 light = vec3(0.65 + 0.2 * faces.y + 1.9 * max(dot(faces, moon), 0.0)) * (1.0 - glare * 0.9) + struck_by(at, faces);
	light += vec3(1.9, 0.95, 0.34) * exp(-max(at.y - street, 0.0) / 38.0) * (0.6 - 0.4 * faces.y) * power; // the lamps of the streets, from below
	light += vec3(4.2, 2.3, 0.75) * face * exp(-max(length(vec3(abs(here.x) - 5.4, here.y - 1.7, here.z + 11.0)) - 2.0, 0.0) * 0.17);
	light += facing * (vec3(1.5, 0.42, 0.1) * fire + vec3(9.0, 6.2, 3.4) * glare);
	vec3 color = through_air(COLOR.rgb * light, eye, to / far, far);
	if (lamp > 0.0) { // light gets further through the haze than a shape
		color = mix(color, vec3(3.4, 2.2, 0.62) * lamp, exp(-max(far - 64.0, 0.0) * thick * 0.28));
	}
	ALBEDO = to_light(mix(haze + lit_air(eye, to / far, far), color, lamp > 0.0 ? comes * comes : comes));
}
"""

var city: Node3D
var arena: Node3D
var hand: Hand # on the player's floor, or null
var t := -1.0 # seconds since the visit began. Below 0 nobody is there
var visit := 0 # which visit comes next, or goes on
var number := 0 # on which floor the visit began
var along := Vector3.BACK # and which way the giant walks
var row := Vector3.ZERO # the middle of the row, on the street
var waits := 0.0 # seconds the player has been on this floor
var skin: ShaderMaterial
var skull: ShaderMaterial # the skin of the head and the jaw, which the eyes light up
var lamps: ShaderMaterial
var big := 1.3
var figure := Node3D.new() # around all parts: here the street is where the street of the city is, and everything else is `big` times as big
var joints := {} # name: the part's node
var under: Array[Dictionary] = [] # towers in the row: {tower, at: how far along the row, top, stub, since}
var dust: MultiMeshInstance3D
var dusts := 0 # which lump is the next
var quake := 0.0 # how much the player's floor trembles right now
var quaked := Vector3.RIGHT # and from which SIDE the blow came
var settles := 0.0 # seconds until no dust is in the air
var rows: Array[int] = [] # the visits there have been, for what stays flat
var waited_on := 0 # the floor that `waits` counts for
var fitting := [[], false] # the last floor that was looked up, and whether the floor suits the visit
var clock := 0.0 # of the dust
var blows: Array = [] # of the feet, on the way to the player's ears: [when, how strong, from where]
var stay := NEVER # seconds the giant stands beside the tower on the last visit: until the hand is gone
var falls := -1.0 # seconds since the giant began to fall. The dead giant leans against a skyscraper for the rest of the run
var howl := 0.0 # seconds left of a howl
var parted := 0.0 # how far the clouds are open, and where the giant was last
var waded := Vector3.ZERO
var gaze := 0.0 # how far the head has turned to the player's floor
var bow := 0.0 # and how deep the giant bends down
var gape := 0.0 # and how far the mouth is open

# --- What the giant looks like ---

# p: where the block is in the part, -1 to 1 each way. The front is -z, and limbs lie along z.
static func block(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator, part: String) -> Variant:
	var x := absf(p.x)
	var crust: Color = EARTH.lerp(Color("3a3930"), 0.5 + 0.5 * Giants.lump(p * 1.3, 4.0)) # skin like the soil of a cemetery
	if Giants.lump(p * 2.1, 7.0) < -0.35:
		crust = crust.lerp(Color("241612"), 0.7)
	match part:
		"chest":
			var wide := lerpf(0.56, 1.0, smoothstep(-0.9, 0.45, p.y))
			var round_of := pow(x / wide, 3) + pow(absf(p.z) / lerpf(0.62, 1.0, smoothstep(-0.9, 0.3, p.y)), 3) + pow(maxf(p.y, 0), 6) * 0.45
			if round_of > 1.05 or round_of < 0.3 and absf(p.y) < 0.8:
				return null
			if p.z < 0.1 and p.y < 0.42 and p.y > -0.75 and x > 0.1 and x < wide * 0.86: # ribs like the arches of a bridge
				return Color("55503f") if int((p.y + 1 + x * 0.25) * 6.0) % 2 else Color("0b0807")
			return crust
		"head":
			var narrow := lerpf(0.62, 1.0, smoothstep(-0.7, 0.15, p.y))
			if pow(x / narrow, 2.6) + pow(absf(p.z), 2.8) + pow(maxf(p.y, 0), 2.4) > 1.08:
				return null
			if p.z < -0.45 and Vector2((x - 0.4) * 0.95, (p.y - 0.1) * 1.25).length() < 0.3: # the eyes burn far back in the sockets
				return null if p.z < -0.62 else Color("050303")
			if p.z < -0.72 and x < 0.13 and p.y > -0.4 and p.y < -0.05:
				return Color("080505")
			if p.z < -0.55 and p.y < -0.62 and x < 0.62: # teeth as high as a door
				return Color("6b6450") * (0.7 + 0.3 * absf(sin(floorf(p.x * 8) * 5))) if absf(fposmod(p.x * 8, 1.0) - 0.5) < 0.34 else Color("0a0505")
			if p.z < -0.4 and x > 0.55 and p.y < 0.0 and p.y > -0.55: # hollow cheeks
				return Color("15100e")
			return crust * (1.2 if p.y > 0.3 and p.y < 0.45 and p.z < -0.5 else 1.0)
		"jaw":
			if pow(x, 3.2) + pow(absf(p.z), 3.2) > 1.1:
				return null
			if p.y > 0.05:
				return null if p.z > -0.5 or x > 0.75 or absf(fposmod(p.x * 7 + 0.5, 1.0) - 0.5) > 0.34 else Color("6b6450") * 0.8
			return crust
		"hips":
			return null if x > 0.8 and absf(p.z) > 0.6 else crust.lerp(Color("191713"), 0.6 if p.y > -0.2 or rng.randf() < 0.5 else 0.0)
		"foot":
			return null if p.y > lerpf(-0.2, 1.0, smoothstep(-0.7, 0.6, p.z)) or x > 0.75 and absf(p.z) > 0.8 else crust * 0.85
		"hand": # the fingers go to -z, all four beside each other
			if p.z < -0.15 and (absf(fposmod((p.x + 1) * 2, 1.0) - 0.5) > 0.38 or absf(p.y) > 0.62 or p.z < -0.75 - 0.2 * cos(p.x * 2)):
				return null
			return crust
	var thick := lerpf(0.72, 1.0, 0.5 + 0.5 * cos(p.z * 5.5)) # limbs: only bone under the skin, thick at the joints
	if Vector2(p.x, p.y).length() > 1.12 * thick:
		return null
	return Color("55503f") * 0.8 if part in ["fore", "shin"] and p.y > 0.25 and x < 0.3 and absf(p.z) < 0.6 else crust

static var asked := {} # the parts that another thread makes already

# Whether all parts are there. Another thread makes the parts while the player fights on floor 2, and the hand's parts one floor before the hand. at_once: the player can't wait.
func makes(at_once := false) -> bool:
	var all := {}
	for part: String in PARTS:
		all["colossus_" + part] = Giants.sculpt.bind("colossus_" + part, PARTS[part][0], PARTS[part][1], block.bind(part), {stuff = 0, root = Vector3.UP})
	for part: String in Hand.PARTS if visit >= HANDS or arena.wave >= VISITS[HANDS].floor - 1 else {}:
		all["giant_" + part] = Hand.part.bind(part)
	for part: String in all:
		if part not in Giants.made and (at_once or part not in asked):
			asked[part] = true
			Giants.ahead = not at_once
			all[part].call()
			Giants.ahead = false
	return all.keys().all(func(part: String) -> bool: return part in Giants.made)

# What grew on the giant's back in a hundred years: graves, crosses, dead trees, and a chapel with light in the window. Boxes: [colour, size, middle, turn]
static func cemetery() -> Array:
	var rng := Arena.seeded(77)
	var all := []
	for k in 46:
		var at := Vector3(rng.randf_range(-29, 29), 0, rng.randf_range(-4, 17))
		at.y = 25.0 - pow(absf(at.x) / 30.0, 4) * 9.0 - maxf(at.z - 8, 0) * 0.8
		var turn := Vector3(rng.randf_range(-0.25, 0.35), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))
		var lean := Basis.from_euler(turn)
		if k % 5 == 0: # a dead tree
			var tall := rng.randf_range(12, 22)
			all.append(["14110d", Vector3(1.6, tall, 1.6), at + lean.y * tall / 2, turn])
			for i in 6:
				var way := Basis.from_euler(Vector3(rng.randf_range(0.5, 1.1), i * 1.1 + rng.randf(), 0))
				var long := tall * rng.randf_range(0.25, 0.5)
				all.append(["14110d", Vector3(0.8, long, 0.8), at + lean.y * tall * rng.randf_range(0.5, 0.95) + way.y * long / 2, way.get_euler()])
		elif k % 3 == 0: # a cross
			all.append(["4a4a42", Vector3(1.4, 9, 1.0), at + lean.y * 4.0, turn])
			all.append(["4a4a42", Vector3(5, 1.3, 1.0), at + lean.y * 6.0, turn])
		else:
			all.append([["3e3f39", "4a4a42", "33352f"][k % 3], Vector3(3.8, 6, 1.3), at + lean.y * 2.4, turn])
	var chapel := Vector3(-20, 24, 6)
	all.append_array([["3b3a34", Vector3(9, 11, 12), chapel + Vector3.UP * 4, Vector3(0.05, 0.3, 0.12)], ["241c18", Vector3(7, 7, 12.6), chapel + Vector3.UP * 10, Vector3(0.05, 0.3, 0.12 + PI / 4)],
		["3b3a34", Vector3(4.6, 22, 4.6), chapel + Vector3(-1, 9, -6), Vector3(0.05, 0.3, 0.1)], ["241c18", Vector3(3.2, 9, 3.2), chapel + Vector3(-2, 23, -6), Vector3(0.05, 1.0, 0.1)]])
	return all

func setup(from: Node3D, moon: Vector3) -> void:
	city = from
	arena = city.arena
	skin = Arena.shaded(LOOK % (city.Kaboom.NOISE + city.Kaboom.LOOK), {moon = moon})
	lamps = skin.duplicate()
	lamps.set_shader_parameter("lamp", 1.0)
	skull = skin.duplicate()
	skull.set_shader_parameter("face", 1.0)
	dust = MultiMeshInstance3D.new()
	dust.multimesh = Arena.many_of(city.topple.swarms[0].multimesh.mesh, LUMPS, "custom")
	dust.material_override = city.topple.swarms[0].material_override.duplicate()
	for k in LUMPS:
		dust.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		dust.multimesh.set_instance_custom_data(k, Color(0, 0, 0, -999))
	add_child(figure)
	city.add(dust)
	dust.hide()
	city.inks.append_array([skin, skull, lamps, dust.material_override])
	stands()

# Another tower: nobody has come by yet.
func stands() -> void:
	t = -1.0
	visit = 0
	falls = -1.0
	under.clear()
	blows.clear()
	rows.clear()
	waits = 0.0
	hides()

func hides() -> void:
	for part: String in joints:
		joints[part].queue_free()
	joints.clear()

# All parts at once, from what `makes` has made: some 20 draws in all.
func builds() -> void:
	hides()
	for part: String in ["chest", "head", "jaw", "hips"] + ["upper", "fore", "hand", "thigh", "shin", "foot"].map(func(s: String) -> String: return s + "0") + ["upper", "fore", "hand", "thigh", "shin", "foot"].map(func(s: String) -> String: return s + "1"):
		var kind := part.rstrip("01")
		var long: float = PARTS[kind][0].z
		var joint := Node3D.new()
		figure.add_child(joint)
		var m := Arena.shown(Giants.made["colossus_" + kind].mesh, skull if kind in ["head", "jaw"] else skin, Vector3.ZERO if kind in ["chest", "head", "jaw", "hips"] else Vector3(0, 0, -long / 2 + (10.0 if kind == "foot" else 0.0)))
		far_off(m)
		joint.add_child(m)
		joints[part] = joint
	var graves := cemetery()
	var back := MultiMeshInstance3D.new()
	back.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), graves.size(), "colors")
	for i in graves.size():
		var g: Array = graves[i]
		back.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(g[3]) * Basis.from_scale(g[1]), g[2]))
		back.multimesh.set_instance_color(i, Color(g[0]))
	back.material_override = skin
	far_off(back)
	joints.chest.add_child(back)
	for x: float in [-5.4, 5.4]:
		var eye := Arena.shown(Arena.box_mesh(Vector3(4.2, 3.4, 2.0)), lamps, Vector3(x, 1.7, -11.0))
		far_off(eye)
		joints.head.add_child(eye)
	var window := Arena.shown(Arena.box_mesh(Vector3(2.4, 3.6, 0.6)), lamps, Vector3(-19, 28, 12.4))
	window.rotation = Vector3(0.05, 0.3, 0.12)
	far_off(window)
	joints.chest.add_child(window)

func far_off(m: GeometryInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)

# Everything of the giant that has a separate look, for the first picture (warmup.gd).
func sample() -> Node3D:
	var all := Node3D.new()
	for look: Material in [skin, lamps]:
		all.add_child(Arena.shown(Giants.titan("tip").mesh, look))
		all.add_child(Arena.shown(Arena.box_mesh(Vector3.ONE), look))
	var graves := MultiMeshInstance3D.new()
	graves.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), 1, "colors")
	graves.material_override = skin
	all.add_child(graves)
	return all

# --- Where every part is ---

# How many steps the giant has taken: up to the middle of the row, a rest there, and on.
func steps_at(when: float) -> float:
	var there := BLOCKS * PACE
	return when / PACE if when < there else float(BLOCKS) if when < there + rests() else (when - rests()) / PACE

# How long the giant stands in the middle of the row.
func rests() -> float:
	return VISITS[visit].looks if visit < HANDS else stay

# When the whole visit is over.
func ends() -> float:
	return BLOCKS * PACE * 2 + rests()

# Where a place of the city is for the giant.
func inside(at: Vector3) -> Vector3:
	return row + (at - row) / big

# So many blocks from the middle of the row, on the street, as the giant sees the city.
func at_block(k: float, aside := 0.0) -> Vector3:
	return row + along * (k - BLOCKS) * city.BLOCK / big + along.cross(Vector3.UP) * aside

# The foot that stands stays, and the other foot goes from the block behind to the block ahead: up slowly, down fast.
func foot_at(k: int, u: float) -> Vector3:
	var i := floori(u)
	var aside := (k * 2 - 1.0) * WIDE
	if posmod(i, 2) != k:
		return at_block(i, aside)
	var f := u - i
	return at_block(lerpf(i - 1, i + 1, smoothstep(0.05, 0.97, f)), aside) + Vector3.UP * 24.0 * sin(PI * pow(f, 1.25))

# Where the knee or the elbow is.
static func bend(from: Vector3, to: Vector3, first: float, second: float, hint: Vector3) -> Vector3:
	var way := to - from
	var far := clampf(way.length(), 1.0, first + second - 0.1)
	way = way.normalized()
	var c := clampf((first * first + far * far - second * second) / (2 * first * far), -1, 1)
	return from + (way * c + (hint - way * hint.dot(way)).normalized() * sqrt(1 - c * c)) * first

# A limb from one joint to the next.
func span(part: String, from: Vector3, to: Vector3, up: Vector3) -> void:
	if from.distance_to(to) > 0.1:
		joints[part].transform = Transform3D(Basis.looking_at(to - from, up), from)

# u: how many steps the giant has taken. bow and gaze go from 0 to 1. The whole body hangs on the hips, and the hips on the foot that stands.
func place(u: float) -> void:
	var i := floori(u)
	var f := u - i
	var over := sin(PI * f) # the weight is over the foot that stands
	var right := along.cross(Vector3.UP)
	var ahead := along.slerp(-SIDE, gaze * 0.9).normalized()
	var hips := at_block(u - 0.5) + Vector3.UP * (TALL.hips - 10 + 6 * over) + right * (1.0 - 2.0 * posmod(i, 2)) * 5 * over
	var deep: float = acos(clampf((inside(Vector3.UP * (Arena.floor_y(number) + 12)).y - city.STREET - TALL.hips + 14) / (TALL.chest + TALL.neck), 0.2, 0.98)) # as deep as the player's floor is, and no deeper
	var lean := lerpf(0.2 + 0.04 * cos(TAU * f), maxf(deep, 0.2), bow)
	place_body(hips, ahead, lean, 0.13 * sin(PI * u) * (1 - gaze))
	for k in 2:
		var foot := foot_at(k, u)
		var lifts := sin(PI * f) if posmod(i, 2) == k else 0.0
		place_leg(k, hips, foot + Vector3.UP * 9, ahead)
		joints["foot%d" % k].transform = Transform3D(Basis.looking_at(along) * Basis(Vector3.RIGHT, -0.5 * lifts), foot + Vector3.UP * 5)
		var swing := sin(PI * (u + k)) * 30.0 * (1 - bow)
		var shoulder := shoulder_of(k)
		var hangs := shoulder + Vector3.DOWN * 116 + along * swing + right * (k * 2 - 1.0) * 5
		if k == 1 and is_instance_valid(hand) and hand.is_inside_tree():
			place_arm(k, inside(hand.wrist()), -SIDE)
			continue
		place_arm(k, hangs.lerp(joints["shin%d" % k].position + ahead * 12 + Vector3.UP * 16, bow * 0.9), Vector3.DOWN + along * 0.25)

func place_body(hips: Vector3, ahead: Vector3, lean: float, twist := 0.0) -> void:
	var up := Vector3.UP * cos(lean) + ahead * sin(lean)
	var front := (ahead * cos(lean) - Vector3.UP * sin(lean)).rotated(up, twist)
	var chest := Basis(up.cross(-front), up, -front)
	var at := hips + up * TALL.chest
	joints.hips.transform = Transform3D(Basis.looking_at(ahead), hips)
	joints.chest.transform = Transform3D(chest, at)
	var brow := at + up * TALL.neck + front * 7
	var looks := (front + Vector3.UP * sin(lean) * 0.8).normalized()
	var to := inside(city.middle + Vector3.UP * (Arena.floor_y(number) + 2)) - brow
	looks = looks.slerp(to.normalized(), maxf(gaze, 0.88 if falls < 0 else 0.0)).normalized() # also while walking the two lights look over here
	var head := Basis.looking_at(looks) * Basis(Vector3.BACK, 0.12 * sin(clock * 0.5) * gaze)
	joints.head.transform = Transform3D(head, brow)
	joints.jaw.transform = Transform3D(head * Basis(Vector3.RIGHT, -0.1 - gape * 0.6), brow + head * Vector3(0, -16.5 - gape * 3, 1.5))

func shoulder_of(k: int) -> Vector3:
	return joints.chest.transform * Vector3((k * 2 - 1.0) * 34, 18, 2)

func place_leg(k: int, hips: Vector3, ankle: Vector3, ahead: Vector3) -> void:
	var from: Vector3 = hips + joints.hips.basis.x * (k * 2 - 1.0) * WIDE + Vector3.DOWN * 8
	var knee := bend(from, ankle, LEG[0], LEG[1] - 9, ahead)
	span("thigh%d" % k, from, knee, ahead)
	span("shin%d" % k, knee, ankle, ahead)

func place_arm(k: int, wrist: Vector3, fingers: Vector3) -> void:
	var from := shoulder_of(k)
	var way := (wrist - from).limit_length(ARM[0] + ARM[1] - 0.5)
	var chest: Basis = joints.chest.basis
	var elbow := bend(from, from + way, ARM[0], ARM[1], chest.z + chest.x * (k * 2 - 1.0) * 0.7)
	span("upper%d" % k, from, elbow, chest.z)
	span("fore%d" % k, elbow, from + way, chest.z)
	span("hand%d" % k, from + way, from + way + fingers, chest.x * (k * 2 - 1.0))

# --- When ---

# Whether floor n leaves the outside to the giant: no boss, no crane, no show and no other tower that falls. Nobody sees a walk through the windows of a church, and no hand finds a hold on a rig. For a visit right beside the tower no crane may wait for the next floor either.
static func fits(tower: int, n: int, which: int) -> bool:
	var theme: Dictionary = Arena.Floors.theme(tower, n)
	return n % Arena.BOSS_EVERY != 0 and n <= LAST and Arena.Floors.plan_of(tower, n) not in ["crane", "studio", "rift", "shaft"] and (theme.wall != "arch" if which < HANDS else theme.shell != "rig") and (which < 2 or Arena.Floors.plan_of(tower, n + 1) != "crane") and not Arena.Floors.slabbed(tower, n) and not Arena.Floors.falls(tower, n) and Arena.Goals.of(tower, n) != "bridge"

# For the console: that visit at once, or the next visit. From another floor the player gets to the first floor for that visit.
func calls(which: int) -> int:
	which = clampi(which if which >= 0 else visit, 0, VISITS.size() - 1)
	var n: int = VISITS[which].floor
	while n < LAST and not fits(arena.tower_seed, n, which):
		n += 1
	if arena.wave < VISITS[which].floor or not fits(arena.tower_seed, arena.wave, which) or arena.next:
		arena.go_to_floor(n)
	if t >= 0:
		leaves()
	falls = -1.0
	visit = which
	makes(true)
	return arena.wave if goes() else 0

func wants() -> bool:
	if t >= 0 or falls >= 0 or arena.wave < VISITS[0].floor or arena.next or arena.over or arena.collapse or arena.freefall.how or arena.wave == number or arena.coop and not arena.coop.leads():
		return false
	while visit < VISITS.size() - 1 and arena.wave >= VISITS[visit + 1].floor: # who begins further up has missed the first visits
		visit += 1
	if waits < WAITS or arena.wave < VISITS[visit].floor or arena.is_dark() or arena.timer > arena.rush.STOPPED:
		return false
	if city.kaboom.since < city.Topple.DAWNS or city.topple.t >= 0 and city.topple.t < city.topple.swallows + 40:
		return false
	if visit >= 2 and (arena.stage.now() != "" or arena.rush.mood not in ["lull", "stream"]):
		return false
	if fitting[0] != [arena.tower_seed, arena.wave, visit]: # looked up once, because a map may have to be drawn for that
		fitting = [[arena.tower_seed, arena.wave, visit], fits(arena.tower_seed, arena.wave, visit)]
	return fitting[1]

func goes() -> bool:
	if t >= 0 or falls >= 0 or not makes():
		return false
	number = maxi(arena.wave, 1)
	begin(visit, number)
	if arena.coop:
		arena.coop.net.tell("giant", [state()])
	return true

# since: a friend who comes later sees the rest of the visit.
func begin(which: int, floor_number: int, since := 0.0) -> void:
	visit = which
	number = floor_number
	t = since
	lays_row(which)
	stay = NEVER
	builds()

# Where the giant walks, and which towers stand in the way.
func lays_row(which: int) -> void:
	big = VISITS[which].big
	along = SIDE.cross(Vector3.UP) * (1.0 if hash(["giant", arena.tower_seed, which]) % 2 else -1.0)
	row = city.middle * Vector3(1, 0, 1) + SIDE * (VISITS[which].row * city.BLOCK + city.ROOM) + Vector3.UP * city.STREET
	figure.transform = Transform3D(Basis.from_scale(Vector3.ONE * big), row * (1 - big))
	under.clear()
	for o: Dictionary in city.tops:
		var off: Vector3 = o.at - row
		var deep := off.dot(SIDE)
		var bows: bool = which > 1 and deep < 0 and deep > 60 - row.distance_to(city.middle + Vector3.UP * city.STREET) and absf(off.dot(along)) < 44 # the giant leans over what stands between the row and the tower
		if absf(deep) < 22 * big + o.half or bows:
			under.append({tower = o, at = off.dot(along) / city.BLOCK + BLOCKS if not bows else BLOCKS - 0.2, top = o.foot.y, stub = city.STREET + (7 + fposmod(o.at.x * 1.3 + o.at.z, 13) if absf(deep) < 22 * big + o.half else 92.0), since = -1.0})
	under = under.filter(func(o: Dictionary) -> bool: return o.top > o.stub)
	if which not in rows:
		rows.append(which)

# What stands in the row gives way at the giant's knees, and goes down into the giant's dust.
func crush(u: float, delta: float, silent := false) -> void:
	for o in under:
		if o.since > 3.0 or u < o.at - 0.4:
			continue
		if o.since < 0 and not silent:
			var across: Vector3 = o.tower.at - arena.player.position
			arena.player.soon(across.length() / SOUND, arena.play.bind("tower_knees", arena.player.camera.global_position + across.normalized() * 12, randf_range(0.89, 1.04), -13 if visit == 0 else -3))
			for k in 5:
				lump(Vector3(o.tower.at.x, lerpf(city.STREET + 10, minf(o.top, city.STREET + 120), k / 4.0), o.tower.at.z) + scattered(9), randf_range(12, 24), scattered(14) + Vector3.UP * randf_range(-4, 12))
		o.since = maxf(o.since, 0.0) + delta
		city.topple.squash(o.tower, lerpf(o.top, o.stub, minf(pow(o.since / 2.6, 2), 1)))
		if o.since > 2.4 and o.since - delta <= 2.4 and not silent:
			for k in 7:
				lump(Vector3(o.tower.at.x, city.STREET + 6, o.tower.at.z) + scattered(12) * Vector3(1, 0, 1), randf_range(16, 30), Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 7) * randf_range(16, 40) + Vector3.UP * randf_range(10, 34))

static func scattered(much: float) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * much

# One lump of dust, thrown up where the oldest lump was (LOOK in topple.gd).
func lump(at: Vector3, big: float, speed: Vector3) -> void:
	var k := dusts % LUMPS
	dusts += 1
	dust.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(randf_range(0.8, 1.25), randf_range(0.7, 1), randf_range(0.8, 1.25)) * big), at))
	dust.multimesh.set_instance_custom_data(k, Color(speed.x, speed.y, speed.z, clock))
	settles = 14.0

# --- The clock ---

func _physics_process(delta: float) -> void:
	if get_tree().paused or not arena.loaded:
		return
	clock += delta
	trembles(delta)
	parted = move_toward(parted, float(t >= 0 and t < ends() - 8), delta * 0.13)
	settles = maxf(settles - delta, 0)
	dust.visible = settles > 0
	if settles > 0:
		dust.material_override.set_shader_parameter("since", clock)
	waits = 0.0 if arena.wave != waited_on else waits + delta * float(arena.timer < arena.rush.STOPPED)
	waited_on = arena.wave
	if falls >= 0:
		if falls < 99:
			topples(delta)
		return
	if t < 0:
		if arena.wave >= VISITS[0].floor - 1 and Engine.get_physics_frames() % 60 == 0:
			makes()
		if wants():
			goes()
		return
	step(delta)

func step(delta: float) -> void:
	var before := steps_at(t)
	t += delta
	var u := steps_at(t)
	var rest := t - BLOCKS * PACE
	var looks: float = VISITS[visit].looks
	if looks > 0 and rest < looks + 1:
		gaze = smoothstep(0.4, 3.0, rest) * (1 - smoothstep(looks - 2.6, looks - 0.2, rest))
		bow = VISITS[visit].bows * smoothstep(1.0, 5.2, rest) * (1 - smoothstep(looks - 4.2, looks - 0.2, rest))
		gape = 0.5 * smoothstep(5.0, 6.0, rest) * (1 - smoothstep(looks - 4.5, looks - 3, rest))
		stares(rest, rest - delta)
	elif visit == HANDS and rest > 0:
		reaches(rest, delta)
	howl = maxf(howl - delta, 0)
	gape = move_toward(gape, 1.0, delta * 2) if howl > 0 else gape
	place(u)
	crush(u, delta)
	for k in range(floori(before) + 1, floori(u) + 1):
		lands(figure.transform * at_block(k, (posmod(k - 1, 2) * 2 - 1.0) * WIDE))
	for b: Array in blows.duplicate():
		if t >= b[0]:
			blows.erase(b)
			shakes(b[1], b[2])
	for m: ShaderMaterial in [skin, skull, lamps]:
		m.set_shader_parameter("comes", smoothstep(0, 12, t) * (1 - smoothstep(ends() - 12, ends(), t)))
	shines((0.8 + 0.2 * sin(clock * 0.9) * sin(clock * 2.3)) * (1.0 + 0.6 * gaze))
	if t > ends():
		leaves()

# How bright the two lamps in the skull burn.
func shines(much: float) -> void:
	lamps.set_shader_parameter("lamp", much)
	skull.set_shader_parameter("face", much)

func leaves() -> void:
	t = -1.0
	stay = NEVER
	if visit < HANDS: # the hand comes again on a later floor, until the giant falls
		visit += 1
	Arena.rid(hand)
	hand = null
	hides()

# The clouds part before the giant, and up to the player's floor while the giant looks in there (clouds.gd).
func parts_clouds() -> Vector4:
	if t >= 0 and joints.has("hips"):
		waded = joints.hips.global_position
	return Vector4(waded.x, waded.z, 95.0 if visit < 2 else 110.0, smoothstep(0, 1, parted))

# --- The hand, and the end of the giant ---

# The giant turns to the tower and reaches in. Where there is no room at the edge, or the floor is over, the giant walks on.
func reaches(rest: float, delta: float) -> void:
	var there: bool = stay == NEVER
	gaze = move_toward(gaze, float(there), delta * 0.4)
	bow = move_toward(bow, VISITS[visit].bows * float(there), delta * 0.3)
	gape = move_toward(gape, 0.12 * float(there), delta * 0.5)
	if not there or is_instance_valid(hand) or rest < 3.5 or falls >= 0:
		return
	var where: Dictionary = Hand.find(arena.map, SIDE) if arena.wave == number and not arena.next and not arena.over else {}
	if not where:
		stay = rest
		return
	hand = Hand.new(self, where)
	arena.game.add_child(hand)
	joints.hand1.hide()

func elbow() -> Vector3:
	return joints.fore1.global_position

func howls(much: float) -> void:
	howl = 1.6
	var at: Vector3 = joints.head.global_position
	arena.play("horizon_howl", arena.player.camera.global_position + (at - arena.player.camera.global_position).normalized() * 12, 1.0, much * 4)
	arena.player.rattle(much)

func hand_is_gone(beaten: bool) -> void:
	hand = null
	if joints.has("hand1"):
		joints.hand1.show()
	if not beaten:
		stay = t - BLOCKS * PACE
	elif falls < 0:
		falls = 0.0

# Backwards, slowly and then faster, as a mast falls, against the skyscraper behind (skyline in city.gd). There the giant stays, and the lamps in the eyes go out.
func topples(delta: float) -> void:
	var before := falls
	falls += delta
	var a := minf(0.012 * cosh(maxf(falls - 1.5, 0) * 0.85), LEANS)
	var hit := 1.5 + acosh(LEANS / 0.012) / 0.85
	if falls > hit:
		a = LEANS - 0.03 * exp(-(falls - hit) * 1.5) * absf(sin((falls - hit) * 4))
	gaze = move_toward(gaze, 1.0 if falls > hit else 0.0, delta * 0.5) # the dead face looks over here for the rest of the run
	bow = move_toward(bow, 0.0, delta * 0.35)
	howl = 1.0 if falls < hit - 1 else 0.0
	gape = move_toward(gape, 1.0 if falls < hit else 0.3, delta)
	var foot := row + Vector3.UP * 4 + SIDE * 12
	figure.transform = Transform3D(Basis(Vector3.UP.cross(SIDE), a), foot) * Transform3D(Basis(), -foot) * Transform3D(Basis.from_scale(Vector3.ONE * big), row * (1 - big))
	place(BLOCKS)
	shines(maxf((1 - smoothstep(hit + 1, hit + 5, falls)) * (0.3 + 0.7 * float(sin(falls * 31) * sin(falls * 17) > -0.3)), 0.001))
	if before < 0.1 and falls >= 0.1:
		howls(1.0)
		arena.play("skyline_wind", arena.player.camera.global_position + SIDE * 10)
	if before < hit and falls >= hit:
		var there: Vector3 = joints.chest.global_position
		blows.append([falls + there.distance_to(arena.player.position) / SOUND, 1.4, there])
		for k in 60:
			lump(there + scattered(34) + SIDE * 14, randf_range(14, 34), scattered(24) + Vector3.UP * randf_range(-6, 20))
	for b: Array in blows.duplicate():
		if falls >= b[0]:
			blows.erase(b)
			shakes(b[1], b[2])
	if falls > hit + 6: # what stays costs nothing but some twenty draws
		t = -1.0
		falls = 99.0
		for eye: Node3D in joints.head.get_children().slice(1):
			eye.hide()

# --- What the player feels ---

# A foot comes down. The ground jumps at once, and the blow is on the way.
func lands(at: Vector3) -> void:
	var far: float = at.distance_to(arena.player.position)
	blows.append([t + far / SOUND, minf(150.0 / far, 1.5), at])
	for k in 9 if far < 400 else 5:
		lump(at + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 9) * 14 + Vector3.UP * 4, randf_range(12, 22), Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 9) * randf_range(14, 34) + Vector3.UP * randf_range(6, 26))

# much: 0.25 behind the city, 0.5 in the city, over 1 beside the tower. Up here nobody is hurt.
func shakes(much: float, from: Vector3) -> void:
	var me: CharacterBody3D = arena.player
	var way := ((from - me.position) * Vector3(1, 0, 1)).normalized()
	var near: Vector3 = me.camera.global_position + way * 9 + Vector3.DOWN * 3
	if falls > 0:
		arena.play("skyline_hit", near)
	elif visit == 0:
		arena.play("distant_foot", near, randf_range(0.89, 1.1))
	elif visit == 1:
		arena.play("city_foot", near, randf_range(0.93, 1.08))
	else:
		arena.play("tower_foot", near, randf_range(0.91, 1.07))
	me.rattle(0.12 + 0.9 * much * much)
	me.neck.speed += Vector3(-0.9, randf_range(-0.3, 0.3), 0) * much * much * arena.hud.movement.value
	quake = maxf(quake, much)
	quaked = way
	if much < 0.35:
		return
	if not arena.goal or arena.goal.kind != "power": # the lamps flinch, but not the lamps that wait for a generator
		arena.rush.dip = maxf(arena.rush.dip, 0.55 * minf(much, 1))
	arena.flutter.blast(me.position + way * 14, 26 * much) # and all that hangs swings
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs") if much > 0.8 else []:
		if not g.freeze:
			g.apply_central_impulse(Vector3(randfn(0, 0.3), randf_range(0.8, 2.0), randfn(0, 0.3)) * g.mass)
	if arena.shell:
		arena.play("pane_shiver", near + way * 3, randf_range(0.91, 1.14), lerpf(-9, 1, minf(much, 1)))
	arena.only_here(sheds.bind(much))

# The panes shiver, and the water in the puddles (quake in paint.gd).
func trembles(delta: float) -> void:
	if quake <= 0:
		return
	quake = move_toward(quake, 0, delta * 0.9)
	RenderingServer.global_shader_parameter_set("quake", Vector4(quaked.x, quaked.z, clock, quake * quake))
	if arena.shell and is_instance_valid(arena.shell.sheets):
		arena.shell.sheets.position = scattered(0.016) * minf(quake, 1)

# Dust trickles from the ceiling, or from the top of the walls.
func sheds(much: float) -> void:
	var here: Vector2i = arena.cell_of(arena.player.position)
	var found := 0
	for k in 40:
		var c := here + Vector2i(randi_range(-5, 5), randi_range(-5, 5))
		var covered: bool = arena.shell != null and c in arena.shell.covered
		if found > 5 * much + 1 or not covered and arena.map.get(c) != "#":
			continue
		found += 1
		var d = arena.burst(arena.cell_center(c.x, c.y) + Vector3(randf_range(-0.9, 0.9), arena.level.position.y + (Arena.WALL_H - 0.05 if covered else randf_range(2.5, 3.9)), randf_range(-0.9, 0.9)), Color("6e675a"), 9, 0.07)
		d.direction = Vector3.DOWN
		d.spread = 14
		d.fastest = 1.4
		d.gravity = -5.0
		d.life = 1.3

# The giant stands still, turns to the player's floor, comes down out of the clouds with the whole head, and looks.
func stares(rest: float, before: float) -> void:
	var passes := func(at: float) -> bool: return before < at and rest >= at
	var at: Vector3 = joints.head.global_position
	if passes.call(1.0) and visit == 2: # everybody looks out there
		arena.rush.heeds = ((at - arena.player.position) * Vector3(1, 0, 1)).normalized()
		arena.rush.looks = 5.0
		arena.rush.listen_to(at, 3.5)
	if passes.call(5.2):
		arena.play("tower_exhale", arena.player.camera.global_position + (at - arena.player.camera.global_position).normalized() * 14, 1.0, 2 if visit == 2 else -9)
		if visit == 2:
			arena.player.rattle(1.1)
			for k in 12: # the breath of the giant
				lump(at + joints.head.basis * Vector3(randf_range(-6, 6), -12, -16), randf_range(6, 11), -joints.head.basis.z * randf_range(14, 30) + scattered(5))

# --- Friends ---

func state() -> Array:
	return [visit, number, t, rows.duplicate(true), stay, falls, hand.state() if is_instance_valid(hand) else []]

# A visit begins, or a friend comes later and finds the rows flat, and the rest of the visit.
func hear_state(v: Variant) -> void:
	if not v is Array or v.size() != 7 or not arena.coop.fits([v[0], v[1], v[2], v[4], v[5]], [TYPE_INT, TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]) or not v[3] is Array or v[0] not in range(VISITS.size()):
		return
	for seen: Variant in v[3].slice(0, VISITS.size()):
		if seen is int and seen in range(VISITS.size()) and seen not in rows and (seen != v[0] or v[2] < 0):
			lays_row(seen)
			crush(INF, 9.0, true)
	visit = v[0]
	number = clampi(v[1], 1, 999)
	if (v[2] < 0 and v[5] < 0) or not makes(true):
		return
	begin(v[0], number, maxf(v[2], 0))
	stay = v[4]
	falls = v[5]
	if v[2] > 0 or falls >= 0:
		crush(steps_at(t), 9.0, true)
	for m: ShaderMaterial in [skin, skull, lamps]:
		m.set_shader_parameter("comes", 1.0)
	if falls >= 99: # the giant is dead, and leans there
		falls = 12.0
		topples(0.01)
	elif v[6] is Array and v[6]:
		reaches(9.0, 0.01)
		if is_instance_valid(hand):
			hand.hear_state(v[6])
