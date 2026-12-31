extends MeshInstance3D
# The glass of the iron coffin (mech.gd): a hand thick, scratched and never clean. Everything on the glass lies on one grid of small blocks: blood
# that runs down and dries, what's left of parasites, rain, and cracks that start where the coffin was hit and stay. The grid is a small
# picture (`cells`), changed here block by block and handed to the shader, which draws the rest from the picture: how the edge of the glass
# shows the glass's thickness, the scratches that light up when a lamp or the muzzle shines on the scratches, the player's breath, and what the glass
# reflects of the cabin: the candle, the gauges, and the player's own face, lit from below. The middle always stays the clearest.

const Gore := preload("res://game/gore.gd")
const CELL := 0.005 # metres
const W := 260
const H := 122
enum {BLOOD, SLIME, CRACK, WATER} # what each of the four bytes of a cell is
const RUNS_OFF := 90 # and how much water loses. A drop is gone after three seconds, and in the middle after one, because the player has to see every enemy in time
const DRIES := 7 # how much of 255 blood loses each time the blood's row comes round, about once a second. Fresh blood loses more, and in the middle twice as much,
const CLEAR := Vector2i(62, 34) # which is this many blocks to each side, because the player has to see through there
const MOST_RUNS := 46
const SHAKES := 0.35 # seconds a crack takes to run across
const FACE := [ # the player's, from the top. The brighter, the more of the candle falls on the face: 0 is darkness
	"0000111111110000",
	"0001111111111000",
	"0011111111111100",
	"0111111111111110",
	"0111111111111110",
	"0112222112222110",
	"0100001221000010",
	"0100X02222X00010",
	"0100001221000010",
	"0122221221222210",
	"0133322222233310",
	"0123322222233210",
	"0022333333332200",
	"0022300000032200",
	"0012333333332100",
	"0002344444432000",
	"0000244444420000",
	"0000023333200000"]

const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, depth_draw_never, shadows_disabled, cull_back;
uniform sampler2D now : filter_nearest, repeat_disable;
uniform sampler2D old : filter_nearest, repeat_disable; // dust, scratches, where a sleeve once wiped the glass
uniform sampler2D face : filter_nearest, repeat_disable;
uniform float lit = 1.0; // how bright the cabin is
uniform vec3 candle = vec3(1.0, 0.68, 0.35);
uniform vec4 lamp = vec4(0.0); // where a lamp outside shines through: x, y, how strongly, how wide
uniform vec3 lamp_color = vec3(1.0);
uniform vec4 blaze = vec4(0.0); // and the gun
uniform float breath = 0.0; // on the inside, 0 to 1
uniform float dark = 0.5; // how dark the outside is, which is when glass shows what's behind the player
uniform vec3 gauges = vec3(0.0); // both needles, and whether the eyes are shut
uniform vec2 sway = vec2(0.0);
uniform float heading = 0.0; // which way the player looks
uniform float wrecked = 0.0; // 0 to 1
uniform sampler2D outside_there : hint_screen_texture, repeat_disable, filter_linear_mipmap;

const vec2 SIZE = vec2(260.0, 122.0);
const float CELL = 0.005;

float dice(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}
void over(inout vec4 all, vec3 color, float much) { // in front of what's there already
	all = vec4(color * much, much) + all * (1.0 - much);
}
float shines(vec4 s, vec2 p) {
	vec2 off = (p - s.xy) / max(s.w, 0.01);
	return s.z / (1.0 + dot(off, off) * 4.0);
}
void fragment() {
	vec2 c = floor(UV * SIZE);
	vec2 p = vec2(c.x + 0.5 - SIZE.x * 0.5, SIZE.y * 0.5 - c.y - 0.5) * CELL; // metres from the middle, up is up
	float wide = p.y < 0.12 ? mix(0.47, 0.645, (p.y + 0.3) / 0.42) : mix(0.645, 0.48, (p.y - 0.12) / 0.19);
	float edge = min(min(wide - abs(p.x), p.y + 0.3), 0.305 - p.y); // to the nearest end of the window
	if (edge < -CELL) {
		discard;
	}
	vec4 is = texture(now, UV), was = texture(old, UV);
	vec2 px = 1.0 / SIZE;
	float n = dice(c), n4 = dice(floor(c / 4.0));
	float outside = shines(lamp, p), fire = shines(blaze, p);
	vec3 light = lamp_color * outside + vec3(1.0, 0.72, 0.35) * fire;
	vec4 all = vec4(0.0);
	// Whatever is bright out there, an explosion, a glowing grate, a fire, lights up the dirt on the glass right before the bright spot (the user's pick, point 106 of issue 86).
	vec3 there = textureLod(outside_there, SCREEN_UV, 5.0).rgb;
	float dazzles = smoothstep(0.35, 1.8, max(there.r, max(there.g, there.b))); // not the haze of a bright room, or the whole glass would always be dusty
	vec3 glare = to_screen(min(there, 3.0)) * dazzles;

	// The glass: hardly there in the middle, and greener the more glass the player looks through. At the edge the player sees how thick the glass is.
	float deep = smoothstep(0.16, 0.0, edge);
	over(all, vec3(0.2, 0.42, 0.34) * (0.25 + 0.5 * lit) + light * 0.2, 0.028 + 0.17 * floor(deep * 5.0) / 5.0);
	if (edge < 0.036) {
		float ring = floor(edge / 0.012);
		vec3 rim = ring < 1.0 ? vec3(0.1, 0.3, 0.24) : ring < 2.0 ? vec3(0.42, 0.86, 0.7) : vec3(0.13, 0.34, 0.27);
		float lift = p.y < -0.05 ? 1.25 : 0.7; // the candle stands below
		over(all, rim * (0.7 + 0.6 * n4) * (0.12 + 0.75 * lit * lift) + light * 0.6, ring < 1.0 ? 0.92 : ring < 2.0 ? 0.7 : 0.42);
	}
	// Two bands of light lie across the glass, and slide over the glass as the player turns.
	float band = fract((p.x + p.y * 0.55) * 0.62 + heading * 0.35);
	float sheen = (band > 0.36 && band < 0.45 ? 1.0 : band > 0.48 && band < 0.505 ? 0.8 : 0.0) * (0.75 + 0.5 * n4);
	over(all, vec3(0.62, 0.74, 0.74) * (0.35 + 0.4 * lit) + light * 0.8, sheen * (0.075 + 0.04 * smoothstep(0.25, 0.0, edge) + 0.12 * (outside + fire)));
	// Dirt in the corners and along the bottom, and what a sleeve left when the glass was wiped.
	over(all, vec3(0.32, 0.29, 0.24) * (0.3 + 0.5 * lit) + light * 0.5 + glare * (0.7 + 0.6 * n), was.r * (0.8 + 0.4 * n));
	over(all, vec3(0.5, 0.56, 0.55) * (0.2 + 0.4 * lit) + light + glare, was.b * (0.35 + outside + fire + 1.6 * dazzles));
	over(all, glare * 1.1, step(0.93, n) * dazzles * (0.12 + 0.24 * n4)); // and fine dust everywhere, which nobody sees in the dark
	// Scratches: the player only sees scratches when something shines on the glass.
	float cut = was.g * (0.05 + 0.1 * lit + outside * 1.6 + fire * 1.9 + dazzles * 0.9);
	over(all, vec3(0.75, 0.85, 0.82) * 0.6 + light * 1.4 + glare, min(cut, 0.85));

	// Rain, on the outside: every drop is a small lens, dark at the top and bright below, and the drop lets the player see through.
	if (is.a > 0.02) {
		float above = texture(now, UV - vec2(0.0, px.y)).a, below = texture(now, UV + vec2(0.0, px.y)).a;
		vec3 drop = above < 0.02 ? vec3(0.03, 0.05, 0.07) : below < 0.02 ? vec3(0.7, 0.8, 0.88) : vec3(0.3, 0.38, 0.45);
		over(all, drop * (0.6 + 0.4 * n) + light * 0.7, min(is.a * 1.2, above < 0.02 || below < 0.02 ? 0.42 : 0.18));
	}
	// Cracks run through the whole glass. The glass that broke away beside the cracks is white.
	if (is.b > 0.02) {
		float beside = texture(now, UV - px).b;
		vec3 sharp = is.b > 0.6 ? vec3(0.78, 0.94, 0.9) : vec3(0.4, 0.55, 0.53);
		over(all, sharp * (0.3 + 0.35 * lit + 0.3 * n) + light * 1.3 + candle * 0.12 * lit, clamp(is.b * 1.1 - 0.25 * step(0.02, beside), 0.12, 0.86));
	}
	// Blood and worse, thick where the blood is fresh.
	float thick = max(is.r, is.g);
	if (thick > 0.03) {
		float above = max(texture(now, UV - vec2(0.0, px.y)).r, texture(now, UV - vec2(0.0, px.y)).g);
		float left = max(texture(now, UV - vec2(px.x, 0.0)).r, texture(now, UV - vec2(px.x, 0.0)).g);
		vec3 stuff = is.r >= is.g ? mix(vec3(0.3, 0.012, 0.012), vec3(0.42, 0.0, 0.004), thick) : mix(vec3(0.2, 0.25, 0.03), vec3(0.46, 0.62, 0.1), thick);
		float bump = (above < 0.03 ? 0.5 : 0.0) + (left < 0.03 ? 0.2 : 0.0); // the blood's upper edge catches the light
		vec3 wet = stuff * (0.55 + 0.5 * n + bump) * (0.45 + 0.55 * lit) + stuff * (light + glare * (2.2 - 1.4 * thick)) * 1.2; // light comes through where the blood is thin
		if (thick > 0.45 && n > 0.965) {
			wet += vec3(0.5) * (0.3 * lit + outside + fire); // a glint
		}
		float aims = smoothstep(0.34, 0.14, length(p * vec2(0.62, 1.0))); // where the player aims, blood is only a red film
		over(all, wet, clamp(0.35 + thick * 1.1, 0.0, 0.95) * (1.0 - 0.55 * aims));
	}

	// On the inside: breath, in blocks that come and go.
	float mist = breath * smoothstep(0.34, 0.0, length((p - vec2(0.0, -0.2)) * vec2(0.85, 1.35)));
	mist *= (0.55 + 0.75 * n4) * smoothstep(-0.07, -0.17, p.y); // never as high as the player aims
	over(all, vec3(0.5, 0.56, 0.58) * (0.16 + 0.5 * lit) + light * 0.5, floor(clamp(mist, 0.0, 0.6) * 9.0) / 9.0);
	// And what the glass reflects, the clearer the darker the outside is. The candle:
	float reflects = (0.55 + 0.45 * dark) * lit * (1.0 - 0.5 * smoothstep(0.34, 0.14, length(p * vec2(0.62, 1.0)))); // half as clear where the player aims
	vec2 q = p - sway;
	vec2 flame = q - vec2(0.015, -0.075);
	if (abs(flame.x) < 0.006 && abs(flame.y) < 0.016) {
		over(all, candle * 1.6, 0.6 * reflects);
	} else if (length(flame) < 0.05) {
		over(all, candle, 0.1 * reflects);
	}
	// both gauges, the wrong way round,
	for (int i = 0; i < 2; i++) {
		vec2 g = q - vec2(i == 0 ? 0.095 : -0.065, -0.1);
		g = floor(g / 0.006 + 0.5) * 0.006;
		float r = length(g);
		if (r < 0.045) {
			float turn = i == 0 ? gauges.x : gauges.y;
			vec2 hand = vec2(-sin(turn), -cos(turn));
			bool needle = abs(dot(g, vec2(-hand.y, hand.x))) < 0.005 && dot(g, hand) > -0.004;
			over(all, needle ? vec3(1.0, 0.25, 0.1) : r > 0.034 ? candle * 0.75 : vec3(0.6, 0.5, 0.36), (needle ? 0.6 : r > 0.034 ? 0.36 : 0.16) * reflects);
		}
	}
	// and the face of the player who looks through the glass.
	vec2 f = (q * vec2(1.0, 1.0) - vec2(0.17, 0.055)) / vec2(0.15, 0.17) + 0.5;
	if (f.x > 0.0 && f.x < 1.0 && f.y > 0.0 && f.y < 1.0) {
		float skin = texture(face, vec2(f.x, 1.0 - f.y)).r;
		bool eye = skin > 0.95;
		skin = eye ? (gauges.z > 0.5 ? 0.3 : 0.6) : skin;
		if (skin > 0.02) {
			over(all, eye ? candle * 0.8 + 0.15 : candle * (0.25 + 0.75 * skin), (0.14 + 0.42 * skin) * reflects);
		}
	}
	// Shot to pieces, the whole glass is as white as ice between the cracks, and only the middle still lets the player see something.
	if (wrecked > 0.0) {
		vec2 shard = floor((c + vec2(dice(floor(c.yy / 9.0)) * 7.0, 0.0)) / vec2(11.0, 9.0));
		float milk = wrecked * smoothstep(0.06, 0.4, length(p * vec2(0.8, 1.35)) + 0.25 * (dice(shard) - 0.5));
		over(all, vec3(0.62, 0.72, 0.7) * (0.12 + 0.4 * lit) * (0.6 + 0.8 * dice(shard + 7.0)) + light * 0.8, milk * (0.45 + 0.4 * dice(shard + 3.0)));
	}
	ALBEDO = all.rgb / max(all.a, 0.001);
	ALPHA = all.a;
	ALBEDO = to_light(ALBEDO);
}
"""

static var shader: Shader
static var old_glass: ImageTexture # dirt and scratches, the same in every coffin
static var face_of: ImageTexture

var m: Node3D # the coffin
var cells := PackedByteArray()
var picture: Image
var seen: ImageTexture
var look := ShaderMaterial.new()
var changed := false
var row := 0 # which one dries next
var stained := PackedByteArray() # 1 for each row with a stain
var runs: Array[Array] = [] # what runs down the glass: [x, y, how fast, how much is left, blood, slime or water]
var growing: Array[Array] = [] # cracks that aren't done yet: [cells, how far the crack is]
var cracks := 0
var drops: Node
var huff: Node
var breathing_out := false
var breath := 0.0
var scared := 0.0 # seconds the player still breathes hard
var blinks := 3.0
var lamps: Array = []
var of_level: Node3D
var looked := 0.0
var nearest: OmniLight3D # the lamp that shines in the most
var lamp := Vector4.ZERO
var lamp_color := Vector3.ONE

# So that no part of the glass has to be made while a player plays.
static func prepare() -> void:
	if shader:
		return
	shader = Shader.new()
	shader.code = LOOK
	old_glass = ImageTexture.create_from_image(Image.create_empty(W, H, false, Image.FORMAT_RGBA8))
	var small := Image.create_empty(16, FACE.size(), false, Image.FORMAT_R8)
	for y in FACE.size():
		for x in 16:
			var c: String = FACE[y][x]
			small.set_pixel(x, y, Color(1.0 if c == "X" else c.to_int() / 5.0, 0, 0))
	face_of = ImageTexture.create_from_image(small)
	Gore.later(dirty, func(made: PackedByteArray) -> void: old_glass.update(Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, made)))

# On another thread, so everything has a type.
static func dirty() -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1931
	var all := PackedByteArray()
	all.resize(W * H * 4)
	for y in H:
		for x in W:
			var up := float(H - y) * CELL
			var aside := absf(float(x) - W * 0.5) * CELL
			var corner := smoothstep(0.36, 0.62, aside + maxf(0.12 - up, 0.0) * 1.6 + maxf(up - 0.52, 0.0)) # in the corners
			var low := smoothstep(0.075, 0.0, up - 0.02)
			var dust := maxf(corner, low) * (0.25 + 0.75 * rng.randf())
			dust = floorf(dust * 4.0) * 0.25
			all[(x + W * y) * 4] = int(dust * 0.62 * 255.0)
			all[(x + W * y) * 4 + 3] = 255
	for k in 5: # wiped, in an arc, each finger of a rag beside the last
		var middle := Vector2(rng.randf_range(40.0, 220.0), rng.randf_range(130.0, 210.0))
		var far := rng.randf_range(70.0, 150.0)
		var from := rng.randf_range(-2.2, -1.7)
		for f in 9:
			var strong := rng.randi_range(10, 34)
			for i in 90:
				if rng.randf() < 0.12:
					continue
				var at := middle + Vector2.from_angle(from + float(i) * 0.011) * (far + float(f) * 1.6)
				dab(all, int(at.x), int(at.y), 2, strong)
	for k in 26: # scratches, some with a second scratch right beside
		var at := Vector2(rng.randf_range(0.0, float(W)), rng.randf_range(0.0, float(H)))
		var way := Vector2.from_angle(rng.randf_range(-0.5, 0.5) + (PI * 0.5 if rng.randf() < 0.3 else 0.0))
		var strong := rng.randi_range(70, 230)
		for i in rng.randi_range(8, 60):
			at += way
			way = way.rotated(rng.randf_range(-0.03, 0.03))
			dab(all, int(at.x), int(at.y), 1, strong)
			if k % 4 == 0:
				dab(all, int(at.x) + 1, int(at.y) + 3, 1, strong >> 1)
	return all

static func dab(all: PackedByteArray, x: int, y: int, what: int, much: int) -> void:
	if x >= 0 and x < W and y >= 0 and y < H:
		var i := (x + W * y) * 4 + what
		all[i] = maxi(all[i], much)

# One to draw while the game loads, or the first real one would make a late frame.
static func sample() -> MeshInstance3D:
	prepare()
	var sheet := MeshInstance3D.new()
	sheet.mesh = QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = 20
	sheet.material_override = mat
	return sheet

func _init(coffin: Node3D) -> void:
	m = coffin
	prepare()
	var quad := QuadMesh.new()
	quad.size = Vector2(W, H) * CELL
	mesh = quad
	position = Vector3(0, 0, -0.467)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cells.resize(W * H * 4)
	stained.resize(H)
	picture = Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, cells)
	seen = ImageTexture.create_from_image(picture)
	look.shader = shader
	look.render_priority = 20 # nothing out there is nearer
	look.set_shader_parameter("now", seen)
	look.set_shader_parameter("old", old_glass)
	look.set_shader_parameter("face", face_of)
	material_override = look

# --- What gets on the glass ---

# From metres to the glass's grid. Up is up, and 0 is the middle.
static func cell(at: Vector2) -> Vector2:
	return Vector2(at.x / CELL + W * 0.5, H * 0.5 - at.y / CELL)

func put(x: int, y: int, what: int, much: int) -> void:
	if x < 0 or x >= W or y < 0 or y >= H:
		return
	var i := (x + W * y) * 4 + what
	if cells[i] < much:
		cells[i] = much
		stained[y] = 1
		changed = true

# How many cells have some of the given stuff.
func many(what := BLOOD) -> int:
	var n := 0
	for i in range(what, cells.size(), 4):
		n += int(cells[i] > 8)
	return n

# A blot with ragged edges, and any blood too much for the blot runs down.
func blot(at: Vector2, big: float, what := BLOOD) -> void:
	var c := cell(at)
	var r := big / CELL
	var flat := randf_range(0.7, 1.4)
	for y in range(int(c.y - r * 1.4) - 1, int(c.y + r * 1.4) + 2):
		for x in range(int(c.x - r * 1.4) - 1, int(c.x + r * 1.4) + 2):
			var far := Vector2((x - c.x) / flat, (y - c.y) * flat).length() / maxf(r, 0.5)
			if far < 0.72 + randf() * 0.5:
				put(x, y, what, int(255 * clampf(1.15 - far * 0.55, 0.3, 1.0)))
	if big > 0.009 and randf() < 0.75:
		run(Vector2(c.x + randf_range(-0.5, 0.5) * r, c.y + r * 0.5), big * 900 * randf_range(0.7, 1.4), what)

func run(c: Vector2, much: float, what := BLOOD) -> void:
	if runs.size() >= MOST_RUNS:
		runs.pop_front()
	runs.append([c.x, c.y, randf_range(8, 30), much, what])

# Drops all over the glass, more drops towards the given place.
func splash(n: int, what := BLOOD, towards := Vector2.ZERO) -> void:
	for i in n:
		var big := randf_range(0.004, 0.01) if randf() < 0.72 else randf_range(0.011, 0.024)
		blot(Vector2(clampf(randfn(towards.x, 0.2), -0.6, 0.6), clampf(randfn(towards.y, 0.11), -0.28, 0.29)), big, what)

# A hand slid down there: the heel of the hand, and four lines after the heel.
func smear(at: Vector2) -> void:
	blot(at, 0.02)
	var c := cell(at)
	for k in 4:
		var x := c.x - 7 + k * 4.5
		var y := c.y - randf_range(3, 7)
		var strong := randi_range(120, 230)
		for i in randi_range(16, 34):
			if randf() < 0.15:
				strong = int(strong * 0.8)
			for w in 2:
				put(int(x + i * 0.05) + w, int(y + i), BLOOD, strong)

# Where a blow landed. much: 1 for one that nearly comes through.
func crack(at: Vector2, much := 1.0) -> void:
	cracks += 1
	var from := cell(at)
	var spokes := randi_range(6, 9)
	var all: Array[Vector2i] = []
	var tips: Array[Vector2] = []
	var ways: Array[float] = []
	for k in spokes:
		tips.append(from)
		ways.append(k * TAU / spokes + randf_range(-0.3, 0.3))
	var long := int(lerpf(20, 74, much))
	var bent := 8 # how many cells between two kinks
	for i in long:
		for k in spokes:
			if tips[k] == Vector2.INF or i > long * (0.45 + 0.55 * absf(sin(k * 2.4 + from.x))):
				continue
			if i % bent == bent - 1:
				ways[k] = k * TAU / spokes + randf_range(-0.45, 0.45) # each kink back to where the crack was going
				if randf() < 0.42: # and one goes across to the next spoke
					var over: Vector2 = tips[(k + 1) % spokes]
					if over != Vector2.INF:
						for j in int(tips[k].distance_to(over)):
							all.append(Vector2i(tips[k].move_toward(over, j)) + Vector2i(0, 1 << 12)) # finer
			tips[k] += Vector2.from_angle(ways[k])
			all.append(Vector2i(tips[k]))
	growing.append([all, 0.0])
	for i in 26: # crushed, right there
		var chip := from + Vector2.from_angle(randf() * TAU) * randf_range(0, 4.5 * much + 1)
		put(int(chip.x), int(chip.y), CRACK, randi_range(150, 255))

func wipe() -> void:
	cells.fill(0)
	stained.fill(0)
	runs.clear()
	changed = true

# --- Every step ---

func step(delta: float) -> void:
	for i in range(runs.size() - 1, -1, -1):
		var r := runs[i]
		var before := int(r[1])
		r[1] += r[2] * delta
		r[2] = maxf(r[2] + randf_range(-60, 58) * delta, 3.0) # the run stops, and goes on
		if int(r[1]) == before:
			continue
		r[3] -= 1.0
		if randf() < 0.1:
			r[0] += randf_range(-1, 1)
		var x := int(r[0])
		var y := int(r[1])
		var strong := int(clampf(110 + r[3] * 7, 60, 255)) if r[4] != WATER else 120
		put(x, y, r[4], strong)
		if r[4] != WATER and r[3] > 6:
			put(x + 1, y, r[4], strong)
			put(x - 1, y + 1, r[4], strong >> 1)
		elif r[4] == WATER:
			put(x, y - 1, WATER, 150)
			put(x + 1, y, WATER, 90)
		if r[3] <= 0 or y >= H:
			runs.remove_at(i)
	for i in range(growing.size() - 1, -1, -1):
		var g := growing[i]
		var all: Array = g[0]
		var from := int(all.size() * g[1])
		g[1] = minf(g[1] + delta / SHAKES, 1.0)
		for k in range(from, int(all.size() * g[1])):
			var c: Vector2i = all[k]
			var fine := c.y >= 1 << 11
			put(c.x, c.y - (1 << 12) if fine else c.y, CRACK, 110 if fine else 235)
		if g[1] >= 1:
			growing.remove_at(i)
	rains(delta)
	for k in 2:
		dries()
	if changed and Engine.get_physics_frames() % 2 == 0:
		changed = false
		picture.set_data(W, H, false, Image.FORMAT_RGBA8, cells)
		seen.update(picture)

# One row at a time, so drying costs next to nothing.
func dries() -> void:
	row = (row + 1) % H
	if not stained[row]:
		return
	var left := false
	var i := W * row * 4
	var wet: bool = m.arena.rains_on(maxi(m.arena.wave, 1))
	var less := DRIES * (2 if wet else 1) # rain washes the blood off
	var middle := absi(row - H / 2) < CLEAR.y
	for x in W:
		if cells[i] or cells[i + 1] or cells[i + 3]:
			var off := less + (maxi(cells[i], cells[i + 1]) >> 6) * 7
			if middle and absi(x - W / 2) < CLEAR.x:
				off *= 2
			cells[i] = maxi(cells[i] - off, 0)
			cells[i + 1] = maxi(cells[i + 1] - off, 0)
			cells[i + 3] = maxi(cells[i + 3] - RUNS_OFF * (3 if middle and absi(x - W / 2) < CLEAR.x else 1), 0)
			left = true
		elif cells[i + 2]:
			left = true
		i += 4
	stained[row] = int(left)
	changed = changed or left

func hush() -> void:
	m.arena.hush(drops)
	m.arena.hush(huff)
	drops = null
	huff = null
	breathing_out = false

func rains(delta: float) -> void:
	var arena: Node3D = m.arena
	var wet: float = arena.city.pours * (1 - arena.dry)
	if m.worn() and wet >= 0.05:
		if not is_instance_valid(drops):
			drops = arena.sounds.play_on("pane_rain", null, 1.0, 0.0, self)
		if is_instance_valid(drops):
			drops.volume_db = arena.Sfx.LEVELS.pane_rain + linear_to_db(sqrt(wet))
	elif is_instance_valid(drops):
		arena.hush(drops)
		drops = null
	if arena.city.pours * (1 - arena.dry) < 0.05:
		return
	for k in 2:
		if randf() > delta * 22 * arena.city.pours:
			continue
		var c := Vector2(randf_range(10, W - 10), randf_range(2, H - 12))
		if randf() < 0.7 and absf(c.x - W / 2) < CLEAR.x and absf(c.y - H / 2) < CLEAR.y:
			continue
		var big := 2 if randf() < 0.45 else 1
		for y in big + 1:
			for x in big:
				put(int(c.x) + x, int(c.y) + y, WATER, 255)
		if randf() < 0.45: # the drop was one too many, and runs down
			run(c, randf_range(20, 90), WATER)
			runs[-1][2] = randf_range(60, 130)

# --- Every frame ---

func show_pane(delta: float, lit: float, needles: Vector2, candle: Color) -> void:
	var arena: Node3D = m.arena
	scared = maxf(scared - delta, 0)
	# The breath goes out, on the glass, and off the glass again. The breath is always there, and thick when the player is afraid.
	var out := smoothstep(0.1, 0.8, sin(m.since * (4.6 if scared > 0 else 1.9)))
	if m.worn() and scared > 0 and out > 0.2:
		if not breathing_out:
			huff = arena.play("pane_breath", null, randf_range(0.94, 1.1), -3 * (1 - minf(scared, 1)), self)
		breathing_out = true
	else:
		breathing_out = false
	breath = move_toward(breath, out * (0.2 + 0.7 * minf(scared / 1.5, 1.0)), delta * (2.6 if out > 0.2 else 0.55))
	blinks -= delta
	if blinks < -0.13:
		blinks = randf_range(1.5, 5.0)
	looked -= delta
	if looked <= 0:
		looked = 0.25
		look_for_lamps()
	var cam: Transform3D = global_transform.affine_inverse()
	var shines := Vector4.ZERO
	if is_instance_valid(nearest) and nearest.visible:
		var at: Vector3 = cam * nearest.global_position + Vector3(0, 0, -0.467) # as seen from the eyes
		if at.z < -0.6:
			var far := at.length()
			shines = Vector4(at.x / -at.z * 0.467, at.y / -at.z * 0.467, clampf(nearest.light_energy * 1.6 / far, 0, 0.55), 0.16)
			var c: Color = nearest.light_color
			lamp_color = lamp_color.lerp(Vector3(c.r, c.g, c.b), 0.2)
	lamp = lamp.lerp(shines, 1 - exp(-delta * 12))
	look.set_shader_parameter("lit", lit)
	look.set_shader_parameter("candle", Vector3(candle.r, candle.g, candle.b))
	look.set_shader_parameter("lamp", lamp)
	look.set_shader_parameter("lamp_color", lamp_color)
	look.set_shader_parameter("blaze", Vector4(0.26, -0.14, 0.75 if m.flash > 0 else 0.0, 0.24))
	look.set_shader_parameter("breath", breath)
	look.set_shader_parameter("dark", clampf(0.45 + arena.gloom, 0, 1))
	look.set_shader_parameter("gauges", Vector3(needles.x, needles.y, float(blinks < 0)))
	look.set_shader_parameter("heading", m.me.rotation.y + m.me.camera.rotation.x * 0.4)
	look.set_shader_parameter("sway", Vector2(m.cab_now.origin.x, m.cab_now.origin.y) * -0.5)
	look.set_shader_parameter("wrecked", clampf(inverse_lerp(0.2, 0.0, m.share()), 0, 1) if m.mood != "critical" else 1.0)

# Which one shines in from ahead the most.
func look_for_lamps() -> void:
	var arena: Node3D = m.arena
	if of_level != arena.level or lamps.is_empty():
		of_level = arena.level
		lamps = arena.level.find_children("*", "OmniLight3D", true, false)
	var best := 0.02
	nearest = null
	for l: Variant in lamps:
		if not is_instance_valid(l) or not l.is_visible_in_tree():
			continue
		var to: Vector3 = l.global_position - global_position
		var ahead := to.normalized().dot(-global_basis.z)
		var much: float = l.light_energy / maxf(to.length(), 1.0) * smoothstep(0.45, 0.9, ahead)
		if much > best:
			best = much
			nearest = l
