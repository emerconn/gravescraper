extends Control
# What gets on the player's eyes: blood that lands on the eyes, sticks, runs down and dries; the veins in the eyes, which swell with every beat of
# the player's heart; the dark that closes in when the player is dying; and the player's breath on the cold air. hud.gd says how bad the state is.
# The blood is drawn into a small picture that is never wiped, only dried a little each time, so drops leave trails and flow
# together. A shader then makes the blood wet. All of the blood stays away from the middle of the view.
# What runs down is a second picture, a dot for each block: a run is always thinner than the splash above and dries first, from the end up. A run that outlived
# the splash was a red bar that hung before the city, and the user took the bar for a banner that nothing holds (2026-12-29).

const HIGH := 288 # lines of that picture
const DRY := 1.0 / 32 # seconds from one drawing of the picture to the next
const MOST := 70 # drops running at once
const BLOCKS := 100.0 # of blood from the top of the view to the bottom
const SEEN := 0.2 # thinner blood than that nobody sees
const LOOK := """
shader_type canvas_item;
uniform sampler2D wet : filter_linear;
uniform sampler2D runs : filter_nearest; // for each block, how much has to dry before the run there is gone
uniform float dried; // how much has dried so far
uniform sampler2D veins : filter_linear;
uniform float hurt; // 0-1
uniform float dread; // how far the veins come in, 0-1
uniform float beat; // 1 at every heartbeat, falling
uniform float wave; // how far that has run along the veins
uniform float hit; // fades after each hit
uniform float fog; // your breath, 0-1
uniform float puffed; // how far the breath has spread
uniform vec2 side; // where the last hit came from
uniform float aspect = 1.8;
uniform float bloody; // whether there's any
uniform float blocks; // from top to bottom
#include "res://game/dice.gdshaderinc"
float thick_at(vec2 at) { return max(texture(wet, at).r, texelFetch(runs, clamp(ivec2(at * vec2(aspect, 1.0) * blocks), ivec2(0), textureSize(runs, 0) - 1), 0).r - dried); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec4 color = vec4(0.42, 0.0, 0.0, 0.0);
	if (hurt + hit > 0.0) { // the dark, which closes in with every beat
		float edge = pow(pow(abs(p.x), 3.0) + pow(abs(p.y), 3.0), 1.0 / 3.0); // 0 in the middle, 1 at the sides
		float reach = hurt * (0.62 + beat * 0.12);
		float ragged = hurt + hit > 0.01 ? noise(vec2(UV.x * aspect, UV.y) * 7.0) - 0.5 : 0.0;
		float dark = smoothstep(1.22 - reach, 1.55 - reach * 0.75, edge + ragged * 0.22) * min(hurt * 2.5, 1.0);
		float red = smoothstep(1.02 - reach * 1.1, 1.5, edge) * min(hurt * 1.6, 0.75) + smoothstep(0.35, 1.3, dot(p, side) + ragged * 0.3) * hit * 0.55;
		color = vec4(mix(vec3(0.42, 0.0, 0.0), vec3(0.035, 0.0, 0.004), dark), max(dark * 0.94, red));
	}
	if (dread >= 0.01) { // veins
		vec4 vein = texture(veins, UV);
		float there = vein.r * smoothstep(dread + 0.02, dread - 0.12, vein.g);
		if (there > 0.0) {
			float swell = exp(-pow((vein.g - wave) * 7.0, 2.0)) * (0.5 + 0.5 * dread);
			float thick = smoothstep(0.62 - swell * 0.4, 0.9 - swell * 0.4, vein.r) * step(0.01, there);
			float seen = clamp(there * (0.55 + dread * 0.5 + swell), 0.0, 1.0);
			color = mix(color, vec4(mix(vec3(0.34, 0.0, 0.015), vec3(0.95, 0.07, 0.04), clamp(thick * 0.45 + swell * 0.9, 0.0, 1.0)), 1.0), seen * 0.9);
			color.a = max(color.a, seen * 0.9);
		}
	}
	if (bloody > 0.0) { // blood, wet and heavy
		vec2 q = UV * vec2(aspect, 1.0) * blocks, back = 1.0 / (blocks * vec2(aspect, 1.0));
		vec2 at = (floor(q) + 0.5) * back; // in blocks, like everything here
		float deep = thick_at(at);
		if (deep >= 0.2) { // most of the view has none
			float up = thick_at(at - vec2(0.0, back.y)), left = thick_at(at - vec2(back.x, 0.0));
			float down = thick_at(at + vec2(0.0, back.y)), right = thick_at(at + vec2(back.x, 0.0));
			float grain = hash(floor(q));
			float full = clamp((deep - 0.2) / 0.7, 0.0, 1.0);
			vec3 blood = mix(vec3(0.62, 0.018, 0.012), vec3(0.17, 0.0, 0.002), sqrt(full)) * (0.82 + 0.3 * grain);
			vec2 in_cell = fract(q);
			float lip = max(step(up, 0.2) * step(in_cell.y, 0.38), step(left, 0.2) * step(in_cell.x, 0.3)); // light on the edges towards the moon
			float under = max(step(down, 0.2) * step(0.6, in_cell.y), step(right, 0.2) * step(0.66, in_cell.x));
			blood = mix(blood, vec3(0.88, 0.1, 0.06), lip * 0.75);
			blood *= 1.0 - under * 0.6;
			float slope = (down - up) + (right - left) * 0.5;
			blood += vec3(1.0, 0.55, 0.45) * step(0.1, slope) * step(0.9, grain) * step(0.45, deep) * 0.55; // the blood shines
			vec2 what = texture(wet, at).rg;
			blood = mix(blood, vec3(dot(blood, vec3(0.1))) * vec3(0.9, 0.68, 0.45), step(what.g, what.r * 0.5) * step(0.2, what.r)); // oil
			color = mix(color, vec4(blood, 1.0), 0.86 + 0.14 * full);
			color.a = max(color.a, 0.86 + 0.14 * full);
		}
	}
	if (fog > 0.004) { // hangs before your mouth
		vec2 q = vec2((UV.x - 0.5) * aspect, UV.y - 1.05);
		float cloud = noise(q * 5.0 + vec2(0.0, puffed * 1.5)) * 0.6 + noise(q * 13.0 - vec2(puffed, 0.0)) * 0.4;
		float far = length(q * vec2(0.6, 1.0)) + cloud * 0.18, wide = 0.42 + puffed * 0.22;
		float puff = (1.0 - smoothstep(0.05, wide, far)) * fog * (0.45 + cloud * 0.9) * 0.85;
		color.rgb = mix(color.rgb, vec3(0.8, 0.87, 0.9), clamp(puff / max(puff + color.a, 0.001), 0.0, 1.0));
		color.a = max(color.a, puff);
	}
	COLOR = color;
}
"""

static var blob: Texture2D # soft and round

var look := ShaderMaterial.new()
var wet := SubViewport.new()
var pen := Control.new()
var tree := SubViewport.new() # the veins, drawn once
var drops: Array[Dictionary] = []
var fresh: Array[Array] = [] # what lands next time: [where, how big, how thick, stretched towards, whether oil and not blood]
var runs := Image.create_empty(1, 1, false, Image.FORMAT_RF)
var runs_seen := ImageTexture.new()
var dried := 1.0 # how much has dried so far, all in all. More than nothing, or empty blocks would count as wet
var soaked := 0.0 # seconds until all of the blood is dry
var due := 0.0
var wiped := false # what was there goes all at once
var wash := 0.0 # rain, 0-1
var rinse := false # the player is dead, and all the blood goes within a second or two
var bleeds := 0.0 # how badly you're hurt, so more comes down the sides
var wide := 1.8 # as wide as this many times the view's height
var hit := 0.0
var beat := 0.0
var wave := 9.0
var fog := 0.0
var puffed := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not blob:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0, 0.55, 1])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1, 0.5)
		blob = t
	look.shader = Shader.new()
	look.shader.code = LOOK
	look.set_shader_parameter("blocks", BLOCKS)
	runs_seen.set_image(runs)
	look.set_shader_parameter("runs", runs_seen)
	material = look
	for v: SubViewport in [wet, tree]:
		v.disable_3d = true
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(v)
	wet.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	wet.add_child(pen)
	pen.material = CanvasItemMaterial.new()
	pen.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	pen.draw.connect(paint)
	var dryer := Control.new() # takes a little of everything away
	dryer.material = CanvasItemMaterial.new()
	dryer.material.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
	dryer.show_behind_parent = true
	dryer.draw.connect(func() -> void:
		var much := dries() if not wiped else 1.0
		wiped = false
		dryer.draw_rect(Rect2(Vector2.ZERO, wet.size), Color(much, much, much)))
	pen.add_child(dryer)
	pen.draw.connect(dryer.queue_redraw)
	var twigs := Control.new()
	twigs.draw.connect(grow.bind(twigs))
	tree.add_child(twigs)
	look.set_shader_parameter("wet", wet.get_texture())
	look.set_shader_parameter("veins", tree.get_texture())
	resized.connect(fit)
	fit()

# How much of the blood dries from one drawing to the next.
func dries() -> float:
	return (10.0 if rinse else 1.0 if wash < 0.3 else 2.0) / 255

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

func fit() -> void:
	if size.y < 2:
		return
	wide = size.x / size.y
	var to := Vector2i(roundi(HIGH * wide), HIGH)
	if to == wet.size:
		return
	wet.size = to
	runs = Image.create_empty(ceili(wide * BLOCKS), int(BLOCKS), false, Image.FORMAT_RF)
	wipe()
	tree.size = to * 2
	tree.render_target_update_mode = SubViewport.UPDATE_ONCE
	for c in tree.get_children():
		c.queue_redraw()
	look.set_shader_parameter("aspect", wide)

# hurt and dread: 0-1. More of both, less of what you see.
func show_state(hurt: float, dread: float) -> void:
	bleeds = hurt
	visible = hurt > 0 or dread > 0.01 or hit > 0 or soaked > 0 or fog > 0.004
	if not visible:
		return
	for of: Array in [["hurt", hurt], ["dread", dread], ["hit", hit], ["beat", beat], ["wave", wave], ["fog", fog], ["puffed", puffed], ["bloody", float(soaked > 0)], ["dried", dried]]:
		look.set_shader_parameter(of[0], of[1])

func wipe() -> void:
	drops.clear()
	runs.fill(Color.BLACK)
	runs_seen.set_image(runs)
	fresh.assign([[Vector2(-3, -3), 0.01, 0.5, Vector2.ZERO, false]]) # beside the picture, or the first blood on the player's eyes waits for the shader
	soaked = 0
	hit = 0
	wiped = true
	pen.queue_redraw()
	wet.render_target_update_mode = SubViewport.UPDATE_ONCE

func thump() -> void:
	beat = 1.0
	wave = -0.1

func breathe_out(how_cold: float) -> void:
	fog = how_cold
	puffed = 0.0

# You were hit. way: where from, as on the screen. much: 0-1.
func splash(way: Vector2, much: float) -> void:
	hit = 1.0
	look.set_shader_parameter("side", way)
	var at := way * Vector2(wide / 2, 0.5) / maxf(absf(way.x), absf(way.y)) # where that leaves the picture
	for i in int(lerpf(5, 14, much)):
		var off := way.rotated(PI / 2) * randfn(0, 0.2) - way * absf(randfn(0, 0.13))
		var there := Vector2(wide / 2, 0.5) + at + off
		var big := randf_range(0.012, 0.045) * (0.7 + much * 0.6)
		var flies := -way.rotated(randfn(0, 0.35))
		land(there, big, randf_range(0.5, 1.0), flies * randf_range(0.0, 0.16))
		for k in 4: # and what flies on
			land(there + flies.rotated(randfn(0, 0.3)) * randf_range(0.1, 0.34), big * randf_range(0.12, 0.3), 0.6, flies * randf_range(0.0, 0.03))

# Something bled right in front of you.
func spatter(at: Vector2, power: float, oil := false) -> void:
	for i in int(clampf(power * 3, 1, 7)):
		var way := Vector2.from_angle(randf() * TAU)
		land(at * Vector2(wide, 1) + way * randf_range(0.03, 0.3), randf_range(0.006, 0.022) * minf(0.7 + power * 0.3, 1.4), randf_range(0.4, 0.9), way * randf_range(0, 0.05), oil)

# at: 0 to `wide` across and 0 to 1 down. Never in the middle, or you couldn't see what's coming.
func land(at: Vector2, big: float, thick: float, streak := Vector2.ZERO, oil := false) -> void:
	var middle := Vector2(wide / 2, 0.47)
	var out := (at - middle) / Vector2(1.25, 1)
	if out.length() < 0.27:
		at = middle + out.normalized() * randf_range(0.27, 0.36) * Vector2(1.25, 1)
		big *= 0.6
	var drips := big > 0.016 and not oil and drops.size() < MOST and at.x > 0.03 and at.x < wide - 0.03 # the player has to see where a run comes from
	if drips:
		thick = maxf(thick, 0.9)
	fresh.append([at, big, thick, streak.limit_length(big * 3), oil]) # a longer streak of a small drop is a bar
	soaked = 9.0
	if drips:
		var far := big * randf_range(6, 16)
		drops.append({at = at, big = big * randf_range(0.35, 0.6), speed = 0.0, wait = randf_range(0.05, 0.5), left = far, far = far, sways = randf() * TAU, thick = thick, gone = dried + thick})

func _process(delta: float) -> void:
	hit = move_toward(hit, 0, delta * 1.6)
	beat = move_toward(beat, 0, delta * 2.8)
	wave += delta * 2.4
	fog = move_toward(fog, 0, delta * (0.5 if puffed > 0.4 else 0.0))
	puffed += delta * (1.4 - puffed * 0.5)
	due -= delta
	if get_tree().paused or due > 0:
		return
	due = DRY
	if bleeds > 0.12 and randf() < bleeds * 0.32: # from the cut over your brow, down the sides
		var out := randf_range(0.3, 0.5) * (-1.0 if randf() < 0.5 else 1.0)
		land(Vector2(wide * (0.5 + out), randf_range(-0.02, 0.05 + 0.25 * maxf(absf(out) - 0.4, 0) * 10)), randf_range(0.012, 0.03), 0.7)
	if soaked <= 0:
		return
	dried += dries()
	soaked -= DRY * (10.0 if rinse else 1.0 if wash < 0.3 else 2.0)
	if rinse:
		drops.clear()
	for d in drops:
		d.wait -= DRY
		if d.wait > 0:
			continue
		if randf() < 0.035: # the drop catches on something, and lets go again
			d.wait = randf_range(0.1, 0.4)
			d.speed *= 0.3
		d.speed = minf(d.speed + (0.5 + wash) * DRY, d.big * 26)
		var by := Vector2(sin(d.at.y * 23 + d.sways) * 0.1 * d.speed, d.speed) * DRY
		run(d, Vector2i((d.at * BLOCKS).floor()), Vector2i(((d.at + by) * BLOCKS).floor()))
		d.at += by
		d.left -= by.y
		d.big = maxf(d.big - by.y * 0.012, 0.004)
	drops = drops.filter(func(d: Dictionary) -> bool: return d.left > 0 and d.at.y < 1.1 and lasts(d) - dried > SEEN)
	runs_seen.update(runs)
	dab()

# What has to dry before the run is gone where the drop is now: less than for the splash, and less the further down.
func lasts(d: Dictionary) -> float:
	return d.gone - d.thick * lerpf(0.45, 0.3, d.left / d.far)

func run(d: Dictionary, from: Vector2i, to: Vector2i) -> void:
	var each_side := int(d.big * 90)
	var all := Rect2i(Vector2i.ZERO, runs.get_size())
	for y in range(from.y, to.y + 1):
		for x in range(mini(from.x, to.x) - each_side, maxi(from.x, to.x) + each_side + 1):
			if all.has_point(Vector2i(x, y)):
				runs.set_pixel(x, y, Color(maxf(runs.get_pixel(x, y).r, lasts(d)), 0, 0))

# Paints what has landed.
func dab() -> void:
	pen.queue_redraw()
	wet.render_target_update_mode = SubViewport.UPDATE_ONCE

func paint() -> void:
	for d in dabs():
		pen.draw_texture_rect(blob, Rect2(d[0] - Vector2(d[1], d[1]), Vector2(d[1], d[1]) * 2), false, Color(d[2], 0.0 if d[3] else d[2], d[2], 1)) # green: the share that is blood
	fresh.clear()

# What has landed since, dab by dab in dots of the picture: [where, how wide to each side, how thick, whether oil].
func dabs() -> Array[Array]:
	var all: Array[Array] = []
	for f in fresh:
		var big: float = f[1] * HIGH * 1.5
		var steps := 1 + int(f[3].length() * HIGH / maxf(big * 0.45, 1))
		for k in mini(steps, 14):
			var t := float(k) / maxi(steps, 1)
			all.append([(f[0] + f[3] * t) * HIGH, big * (1 - t * 0.6), f[2] * (1.0 if steps == 1 else 0.6 if k == 0 else 0.4 - 0.2 * t), f[4]]) # together no thicker than one drop, or a thin line down the middle dries last
	return all

# The veins come in from all sides and split, and split again. Green says how far along the vein a spot is from where the vein started.
func grow(on: Control) -> void:
	on.draw_rect(Rect2(Vector2.ZERO, tree.size), Color.BLACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var room := Vector2(tree.size)
	var many := int(11 * wide)
	for i in many:
		var a := TAU * (i + rng.randf_range(-0.35, 0.35)) / many
		var way := Vector2.from_angle(a)
		var at := room / 2 + way * room / 2 / maxf(absf(way.x), absf(way.y)) * 1.02
		branch(on, rng, at, (room / 2 - at).normalized().rotated(rng.randf_range(-0.5, 0.5)), rng.randf_range(5, 9), 0.0, rng.randf_range(0.75, 1.1))

func branch(on: Control, rng: RandomNumberGenerator, at: Vector2, way: Vector2, thick: float, along: float, far: float) -> void:
	var points := PackedVector2Array([at])
	var colors := PackedColorArray([Color(1, along, 0)])
	var step := 9.0
	while along < far and thick > 0.8:
		way = way.rotated(rng.randfn(0, 0.34))
		at += way * step
		along += step / HIGH * 0.75
		thick *= 0.965
		points.append(at)
		colors.append(Color(clampf(0.45 + thick / 9, 0, 1), along, 0))
		if rng.randf() < 0.2:
			branch(on, rng, at, way.rotated(rng.randf_range(0.5, 1.1) * (-1 if rng.randf() < 0.5 else 1)), thick * rng.randf_range(0.5, 0.75), along, far * rng.randf_range(0.8, 1.05))
		if points.size() > 5: # each part a little thinner than the last
			on.draw_polyline_colors(points, colors, thick)
			points = points.slice(-1)
			colors = colors.slice(-1)
	if points.size() > 1:
		on.draw_polyline_colors(points, colors, maxf(thick, 1))
