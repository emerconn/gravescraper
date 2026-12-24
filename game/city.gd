extends Node3D
# Everything outside the tower: a city of skyscrapers on a grid of streets far below, the sky, and the weather.
# Drawn in a handful of calls: all towers are boxes in one multimesh, and shaders paint the windows, traffic, clouds and rain.

const STREET := -120.0 # how far down it is from the first floor
const BLOCK := 54.0 # from one street to the next
const ROOM := 22.0 # how much further away everything is, so our tower can be wide
const RAIN := 3000 # drops around you
# clouds: how much of the sky. fog: how thick. rain, snow, storm and wind: 0-1. The colours are the haze and the light from the sky.
const WEATHER := {
	clear = {clouds = 0.35, fog = 0.0016, rain = 0.0, snow = 0.0, storm = 0.0, wind = 0.3, haze = "16232c", light = "93a9b0"},
	rain = {clouds = 0.85, fog = 0.0034, rain = 0.6, snow = 0.0, storm = 0.0, wind = 0.5, haze = "1b262b", light = "8398a0"},
	storm = {clouds = 1.0, fog = 0.0042, rain = 1.0, snow = 0.0, storm = 1.0, wind = 1.0, haze = "141c24", light = "7486a0"},
	mist = {clouds = 0.7, fog = 0.0105, rain = 0.0, snow = 0.0, storm = 0.0, wind = 0.1, haze = "2a3a36", light = "93aaa0"},
	snow = {clouds = 0.75, fog = 0.0048, rain = 0.0, snow = 1.0, storm = 0.0, wind = 0.45, haze = "2c3843", light = "a9bccb"},
	ember = {clouds = 0.6, fog = 0.0036, rain = 0.0, snow = 0.0, storm = 0.25, wind = 0.4, haze = "35180f", light = "b58a74"},
}

const NOISE := """
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
"""
const TOWERS := """
shader_type spatial;
render_mode unshaded;
uniform float street = -120.0;
uniform float flash = 0.0;
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
varying vec3 at;
varying vec3 way;
varying flat vec4 look; // seed, style, how much is lit, how high the top is
""" + NOISE + """
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	look = INSTANCE_CUSTOM;
}
void fragment() {
	float seed = look.x * 91.7;
	int style = int(look.y * 5.0);
	vec3 stone = mix(mix(vec3(0.10, 0.105, 0.11), vec3(0.17, 0.14, 0.115), hash(vec2(seed, 1.0))), vec3(0.055, 0.075, 0.09), float(style == 1 || style == 3));
	float face = 0.32 + 0.68 * max(dot(way, moon), 0.0) + flash * 1.6;
	vec3 color = stone * face;
	if (abs(way.y) < 0.6) {
		vec2 size = style == 0 ? vec2(2.6, 3.6) : style == 1 ? vec2(1.5, 3.6) : style == 2 ? vec2(3.4, 4.0) : style == 3 ? vec2(5.2, 3.6) : vec2(2.0, 3.4);
		vec2 p = vec2(dot(at.xz, normalize(vec2(-way.z, way.x))), at.y - street) / size + vec2(seed, 0.0);
		vec2 cell = floor(p), f = fract(p);
		float blur = clamp(max(fwidth(p.x), fwidth(p.y)) * 1.7 - 0.35, 0.0, 1.0);
		vec2 edge = style == 1 ? vec2(0.12, 0.05) : style == 3 ? vec2(0.03, 0.3) : style == 4 ? vec2(0.28, 0.12) : vec2(0.2, 0.22);
		float glass = step(edge.x, f.x) * step(f.x, 1.0 - edge.x) * step(edge.y, f.y) * step(f.y, 1.0 - edge.y);
		float late = step(0.955, hash(vec2(cell.y, seed))); // a whole floor working late
		// Some lights stay as they are all night. In most, somebody is up, and a few times a minute turns theirs on or off, each at
		// their own times. A third of them every minute or two was "too subtle" (the user, 2026-12-24). The number of times an hour is whole, because TIME starts over after one.
		float awake = step(0.3, hash(cell * 2.3 + seed));
		float often = floor(mix(60.0, 240.0, hash(cell * 4.7 + seed)));
		float moment = (TIME / 3600.0 + hash(cell * 5.9 + seed)) * often * awake;
		vec2 dice = cell + seed + vec2(17.3, 5.1) * mod(floor(moment), often);
		vec2 dice_before = cell + seed + vec2(17.3, 5.1) * mod(floor(moment) - awake, often);
		float dark = 1.0 - look.z - late * 0.6;
		float on = mix(step(dark, hash(dice_before)), step(dark, hash(dice)), smoothstep(0.0, 0.25 * often / 3600.0, fract(moment)));
		vec3 lamp = mix(vec3(1.0, 0.66, 0.3), vec3(0.72, 0.88, 1.0), step(0.72, hash(cell * 1.7 + seed)));
		lamp *= 0.35 + 0.9 * hash(cell * 3.1 + seed);
		vec3 pane = vec3(0.022, 0.034, 0.042) * (0.6 + 1.4 * smoothstep(street, street + 260.0, at.y)) * (1.0 + flash * 5.0) + stone * 0.15 * face;
		vec3 sharp = mix(color, mix(pane, lamp, on), glass);
		float share = (1.0 - edge.x * 2.0) * (1.0 - edge.y * 2.0);
		vec3 smooth_one = mix(color, mix(pane, vec3(0.62, 0.5, 0.35), look.z), share);
		color = mix(sharp, smooth_one, blur);
		// ledges, and light on the crown
		color = mix(color, stone * face * 1.5, step(0.93, fract((at.y - street) / (size.y * 12.0))) * 0.8);
		float crown = smoothstep(9.0, 0.0, look.w - at.y) * step(0.5, hash(vec2(seed, 7.0)));
		vec3 paint = hash(vec2(seed, 9.0)) < 0.5 ? vec3(1.0, 0.62, 0.25) : hash(vec2(seed, 9.0)) < 0.75 ? vec3(0.25, 0.9, 0.75) : vec3(0.95, 0.12, 0.1);
		color += paint * crown * 0.75;
	}
	color *= mix(0.25, 1.0, smoothstep(street - 5.0, street + 130.0, at.y));
	color += vec3(0.55, 0.26, 0.08) * exp(-(at.y - street) / 20.0) * 0.8; // the glow of the streets
	ALBEDO = color;
}
"""
const STREETS := """
shader_type spatial;
render_mode unshaded;
uniform float block = 54.0;
uniform vec2 middle;
uniform float room;
varying vec3 at;
""" + NOISE + """
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec3 cars(float along, float across, float seed) {
	float side = sign(across);
	float lane = floor(abs(across) / 2.6);
	float p = along / 7.0 + side * TIME * (1.1 + 0.5 * hash(vec2(lane, seed)));
	float here = step(0.62, hash(vec2(floor(p), seed + lane * 7.0 + side)));
	float spot = smoothstep(0.32, 0.0, abs(fract(p) - 0.5)) * smoothstep(1.2, 0.2, abs(mod(abs(across), 2.6) - 1.3)) * step(lane, 1.0);
	return (side > 0.0 ? vec3(1.0, 0.9, 0.65) : vec3(1.0, 0.1, 0.05)) * here * spot * 2.2;
}
void fragment() {
	vec2 p = at.xz - middle;
	p = sign(p) * max(abs(p) - room, 0.0) / block;
	vec2 off = (fract(p) - 0.5) * block; // streets run between the blocks
	vec2 id = floor(p);
	vec3 color = vec3(0.02, 0.022, 0.025);
	float road = max(step(abs(off.x), 8.0), step(abs(off.y), 8.0));
	color += road * vec3(0.05, 0.032, 0.018);
	vec2 lamps = abs(fract(at.xz / 13.5) - 0.5) * 13.5;
	color += vec3(1.0, 0.52, 0.16) * (smoothstep(5.0, 0.0, length(vec2(abs(abs(off.x) - 7.0), lamps.y))) + smoothstep(5.0, 0.0, length(vec2(abs(abs(off.y) - 7.0), lamps.x)))) * 0.9;
	if (abs(off.x) < 6.0) color += cars(at.z, off.x, id.x);
	if (abs(off.y) < 6.0) color += cars(at.x, off.y, id.y + 50.0);
	ALBEDO = color;
}
"""
const SKY := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform float cover = 0.5;
uniform float flash = 0.0;
uniform float wind = 0.3;
uniform vec3 haze : source_color = vec3(0.1, 0.14, 0.17);
uniform vec3 moon = vec3(0.3, 0.6, 0.7);
varying vec3 dir;
""" + NOISE + """
void vertex() { dir = VERTEX; }
void fragment() {
	vec3 d = normalize(dir);
	float up = max(d.y, 0.0);
	vec3 color = mix(haze * 1.15, vec3(0.006, 0.01, 0.018) + haze * 0.12, pow(up, 0.45));
	color += vec3(0.5, 0.25, 0.1) * exp(-up * 9.0) * 0.16; // the city lights the bottom of the sky
	float to_moon = max(dot(d, moon), 0.0);
	vec2 q = d.xz / (up + 0.12);
	vec2 s = d.xz / (up + 0.3) * 130.0;
	float star = step(0.985, hash(floor(s))) * smoothstep(0.45, 0.0, length(fract(s) - 0.5)) * smoothstep(0.05, 0.3, up);
	color += star * (0.5 + 0.5 * sin(TIME * 2.0 + hash(floor(s)) * 40.0)) * 0.7;
	color += vec3(0.75, 0.85, 0.8) * (pow(to_moon, 350.0) * 0.6 + pow(to_moon, 22.0) * 0.14);
	vec2 drift = vec2(TIME * 0.012, TIME * 0.007) * (0.4 + wind * 2.5);
	float c = noise(q * 1.1 + drift) * 0.55 + noise(q * 2.7 - drift * 0.6 + 7.0) * 0.28 + noise(q * 6.3 + drift * 1.6) * 0.17;
	float cloud = smoothstep(1.02 - cover * 0.8, 1.18 - cover * 0.55, c + 0.22) * smoothstep(0.0, 0.16, d.y);
	vec3 puff = haze * (0.55 + c * 0.7) + vec3(0.6, 0.68, 0.66) * pow(to_moon, 5.0) * (1.0 - c) * 0.35;
	puff += vec3(0.75, 0.8, 1.0) * flash * smoothstep(0.35, 0.8, noise(q * 0.7 + floor(TIME * 3.0))) * 1.5;
	ALBEDO = mix(color, puff, cloud * 0.92) + flash * vec3(0.1, 0.11, 0.15);
}
"""
const DROPS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
uniform float amount = 0.0;
uniform float snow = 0.0;
uniform float ember = 0.0;
uniform float wind = 0.3;
varying float seen;
void vertex() {
	vec3 room = vec3(26.0, 18.0, 26.0);
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float slow = max(snow, ember);
	vec3 fall = mix(vec3(wind * 5.0, -19.0 - seed.x * 5.0, wind * 2.5), vec3(wind * 2.6, mix(-1.5, 1.1, ember) * (0.7 + seed.y * 0.6), wind), slow);
	vec3 p = seed * room + fall * TIME;
	p += slow * vec3(sin(TIME * 1.3 + seed.x * 40.0), 0.0, cos(TIME * 1.1 + seed.z * 40.0)) * 0.45;
	p = mod(p - CAMERA_POSITION_WORLD + room * 0.5, room) - room * 0.5;
	seen = step(INSTANCE_CUSTOM.w, amount) * smoothstep(13.0, 8.0, length(p)) * smoothstep(0.4 + slow * 1.4, 1.4 + slow * 1.8, length(p));
	vec3 along = normalize(fall);
	vec3 across = normalize(cross(along, normalize(p)));
	float wide = mix(0.013, 0.05 + seed.y * 0.05, slow), tall = mix(0.8, wide, slow);
	if (slow > 0.5) { along = normalize(cross(across, normalize(p))); }
	vec3 v = CAMERA_POSITION_WORLD + p + (across * VERTEX.x * wide + along * VERTEX.y * tall) * step(0.001, seen);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v, 1.0);
}
void fragment() {
	ALBEDO = mix(mix(vec3(0.55, 0.66, 0.72), vec3(0.85, 0.9, 0.95), snow), vec3(2.6, 0.8, 0.2), ember);
	ALPHA = seen * mix(0.4, 0.95, max(snow, ember));
}
"""
const BEACONS := """
shader_type spatial;
render_mode unshaded;
varying flat float when;
void vertex() { when = INSTANCE_CUSTOM.x; }
void fragment() { ALBEDO = vec3(3.0, 0.12, 0.06) * (0.08 + smoothstep(0.75, 0.95, sin(TIME * 2.2 + when * 6.28))); }
"""

var arena: Node3D
var now := {} # the weather at the moment, sliding towards what it should be
var want: Dictionary = WEATHER.clear
var flash := 0.0
var strike := 6.0 # until the next lightning
var env: Environment
var bolt := DirectionalLight3D.new()
var towers := MultiMeshInstance3D.new()
var shaft := MultiMeshInstance3D.new() # our own
var sky := MeshInstance3D.new()
var drops := MultiMeshInstance3D.new()
var list := [] # every box: [size, middle, turn, look]
var tips := [] # where the red lights go
var middle := Vector3.ZERO # of our tower

func setup(from: Node3D, moon: Vector3) -> void:
	arena = from
	env = arena.air
	now = want.duplicate()
	for key: String in ["haze", "light"]:
		now[key] = Color(want[key])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["city", arena.tower_seed])
	middle = Vector3(arena.COLS, 0, arena.ROWS) * arena.CELL / 2
	skyline(rng)
	towers.multimesh = boxes(list, BoxMesh.new())
	towers.material_override = shaded(TOWERS, {street = STREET, moon = moon})
	add(towers)
	var lights := MultiMeshInstance3D.new()
	lights.multimesh = boxes(tips, BoxMesh.new())
	lights.material_override = shaded(BEACONS, {})
	add(lights)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2.ONE * 1500
	ground.position = middle + Vector3.UP * STREET
	ground.material_override = shaded(STREETS, {block = BLOCK, room = ROOM, middle = Vector2(middle.x, middle.z)}) # a block is centred on the tower
	add(ground)
	shaft.material_override = towers.material_override
	add(shaft)
	raise_to(0, arena.ground_plan(arena.tower_seed, 1, 99))
	sky.mesh = SphereMesh.new()
	sky.mesh.radius = 1400
	sky.mesh.height = 2800
	sky.material_override = shaded(SKY, {moon = moon})
	sky.material_override.render_priority = -128 # behind everything, or it paints over signs in the air
	add(sky)
	var streaks := []
	for i in RAIN:
		streaks.append([Vector3.ONE, Vector3.ZERO, 0.0, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())])
	var quad := QuadMesh.new()
	drops.multimesh = boxes(streaks, quad)
	drops.material_override = shaded(DROPS, {})
	add(drops)
	bolt.light_color = Color("c8d4ff")
	bolt.light_energy = 0
	bolt.rotation_degrees = Vector3(-55, 160, 0)
	bolt.visible = false
	add_child(bolt)
	apply()

# Fills the list with every tower but ours.
func skyline(rng: RandomNumberGenerator) -> void:
	for x in range(-9, 10):
		for z in range(-9, 10):
			var far := maxi(absi(x), absi(z))
			if far == 0 or far > 5 and rng.randf() < 0.3:
				continue
			fill_block(middle + Vector3(x, 0, z) * BLOCK + Vector3(signi(x), 0, signi(z)) * ROOM, far, rng)

func add(m: GeometryInstance3D) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)
	add_child(m)

static func shaded(code: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = code
	for key: String in values:
		m.set_shader_parameter(key, values[key])
	return m

static func boxes(from: Array, mesh: Mesh) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = mesh
	all.instance_count = from.size()
	for i in from.size():
		all.set_instance_transform(i, Transform3D(Basis(Vector3.UP, from[i][2]) * Basis.from_scale(from[i][0]), from[i][1]))
		all.set_instance_custom_data(i, from[i][3])
	return all

# One box of a tower. base and top are heights above the street.
func tier(at: Vector3, wide: float, deep: float, base: float, top: float, look: Color, turn := 0.0) -> void:
	list.append([Vector3(wide, top - base, deep), Vector3(at.x, STREET + (base + top) / 2, at.z), turn, look])

func mast(at: Vector3, base: float, tall: float, thick: float, look: Color) -> void:
	tier(at, thick, thick, base, base + tall * 0.6, look)
	tier(at, thick * 0.45, thick * 0.45, base + tall * 0.6, base + tall, look)
	tips.append([Vector3.ONE * maxf(1.4, thick * 0.6), Vector3(at.x, STREET + base + tall, at.z), 0.0, Color(randf(), 0, 0, 0)])

# A block of the city: one giant, or a few that are merely tall. Close ones leave gaps to see past.
func fill_block(at: Vector3, far: int, rng: RandomNumberGenerator) -> void:
	var giant := rng.randf() < (0.22 if far == 1 else 0.3 if far < 5 else 0.42)
	var spots := [Vector3.ZERO] if giant else [Vector3(-10, 0, -10), Vector3(10, 0, -10), Vector3(-10, 0, 10), Vector3(10, 0, 10)]
	for spot: Vector3 in spots:
		if not giant and rng.randf() < 0.12:
			continue
		var tall := rng.randf_range(210, 330) if giant else rng.randf_range(60, 185)
		if far > 4:
			tall *= 1.25
		if giant and rng.randf() < 0.16:
			tall *= 1.45 # one you can't stop looking at
		var wide := rng.randf_range(24, 33) if giant else rng.randf_range(13, 18.5)
		building(at + spot, wide, wide * rng.randf_range(0.75, 1.0), tall, rng)

func building(at: Vector3, wide: float, deep: float, tall: float, rng: RandomNumberGenerator) -> void:
	var look := Color(rng.randf(), rng.randf() * 0.999, rng.randf_range(0.06, 0.32), STREET + tall)
	match rng.randi() % (8 if tall > 190 else 5):
		0, 1: # stepped back again and again, like the old ones
			var base := 0.0
			var steps := rng.randi_range(3, 5)
			for i in steps:
				var top := tall * (0.42 + 0.58 * (i + 1.0) / steps)
				var in_by := 1 - i * rng.randf_range(0.13, 0.17)
				tier(at, wide * in_by, deep * in_by, base, top, look)
				if i == 1: # wings
					tier(at, wide * 1.04, deep * 0.5, 0, top * 0.8, look)
				base = top
			if tall > 150 or rng.randf() < 0.3:
				mast(at, tall, tall * rng.randf_range(0.12, 0.24), wide * 0.12, look)
		2: # a plain slab with a machine room, a water tank and an aerial
			tier(at, wide, deep, 0, tall, look)
			tier(at, wide * 0.5, deep * 0.5, tall, tall + 5, look)
			tier(at + Vector3(wide * 0.3, 0, deep * 0.25), 3, 3, tall, tall + 6, Color(look.r, 0.1, 0, 9999))
			if rng.randf() < 0.5:
				mast(at + Vector3(-wide * 0.25, 0, 0), tall, 18, 1.2, look)
		3: # two halves of different height
			tier(at + Vector3(-wide * 0.24, 0, 0), wide * 0.5, deep, 0, tall, look)
			tier(at + Vector3(wide * 0.24, 0, deep * 0.06), wide * 0.48, deep * 0.86, 0, tall * 0.8, look)
			tips.append([Vector3.ONE * 1.4, Vector3(at.x - wide * 0.24, STREET + tall + 1, at.z), 0.0, Color(rng.randf(), 0, 0, 0)])
		4: # still being built: bare floors at the top, and a crane
			tier(at, wide, deep, 0, tall * 0.8, look)
			for i in 6:
				tier(at, wide * 0.96, deep * 0.96, tall * (0.8 + i * 0.033), tall * (0.8 + i * 0.033) + 0.8, Color(look.r, 0.1, 0, 9999))
			tier(at, wide * 0.3, deep * 0.3, tall * 0.8, tall, Color(look.r, 0.1, 0, 9999))
			# On the side away from us, with its long arm swung out past us or away. It would reach right across our floor.
			var out := at + Vector3(wide * 0.4 * (1 if at.x > middle.x else -1), 0, 0)
			var turn := atan2(at.x - middle.x, at.z - middle.z) + rng.randf_range(0.4, 1.4) * (1 if rng.randf() < 0.5 else -1)
			tier(out, 1.6, 1.6, tall * 0.7, tall + 26, Color(look.r, 0.1, 0, 9999))
			tier(out + Vector3(sin(turn), 0, cos(turn)) * 14, 1.3, 46, tall + 22, tall + 23.6, Color(look.r, 0.1, 0, 9999), turn)
			tips.append([Vector3.ONE * 1.5, Vector3(out.x, STREET + tall + 27, out.z), 0.0, Color(rng.randf(), 0, 0, 0)])
		5: # twisting as it rises
			for i in 14:
				tier(at, wide * (0.86 - i * 0.022), deep * (0.86 - i * 0.022), tall * i / 14, tall * (i + 1) / 14, look, i * 0.075)
			mast(at, tall, tall * 0.1, 3, look)
		6: # a needle of bundled shafts that drop away one by one
			for i in 7:
				var way := TAU * i / 6
				var out := Vector3(cos(way), 0, sin(way)) * wide * (0.3 if i < 6 else 0.0)
				tier(at + out, wide * 0.4, wide * 0.4, 0, tall * (0.5 + 0.07 * i) if i < 6 else tall, look, way)
			mast(at, tall, tall * 0.3, wide * 0.1, look)
		7: # thin glass with a hole through the top
			tier(at, wide * 0.7, deep * 0.45, 0, tall * 0.84, look)
			for side: float in [-1, 1]:
				tier(at + Vector3(side * wide * 0.27, 0, 0), wide * 0.16, deep * 0.45, tall * 0.84, tall * 0.96, look)
			tier(at, wide * 0.7, deep * 0.45, tall * 0.96, tall, look)
			tips.append([Vector3.ONE * 1.5, Vector3(at.x, STREET + tall + 1, at.z), 0.0, Color(rng.randf(), 0, 0, 0)])

# Our own tower reaches up to just under the floor you're on.
func raise_to(y: float, plan: Array) -> void:
	var top: float = y - arena.SLAB_H - 0.02
	shaft.multimesh = boxes(plan.map(func(r: Rect2) -> Array:
		return [Vector3(r.size.x, top - STREET, r.size.y), Vector3(r.get_center().x, (top + STREET) / 2, r.get_center().y), 0.0, Color(0.37, 0.05, 0.1, 9999)]), BoxMesh.new())

func turn_to(name: String) -> void:
	want = WEATHER[name]

func _process(delta: float) -> void:
	if not env or get_tree().paused:
		return
	var k := 1 - exp(-delta * 0.35)
	for key: String in want:
		now[key] = now[key].lerp(Color(want[key]), k) if want[key] is String else lerpf(now[key], want[key], k)
	sky.global_position = arena.player.camera.global_position
	flash = maxf(flash - delta * 3.2, 0)
	if now.storm > 0.15:
		strike -= delta
		if strike <= 0:
			strike = randf_range(5, 16) / now.storm
			lightning()
	apply()

func lightning() -> void:
	flash = 1.0
	var again := create_tween()
	again.tween_callback(func() -> void: flash = 0.8).set_delay(0.13)
	if randf() < 0.5:
		again.tween_callback(func() -> void: flash = 0.6).set_delay(0.1)
	get_tree().create_timer(randf_range(0.4, 1.8), false).timeout.connect(func() -> void: arena.play("thunder", null, randf_range(0.85, 1.1)))

func apply() -> void:
	env.fog_density = now.fog
	env.fog_light_color = now.haze
	env.background_color = now.haze
	env.ambient_light_color = now.light
	env.ambient_light_energy = 0.6 + flash * 0.5
	bolt.visible = flash > 0.02
	bolt.light_energy = flash * 1.6
	var s: ShaderMaterial = sky.material_override
	s.set_shader_parameter("cover", now.clouds)
	s.set_shader_parameter("flash", flash)
	s.set_shader_parameter("wind", now.wind)
	s.set_shader_parameter("haze", now.haze)
	towers.material_override.set_shader_parameter("flash", flash)
	var falling := maxf(now.rain, now.snow * 0.8)
	var hot := 0.35 if want == WEATHER.ember else 0.0
	drops.visible = falling > 0.02 or hot > 0
	var d: ShaderMaterial = drops.material_override
	d.set_shader_parameter("amount", maxf(falling, hot))
	d.set_shader_parameter("snow", float(now.snow > now.rain))
	d.set_shader_parameter("ember", float(hot > 0 and falling < 0.1))
	d.set_shader_parameter("wind", now.wind)
