extends MultiMeshInstance3D
# The fire of every gun: blocks around the gun's muzzle, white in the middle and dark red at the tips. A shape for each gun and level, which the
# shader throws about differently with every shot. The smoke, the light in the smoke and the empty shells go with the fire.
# The shapes are made once and shared. The player's fire hangs on the player's gun, a friend's fire on the friend's gun, and whatever else shoots brings a separate fire.

# What a shape is made of. The whole shape points away from the player, in metres before the player's gun is scaled down:
#   ball  [how big, how many]: the white-hot middle
#   jet   [which way, from where, how long, how thick, how many blocks]
#   star  [spikes, how long, how thick, how far the spikes lean forward, how many blocks each]
#   ring  [blocks, how wide, how thick, how far ahead]
#   sign  [rows of a picture, how big the picture's blocks are, how far ahead]: # hot, + cooler, for the last level, which nothing else looks like
#   lines [how many, how far the lines go, how thick]: crooked lines, current
# rolls: turned another way with every shot. lasts: seconds. light: how strongly the fire lights up what's around. smoke: [puffs, how big, how
# fast, how long the puffs stay]. draws_in: from the outside inwards. tint: of the tips, where the shape isn't fire. cold: no smoke, no heat, only light.
const SIGNS := {
	cross = ["...#...", "...#...", ".+###+.", "...#...", "...#...", "...#...", "...+...", "...+..."],
	coffin = ["..+##+..", ".+#..#+.", "+#....#+", "+#....#+", ".#....#.", ".+#..#+.", ".+#..#+.", "..+##+.."],
	hive = ["..+##+..", ".#....#.", "#..++..#", "#.+..+.#", "#.+..+.#", "#..++..#", ".#....#.", "..+##+.."],
	skull = [".+#####+.", "+#######+", "##..#..##", "##..#..##", "+###.###+", ".+#####+.", "..#.#.#..", "..+.+.+.."],
	clock = ["...#+#...", ".#..#..#.", "#...#...#", "+...###.+", "#.......#", ".#.....#.", "...#+#..."],
	nails = ["#..+..#", ".#.#.#.", "..###..", "+#####+", "..###..", ".#.#.#.", "#..+..#"],
	spade = ["....+....", "....#....", "...###...", "..#####..", ".#######.", ".#######.", "..#.#.#..", "....#....", "...+#+..."],
	heart = [".##...##.", "####.####", "#########", "+#######+", ".+#####+.", "...###...", "....+...."],
	flake = ["#...#...#", ".#..#..#.", "..#.#.#..", "...###...", "#########", "...###...", "..#.#.#..", ".#..#..#.", "#...#...#"],
	noose = ["....#....", "....#....", "....#....", "...+#+...", "...+#+...", "..##.##..", ".#.....#.", ".#.....#.", "..##.##.."],
	hole = ["..+###+..", ".##...##.", "+#.....#+", "#.......#", "+#.....#+", ".##...##.", "..+###+.."],
}
const ALL := {
	pistol = {lasts = 0.055, light = 1.0, smoke = [3, 0.07, 4.0, 0.9], ball = [0.045, 4], jet = [[Vector3(0, 0, -1), Vector3.ZERO, 0.2, 0.05, 5], [Vector3(-0.8, 0.9, -0.5), Vector3(0, 0, 0.03), 0.1, 0.028, 3], [Vector3(0.8, 0.9, -0.5), Vector3(0, 0, 0.03), 0.1, 0.028, 3]],
		last = {sign = ["cross", 0.034, 0.12], smoke = [2, 0.07, 4.0, 0.7]}},
	sawed_off = {lasts = 0.095, light = 2.4, smoke = [9, 0.13, 6.5, 1.0], rolls = true, ball = [0.1, 6], jet = [[Vector3(-0.07, 0, -1), Vector3(-0.0265, 0, 0), 0.72, 0.115, 8], [Vector3(0.07, 0, -1), Vector3(0.0265, 0, 0), 0.72, 0.115, 8]], star = [9, 0.36, 0.06, 1.3, 3],
		last = {sign = ["coffin", 0.066, 0.36]}},
	smg = {lasts = 0.045, light = 0.8, smoke = [1, 0.06, 4.5, 0.7], rolls = true, ball = [0.035, 3], jet = [[Vector3(0, 0, -1), Vector3.ZERO, 0.15, 0.04, 4]], star = [3, 0.17, 0.036, 0.5, 3],
		last = {sign = ["hive", 0.03, 0.12]}},
	revolver = {lasts = 0.085, light = 2.0, smoke = [6, 0.1, 5.0, 1.1], ball = [0.085, 5], jet = [[Vector3(0, 0.05, -1), Vector3.ZERO, 0.56, 0.085, 8], [Vector3(-1, 0.2, -0.15), Vector3(-0.03, 0, 0.4), 0.19, 0.03, 4], [Vector3(1, 0.2, -0.15), Vector3(0.03, 0, 0.4), 0.19, 0.03, 4], [Vector3(-0.8, 0.8, -0.3), Vector3(0, 0, 0.02), 0.16, 0.035, 3], [Vector3(0.8, 0.8, -0.3), Vector3(0, 0, 0.02), 0.16, 0.035, 3]],
		last = {sign = ["skull", 0.036, 0.2]}},
	rifle = {lasts = 0.05, light = 1.1, smoke = [1, 0.075, 5.5, 0.8], ball = [0.05, 4], jet = [[Vector3(0, 0, -1), Vector3.ZERO, 0.32, 0.05, 6]], star = [4, 0.25, 0.045, 0.45, 4],
		last = {sign = ["clock", 0.032, 0.14]}},
	minigun = {lasts = 0.042, light = 1.3, smoke = [1, 0.1, 6.0, 0.8], rolls = true, ball = [0.085, 5], jet = [[Vector3(0, 0, -1), Vector3.ZERO, 0.5, 0.09, 6]], star = [6, 0.28, 0.06, 0.8, 3],
		last = {sign = ["spade", 0.05, 0.22]}},
	nail_gun = {lasts = 0.05, light = 0.4, smoke = [2, 0.05, 3.5, 0.45], tint = "dfe6ee", white = true, ball = [0.02, 2], ring = [10, 0.1, 0.026, 0.02], jet = [[Vector3(0, 0, -1), Vector3.ZERO, 0.12, 0.022, 4]],
		last = {sign = ["nails", 0.026, 0.06]}},
	tesla = {lasts = 0.12, light = 1.8, cold = true, tint = "7ab8ff", ball = [0.05, 4], lines = [5, 0.32, 0.013], last = {lines = [9, 0.42, 0.015]}},
	gravity = {lasts = 0.2, light = 1.0, cold = true, draws_in = true, tint = "b06bff", ball = [0.04, 3], star = [11, 0.34, 0.026, 0.2, 5], last = {sign = ["hole", 0.05, 0.1]}},
	freeze = {lasts = 0.07, light = 0.7, cold = true, rolls = true, tint = "a8f0ff", ball = [0.02, 2], star = [6, 0.15, 0.022, 1.1, 3], last = {sign = ["flake", 0.017, 0.07]}},
	crossbow = {lasts = 0.12, light = 0.0, smoke = [3, 0.035, 2.5, 0.6], cold = true, dust = "b9a88a", star = [7, 0.13, 0.012, 0.3, 3], last = {sign = ["heart", 0.022, 0.05]}},
	hangman = {lasts = 0.09, light = 1.2, smoke = [3, 0.055, 4.5, 0.7], dust = "b9a88a", rolls = true, ball = [0.07, 5], ring = [12, 0.13, 0.03, 0.03], jet = [[Vector3(0, 0.05, -1), Vector3.ZERO, 0.34, 0.07, 6]],
		last = {sign = ["noose", 0.032, 0.16]}},
	bow = {lasts = 0.14, light = 0.0, cold = true, dust = "d3c7a3", star = [5, 0.16, 0.009, -0.2, 4]},
}
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, shadows_disabled;
instance uniform float shot = 0.0; // dice for this one
instance uniform float age = 0.0; // 0-1
instance uniform float hot = 1.0; // how bright
varying vec3 paint;
float rnd(float n) { return fract(sin(n * 12.9898 + shot * 78.233) * 43758.5453); }
void vertex() { // INSTANCE_CUSTOM: how hot the block is, which block, which part of the fire the block belongs to, and how far out the block is, in block lengths
	float heat = INSTANCE_CUSTOM.x, id = INSTANCE_CUSTOM.y, part = INSTANCE_CUSTOM.z, far = INSTANCE_CUSTOM.w;
	bool inward = far < 0.0;
	float grow = (inward ? 1.15 - age : mix(0.6, 1.12, 1.0 - (1.0 - age) * (1.0 - age))) * mix(0.72, 1.28, rnd(part + 11.0));
	VERTEX *= mix(0.65, 1.35, rnd(id + 3.0)) * (1.0 - age * age * 0.75) * step(0.1, rnd(id + 40.0) + heat);
	if (part > 299.5) { // the arc of a blade: each block shows as the blade goes by
		float late = age - 0.17 - (part - 300.0) * 0.0043; // SLASH_TIMES in blows.gd, out of the time the arc lasts
		VERTEX *= late < 0.0 ? 0.0 : max(1.0 - late * 2.0, 0.0) / (1.0 - age * age * 0.75);
		heat -= late * 1.2;
	}
	if (part > 199.5 && part < 200.5) { // a picture: the picture leaves the barrel, grows, and burns apart block by block. far: which block of the picture this block is
		vec2 cell = vec2(mod(far, 32.0), floor(far / 32.0)) - 12.0;
		float gone = age * age * 1.1 + 0.02;
		VERTEX *= step(gone, rnd(id + 60.0)) * (1.0 + age * 0.5);
		VERTEX.xy += cell * (0.75 * age + 0.1 * rnd(id + 21.0) * age);
		VERTEX.z -= age * (5.0 + 5.0 * rnd(id + 33.0));
		far = 0.0;
	}
	VERTEX.z += abs(far) * (grow - 1.0);
	VERTEX.xy += (vec2(rnd(id), rnd(id + 1.0)) - 0.5) * 0.7 * (1.0 - heat);
	heat = clamp(heat - age * 0.45 + (rnd(id + 5.0) - 0.5) * 0.25, 0.0, 1.0);
	paint = mix(COLOR.rgb * COLOR.rgb * 0.3, COLOR.rgb, smoothstep(0.0, 0.4, heat)); // dark, the fire's colour, and nearly white
	paint = mix(paint, mix(COLOR.rgb, vec3(1.0, 0.94, 0.8), 0.85), smoothstep(0.66, 1.0, heat)) * mix(0.75, 3.4, heat * heat * heat) * hot;
	paint *= 0.72 + 0.28 * abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y) + 0.12 * rnd(id + 9.0); // or the fire's blocks melt into one
}
void fragment() { ALBEDO = paint; ALBEDO = to_light(ALBEDO); }
"""
const HOT := "ff5a0c"
static var look: ShaderMaterial
static var made := {}

var kind := ""
var age := 1.0
var lasts := 0.05
var size := 1.0
var since := 9.0 # seconds since the last shot
var picture: MultiMesh
var other: MultiMesh # what a gun that never stops shows most of the time, instead of the picture of the last level: the picture stood there like a ring
var air: Node3D # the arena, if the smoke goes on when the shots are over
var warm := 0.0 # how hot the barrel is, from 0 to 1
var next_wisp := 0.0

func _init() -> void:
	if not look:
		look = ShaderMaterial.new()
		look.shader = Shader.new()
		look.shader.code = LOOK
	material_override = look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()

static func has(id: String) -> bool:
	return id in ALL

# A fire for something else that shoots, at the end of the barrel.
static func at_end(barrel: Node3D, id: String, at: Vector3, big: float) -> MultiMeshInstance3D:
	var f = new()
	f.suits(id, 0, Color.WHITE)
	f.size = big
	f.position = at
	barrel.add_child(f)
	return f

# A blade leaves an arc of light in the air: where the blade's edge goes, from one way the blade is held to the next.
func sweeps(which: int, level: int, glow: Color, poses: Array, over: float) -> void:
	var key := ["arc", which, level]
	if key not in made:
		made[key] = arc(poses, level, glow)
	multimesh = made[key]
	lasts = over
	age = 0.0
	set_instance_shader_parameter("shot", randf() * 40)
	set_instance_shader_parameter("age", 0.0)
	show()

const ARC := [26, 4] # blocks along the arc, and across
static func arc(poses: Array, level: int, glow: Color) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = BoxMesh.new()
	m.instance_count = ARC[0] * ARC[1]
	for n: int in ARC[0]:
		var u: float = n / (ARC[0] - 1.0)
		var i := mini(int(u * (poses.size() - 1)), poses.size() - 2)
		var pose: Transform3D = poses[i].interpolate_with(poses[i + 1], u * (poses.size() - 1) - i)
		for k: int in ARC[1]:
			var out: float = k / (ARC[1] - 1.0) # 1 at the tip
			var at := pose * Vector3(lerpf(-0.12, -0.66, out), 0, lerpf(-0.95, -0.84, out * out))
			var next: Transform3D = poses[i].interpolate_with(poses[i + 1], u * (poses.size() - 1) - i + 0.05)
			var way := next * Vector3(lerpf(-0.12, -0.66, out), 0, lerpf(-0.95, -0.84, out * out)) - at
			var j := n * ARC[1] + k
			var thick := lerpf(0.01, 0.03, out) * (1.0 + 0.4 * level)
			m.set_instance_transform(j, Transform3D(Basis.looking_at(way, pose.basis.z.normalized()) * Basis.from_scale(Vector3(thick, thick, maxf(way.length() * 1.6, 0.02))), at))
			m.set_instance_color(j, glow.lerp(Color("a00a0a"), 0.5 * (1 - out)))
			m.set_instance_custom_data(j, Color(lerpf(0.25, 0.62, out), j, 300 + u * 100, 0))
	return m

# Which gun the fire belongs to from now on.
func suits(id: String, level: int, glow: Color) -> void:
	kind = id if id in ALL else ""
	if not kind:
		return
	multimesh = shape(id, level, glow)
	other = shape(id, 1, glow) if has_sign() and ALL[id].lasts < 0.06 else null
	picture = multimesh
	lasts = ALL[id].lasts * [1.0, 1.15, 1.5][level]
	since = 9.0
	warm = 0.0

# into: the arena, for a gun in a player's hands. Then a thread of smoke curls up out of the barrel when the shooting is over.
func go(into: Node3D = null) -> void:
	if not kind:
		return
	if other:
		multimesh = picture if since > 0.3 or randf() < 0.2 else other
	since = 0.0
	air = into
	var puffs: Array = ALL[kind].get("smoke", [0, 0])
	warm = minf(warm + puffs[0] * puffs[1] * 1.3, 1.0)
	age = 0.0
	set_instance_shader_parameter("shot", randf() * 40)
	set_instance_shader_parameter("age", 0.0)
	rotation.z = randf() * TAU if ALL[kind].has("rolls") and not has_sign() else randf_range(-0.12, 0.12)
	scale = Vector3.ONE * randf_range(0.88, 1.14) * size
	show()

func has_sign() -> bool:
	return multimesh.has_meta("sign")

func _process(delta: float) -> void:
	since += delta
	if warm > 0.0:
		smoulder(delta)
	if not visible:
		return
	age += delta / lasts
	if age >= 1:
		hide()
	set_instance_shader_parameter("age", minf(age, 1))

static func shape(id: String, level: int, glow: Color) -> MultiMesh:
	var key := [id, level]
	if key not in made:
		made[key] = build(id, level, glow)
	return made[key]

static func build(id: String, level: int, glow: Color) -> MultiMesh:
	var of: Dictionary = ALL[id].duplicate()
	if level > 1:
		of.merge(of.get("last", {}), true)
		if of.has("sign") and not of.get("last", {}).has("star"): # nothing else in the way of the sign
			of.erase("star")
	var big: float = [1.0, 1.22, 1.1][level]
	var tips := Color(of.get("dust", of.get("tint", HOT)))
	if level and not of.has("dust"): # the gun's colour, at the tips
		tips = tips.lerp(glow, 0.75)
	var all := [] # [middle, turned, size, heat, part, how far out, colour]
	var dull: bool = of.has("dust")
	var warm := tips if of.has("cold") or of.has("white") else Color("ff8420")
	if not of.has("tint") and not of.has("dust"):
		tips = tips.lerp(Color("e82a04"), 0.6 if level == 0 else 0.2)
	var add := func(at: Vector3, turned: Basis, size: Vector3, heat: float, part: int, far := 0.0) -> void:
		all.append([at, turned, size, heat * (0.35 if dull else 1.0), part, far, warm.lerp(tips, smoothstep(0.75, 0.2, heat))])
	if of.has("ball"):
		for x: int in of.ball[1]:
			var way := Vector3(sin(x * 2.4), cos(x * 2.4), -0.8 * (x % 2))
			add.call(way * of.ball[0] * 0.35, Basis.from_euler(Vector3(x, x * 2, x * 3)), Vector3.ONE * of.ball[0] * (1.15 - x * 0.12), 1.0, 90 + x)
	var jets: Array = of.get("jet", []).duplicate()
	if of.has("star"):
		var many: int = of.star[0]
		for k in many:
			var a: float = TAU * (k + 0.5) / many
			jets.append([Vector3(cos(a), sin(a), -of.star[3]), Vector3.ZERO, of.star[1], of.star[2], of.star[4]])
	for j in jets.size():
		var nozzle: Array = jets[j]
		var way: Vector3 = nozzle[0].normalized()
		var turned := Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT) # the block's z goes out
		for k: int in nozzle[4]:
			var u: float = (k + 0.5) / nozzle[4]
			var thick: float = nozzle[3] * lerpf(1.0, 0.28, u) * (1.0 + 0.18 * (k % 2))
			var long: float = nozzle[2] / nozzle[4] * 1.1
			add.call(nozzle[1] + way * nozzle[2] * u, turned * Basis(Vector3.BACK, k * 0.8), Vector3(thick, thick, long), 1.0 - u * 0.95, j, nozzle[2] * u / long * (-1.0 if of.has("draws_in") else 1.0))
	if of.has("ring"):
		for k: int in of.ring[0]:
			var a: float = TAU * k / of.ring[0]
			var way := Vector3(cos(a), sin(a), 0)
			add.call(way * of.ring[1] + Vector3.FORWARD * of.ring[3], Basis.looking_at(-way, Vector3.BACK), Vector3.ONE * of.ring[2], 0.6, 100 + k, of.ring[1] / of.ring[2])
	if of.has("lines"):
		for n: int in of.lines[0]:
			var at := Vector3.ZERO
			var a: float = TAU * n / of.lines[0]
			for k in 7:
				var to: Vector3 = Vector3(cos(a + 0.7 * (k % 2)), sin(a + 0.7 * (k % 2)), -0.35 - 0.2 * (n % 3)).normalized() * of.lines[1] * (k + 1) / 7.0
				var way := to - at
				add.call((at + to) / 2, Basis.looking_at(-way, Vector3.UP if absf(way.normalized().y) < 0.9 else Vector3.RIGHT), Vector3(of.lines[2], of.lines[2], way.length() * 1.1), 0.95 - k * 0.11, n)
				at = to
	if of.has("sign"):
		var rows: Array = SIGNS[of.sign[0]]
		var step: float = of.sign[1]
		for y in rows.size():
			for x: int in rows[y].length():
				if rows[y][x] != ".":
					var at := Vector3((x - (rows[y].length() - 1) / 2.0) * step, ((rows.size() - 1) / 2.0 - y) * step + step * 2, -of.sign[2] * 2.2)
					add.call(at, Basis(), Vector3.ONE * step * 0.94, 0.7 if rows[y][x] == "#" else 0.32, 200, x - floori(rows[y].length() / 2.0) + 12 + 32 * (floori(rows.size() / 2.0) - y + 12))
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = BoxMesh.new()
	m.instance_count = all.size()
	for n in all.size():
		var b: Array = all[n]
		m.set_instance_transform(n, Transform3D(b[1] * Basis.from_scale(b[2] * big), b[0] * big))
		m.set_instance_color(n, b[6])
		m.set_instance_custom_data(n, Color(b[3], n, b[4], b[5]))
	if of.has("sign"):
		m.set_meta("sign", true)
	return m

# What hangs in the air after a shot, and how the shot lights up what's there already. at: the muzzle.
static func smokes(arena: Node3D, id: String, level: int, glow: Color, at: Vector3, way: Vector3) -> void:
	var of: Dictionary = ALL[id].duplicate()
	if level > 1:
		of.merge(of.get("last", {}), true)
	var light := (Color(of.tint) if of.has("tint") else Color("ffb060")).lerp(glow, 0.35 if level else 0.0)
	if of.light:
		arena.bits.flare(at + way * 0.25, light, of.light * 2.2, 0.35 + 0.25 * of.light, 0.07 + 0.02 * of.light)
	if not of.has("smoke"):
		return
	var of_that := Color("a09a90") if not of.has("dust") else Color(of.dust)
	var gun := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)
	var fast: float = of.smoke[2] * randf_range(0.6, 1.35)
	arena.only_here(func() -> void:
		var jet = puff(arena, at + way * 0.05, of_that, of.smoke[0] + 1, of.smoke[1] * randf_range(0.8, 1.35), way.rotated(gun.y, randf_range(-0.1, 0.1)) + Vector3.UP * randf_range(0.02, 0.14), fast)
		jet.spread = 9
		jet.life = of.smoke[3] * randf_range(0.8, 1.3)
		for j: Array in of.get("jet", []).slice(1): # out of the gun's other barrel, or out of the gun's sides
			var out: Vector3 = gun * (j[0] as Vector3).normalized()
			var side = puff(arena, at + gun * (j[1] as Vector3) * 0.5 + out * 0.04, of_that, 2, of.smoke[1] * 0.55, out, fast * (0.5 + 0.5 * maxf(-j[0].z, 0.0)))
			side.spread = 16
			side.life = of.smoke[3] * 0.7)

# The puffs leave equally fast or hardly at all, and air stops the puffs soon: so the smoke fills the whole way from the barrel to where the puffs stop.
static func puff(arena: Node3D, at: Vector3, color: Color, many: int, big: float, way: Vector3, fast: float) -> Variant:
	var s = arena.burst(at, color, many, big)
	s.smoke = true
	s.shine = 0.22
	s.direction = way
	s.slowest = fast * 0.08
	s.fastest = fast
	s.damping = fast * 2.6
	s.gravity = 0.5
	s.smallest = 0.45
	return s

# The barrel is hot, and what's left in the barrel comes out in a thread that leans with the wind and with the player.
func smoulder(delta: float) -> void:
	warm = maxf(warm - delta * (0.3 + 0.25 * warm), 0.0)
	next_wisp -= delta
	if since < 0.13 or next_wisp > 0 or warm < 0.05 or not is_instance_valid(air) or not visible_but_for_fire():
		return
	next_wisp = lerpf(0.07, 0.022, warm)
	air.only_here(func() -> void:
		var s = puff(air, global_position + Vector3.UP * 0.012, Color("b4aea4"), 1, lerpf(0.008, 0.016, warm) * randf_range(0.8, 1.2), Vector3.UP - global_basis.z.normalized() * 0.25, randf_range(0.3, 0.42))
		s.spread = 5
		s.slowest = s.fastest * 0.8
		s.damping = 0.12
		s.gravity = 0.1
		s.smallest = 0.8
		s.shine = 0.15 + 0.35 * warm
		s.life = lerpf(0.9, 2.1, warm))

# The fire hides between shots, but the fire's gun may be away as well.
func visible_but_for_fire() -> bool:
	var on := get_parent() as Node3D
	return on and on.is_visible_in_tree()
