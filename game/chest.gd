extends Control
# The player's heart, in a cage of ribs, at the bottom left. The blood in the heart is the player's health and the ribs are the player's breath. The heart beats when
# hud.gd says so. Built from blocks once, and moved by a shader, so the heart costs nothing to look at.

const HIGH := 62.0 # from the middle to the top of the cage
const BLOCK := 0.152 # of the heart, which is about 2 wide and 2 tall
const DEPTH := Vector2(0.42, -0.36) # what's behind shows up to the right
const LOOK := """
shader_type canvas_item;
#include "res://game/light.gdshaderinc"
uniform bool light = false; // the screen wants light, not screen colours (film.gd)
uniform float beat; // 1 at every heartbeat, falling
uniform float level = 1.0; // of the blood in the heart
uniform float level_was = 1.0; // which the blood sinks from
uniform float danger; // 0-1
uniform bool bone; // the ribs
uniform float air = 1.0; // the breath left
uniform float winded;
varying float high;
void vertex() {
	high = UV.y;
	if (bone) {
		VERTEX.x *= 1.0 + 0.05 * beat + winded * 0.04 * sin(TIME * 21.0);
	} else {
		float late = clamp(beat * 1.15 - (0.5 - UV.y) * 0.3, 0.0, 1.0); // from the top down
		float squeeze = sin(late * 3.14159) * (0.15 + danger * 0.07);
		VERTEX *= 1.0 - squeeze;
		VERTEX.x += VERTEX.y * squeeze * 0.35; // and the heart twists
		VERTEX += vec2(sin(TIME * 23.0), cos(TIME * 27.0)) * danger * danger * 0.012; // half a pixel, measured before the heart is drawn larger. The heart stays in place and only beats (the user)
	}
}
void fragment() {
	vec4 c = light ? vec4(to_screen(COLOR.rgb), COLOR.a) : COLOR;
	if (bone) {
		float full = smoothstep(air + 0.04, air - 0.06, high);
		vec3 lit = mix(c.rgb, vec3(0.95, 0.2, 0.12) * (0.75 + 0.25 * sin(TIME * 14.0)), max(winded, smoothstep(0.35, 0.05, air) * 0.8));
		c.rgb = mix(c.rgb * vec3(0.2, 0.18, 0.18), lit, full);
	} else {
		float full = smoothstep(level + 0.025, level - 0.025, high);
		float lost = smoothstep(level_was + 0.02, level_was - 0.02, high) * (1.0 - full);
		vec3 dead = vec3(dot(c.rgb, vec3(0.4, 0.4, 0.2))) * vec3(0.4, 0.34, 0.38) + 0.03;
		vec3 live = c.rgb * (0.85 + beat * 0.95) + vec3(0.16, 0.0, 0.0) * beat;
		c.rgb = mix(dead, live, full) + lost * vec3(0.75, 0.12, 0.05);
	}
	COLOR = light ? vec4(to_light(c.rgb), c.a) : c;
}
"""

static var meshes := {}

var parts: Array[Control] = []
var looks: Array[ShaderMaterial] = []
var level := 1.0
var urge := 0.0 # how much the heart asks to be looked at, 0-1

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not meshes:
		meshes = {heart = heart(), back = cage(true), front = cage(false)}
	var shader := Shader.new() # one shader for all three, or the shaders take three times as long to prepare
	shader.code = LOOK
	for n: String in ["back", "heart", "front"]:
		var c := Control.new()
		c.mouse_filter = MOUSE_FILTER_IGNORE
		var look := ShaderMaterial.new()
		look.shader = shader
		look.set_shader_parameter("bone", n != "heart")
		c.material = look
		c.draw.connect(func() -> void: c.draw_mesh(meshes[n], null, Transform2D.IDENTITY.scaled(Vector2.ONE * (HIGH if n != "heart" else HIGH * 0.72))))
		parts.append(c)
		looks.append(look)
		add_child(c)

# share: of the player's health. seen: 0-1, how clearly the heart is there, and ribs the same for the ribs.
func show_state(share: float, breath: float, winded: bool, danger: float, beat: float, seen: float, ribs: float, delta: float) -> void:
	visible = seen > 0.01 or ribs > 0.01
	level = lerpf(level, share, 1 - exp(-delta * 3.5)) if share < level else share
	if not visible:
		return
	modulate.a = 1
	parts[0].modulate.a = ribs
	parts[1].modulate.a = seen
	parts[2].modulate.a = ribs
	var to := {beat = beat, level = 0.02 + share * 0.96, level_was = 0.02 + level * 0.96, danger = danger, air = breath, winded = float(winded)}
	for look in looks:
		for key: String in to:
			look.set_shader_parameter(key, to[key])
	scale = Vector2.ONE * (0.94 + 0.2 * danger + 0.05 * beat * danger)

# Which blocks a heart has: a fat lump leaning to one side, the two chambers on top, and the pipes that come out of the heart.
static func flesh(p: Vector3) -> String:
	var t := inverse_lerp(-1.0, 0.36, p.y)
	if t >= 0 and t <= 1:
		var r := 0.13 + 0.62 * pow(t, 0.62) * (1 - 0.18 * smoothstep(0.75, 1, t))
		if Vector2(p.x - lerpf(0.34, -0.02, pow(t, 0.8)), p.z * 1.15).length() < r:
			return "fat" if absf(p.x + 0.12 - (p.y + 0.3) * 0.42) < 0.085 and p.z < 0 else "muscle"
	if p.distance_to(Vector3(-0.46, 0.38, 0)) < 0.34 or p.distance_to(Vector3(0.44, 0.4, 0.05)) < 0.31:
		return "lobe"
	if p.y > 0.3:
		if Vector2(p.x - 0.02 - 0.32 * smoothstep(0.75, 1.02, p.y), p.z + 0.05).length() < 0.2 and p.y < 1.02:
			return "aorta"
		if Vector2(p.x + 0.42 - 0.12 * (1 - p.y), p.z - 0.25).length() < 0.15 and p.y < 0.98:
			return "vein"
		if absf(p.y - 0.72 - p.x * 0.1) < 0.11 and p.x > 0.1 and p.x < 0.82 and absf(p.z - 0.2) < 0.14:
			return "vein"
	return ""

static func heart() -> ArrayMesh:
	var paint := {muscle = Color("b5140f"), fat = Color("c98a4a"), lobe = Color("8d0d14"), aorta = Color("d8463a"), vein = Color("4a2348")}
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var ups := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var many := Vector3i(13, 14, 9)
	var at := func(i: Vector3i) -> Vector3: return Vector3(i.x - (many.x - 1) / 2.0, i.y - (many.y - 1) / 2.0, i.z - (many.z - 1) / 2.0) * BLOCK
	for z in range(many.z - 1, -1, -1): # from the back
		for y in many.y:
			for x in many.x:
				var i := Vector3i(x, y, z)
				var what := flesh(at.call(i))
				if not what:
					continue
				var color: Color = paint[what].darkened(rng.randf() * 0.3).lerp(Color("e8402c"), 0.35 * float(what == "muscle" and rng.randf() < 0.16))
				color = color.darkened(0.3 * z / many.z)
				var p: Vector3 = at.call(i) - Vector3.ONE * BLOCK / 2
				var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, -v.y) + DEPTH * v.z
				var b := BLOCK
				var up := (y + 0.5) / many.y
				for face: Array in [[Vector3i(0, 1, 0), 1.35, [Vector3(0, b, 0), Vector3(0, b, b), Vector3(b, b, b), Vector3(b, b, 0)]], [Vector3i(1, 0, 0), 0.55, [Vector3(b, 0, 0), Vector3(b, b, 0), Vector3(b, b, b), Vector3(b, 0, b)]], [Vector3i(0, 0, -1), 1.0, [Vector3(0, 0, 0), Vector3(0, b, 0), Vector3(b, b, 0), Vector3(b, 0, 0)]]]:
					if flesh(at.call(i + face[0])):
						continue
					var lit := Color(color.r * face[1], color.g * face[1], color.b * face[1])
					for k: int in [0, 1, 2, 0, 2, 3]:
						points.append(flat.call(p + face[2][k]))
						colors.append(lit)
						ups.append(Vector2(0, up))
	return made(points, colors, ups)

# The ribs, five on each side. The ribs at the back go behind the heart, and the ends of the ribs in front of the heart.
static func cage(back: bool) -> ArrayMesh:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var ups := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 5:
		var up := (k + 0.5) / 5
		var wide := [0.86, 1.02, 1.06, 0.98, 0.76][k] as float
		var y := lerpf(0.62, -0.84, up)
		for side: float in [-1.0, 1.0]:
			if back:
				for j in 9: # an arch, block by block
					var a := lerpf(-1.35, 0.5, j / 8.0)
					slab(points, colors, ups, Vector2(side * cos(a) * wide, y + sin(a) * 0.3 + 0.1), side * (a + PI / 2) * 0.5, Vector2(0.17, 0.115), Color("d8ccb0").darkened(0.16 + 0.3 * (1 - j / 8.0) + rng.randf() * 0.1), up)
			else:
				for j in 4:
					var t := j / 3.0
					slab(points, colors, ups, Vector2(side * lerpf(wide * 0.92, wide * 0.6, t * t), y + 0.24 + t * 0.13), side * lerpf(1.2, 0.5, t), Vector2(0.16, 0.12), Color("efe4c8").darkened(rng.randf() * 0.12), up)
	return made(points, colors, ups)

static func slab(points: PackedVector2Array, colors: PackedColorArray, ups: PackedVector2Array, at: Vector2, turn: float, size: Vector2, color: Color, up: float) -> void:
	for part: Array in [[Vector2(0.02, 0.035), color.darkened(0.7)], [Vector2.ZERO, color]]: # the block's shadow, then the block
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			points.append(at + part[0] + (corner * size / 2).rotated(turn))
			colors.append(part[1])
			ups.append(Vector2(0, up))

static func made(points: PackedVector2Array, colors: PackedColorArray, ups: PackedVector2Array) -> ArrayMesh:
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = points
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_TEX_UV] = ups
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh
