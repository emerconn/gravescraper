extends CanvasLayer
# Everything on top of the 3D view, drawn by hand in paint(): a gravestone full of blood for health, a tower whose lit
# windows are the zombies left, cartridges for ammo, and menus. Sizes are for a screen 648 high; it stretches from there.

const Console := preload("res://game/console.gd")
const Shop := preload("res://game/shop.gd")
const Guns := preload("res://game/guns.gd")
const Floors := preload("res://game/floors.gd")
const BESIDE := 240.0 # how wide the text beside the menu may be; the tests check that everything fits
const SETTINGS := "user://settings.cfg"
const BONE := Color("e9e0c9")
const DIM_BONE := Color("9c947f")
const BLOOD := Color("b3130f")
const AMBER := Color("ffb347")
const INK := Color(0.035, 0.04, 0.04, 0.82)
const STONE := Color("4b5350")
const REPAINT := 1.0 / 32
const SIZES := [14, 17, 20, 24, 30, 38, 48, 64, 84] # text only comes in these, so warm_up can prepare them
const TITLE := "GRAVESCRAPER"
const KEYS := [["WASD", "move"], ["SHIFT", "sprint"], ["CLICK", "shoot"], ["RIGHT", "aim"], ["R", "reload"], ["SPACE", "jump"], ["C", "dodge"], ["V", "hit"], ["Q E", "lean"], ["1 2", "guns"], ["3 4", "pockets"], ["F", "buy"]]
const CRACKS := [ # on the gravestone, from -1 to 1 across and 0 to 1 down; one more for each quarter of health lost
	[[Vector2(0.9, 0.3), Vector2(0.55, 0.38), Vector2(0.62, 0.52), Vector2(0.3, 0.6)]],
	[[Vector2(-0.35, 0.02), Vector2(-0.2, 0.2), Vector2(-0.45, 0.33), Vector2(-0.25, 0.5), Vector2(-0.5, 0.68)], [Vector2(-0.45, 0.33), Vector2(-0.95, 0.42)]],
	[[Vector2(0.3, 0.6), Vector2(0.05, 0.72), Vector2(0.15, 0.98)], [Vector2(0.55, 0.38), Vector2(0.25, 0.22), Vector2(0.35, 0.0)], [Vector2(-0.5, 0.68), Vector2(-0.1, 0.8), Vector2(-0.3, 1)]],
]
const BLOOD_EDGES := """
shader_type canvas_item;
uniform float hurt; // 0-1
uniform float pulse;
uniform float hit; // fades after each hit
uniform vec2 side; // where it came from
uniform float aspect = 1.8;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.55 + noise(p * 2.1 + 7.0) * 0.28 + noise(p * 4.3 + 3.0) * 0.17; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float edge = pow(pow(abs(p.x), 3.5) + pow(abs(p.y), 3.5), 1.0 / 3.5); // 0 in the middle, 1 at the sides
	vec2 q = vec2(UV.x * aspect, UV.y);
	float big = cloud(q * 4.5), small = cloud(q * 17.0 + big * 3.0);
	float reach = hurt * (0.68 + pulse * 0.14) + hit * 0.42 * max(dot(normalize(p + 0.0001), side), 0.0) + hit * 0.06;
	float drip = pow(noise(vec2(q.x * 24.0, 1.5)), 4.0) * hurt * 0.75; // runs down from the top
	float at = edge + (big - 0.5) * 0.62 + (small - 0.5) * 0.24;
	at = max(at, 1.12 - reach + (drip - UV.y) * 3.0);
	float wet = smoothstep(1.1 - reach, 1.15 - reach, at) * step(0.004, reach);
	float deep = smoothstep(0.0, 0.5, at - 1.1 + reach);
	vec3 color = mix(vec3(0.62, 0.02, 0.015), vec3(0.13, 0.0, 0.0), deep);
	color += vec3(0.5, 0.12, 0.1) * smoothstep(0.66, 0.74, small) * (1.0 - deep) * 0.6; // it's wet
	float haze = smoothstep(1.05 - reach * 1.35, 1.5, edge) * min(reach * 1.6, 0.85);
	COLOR = vec4(mix(vec3(0.42, 0.0, 0.0), color, wet), max(wet * 0.93, haze));
}
"""

var heavy := font(1.15, 0.74)
var plain := font(0.45, 0.84)
var sheet := SubViewport.new() # most of it is painted on this, only every REPAINT seconds: painting it all every frame took a quarter of the frame
var slate := Control.new() # what lies on the sheet
var glass := Control.new() # what can't wait, straight on the screen: anything that moves with the view
var ink := slate # whichever of the two is being painted
var lettered := 0.0 # how sharp the letters were made
var painted := 0.0 # when it was last painted
var step_was := 0
var blood := ColorRect.new()
var edges := ShaderMaterial.new()
var pulse := 0.0 # 1 at every heartbeat
var hit := 0.0
var arena: Node3D
var paused := true
var time := 0.0
var drained := 1.0 # the share of health shown, which lags behind
var slosh := 0.0
var most := 1 # zombies this floor started with
var floor_shown := 0
var pops: Array[Array] = [] # money just earned: [how much, seconds ago]
var score_was := 0
var marker := 0.0
var tired := 0.0 # how much of the bone shows
var marker_head := false
var banner := ""
var banner_time := 9.0
var fps := Label.new()
var slowest := 0.0 # longest frame since the counter last changed
var fps_time := 0.0
var fps_frames := 0
var show_fps := Button.new()
var invite := Button.new() # brings a friend into your tower
var invited := 0.0 # seconds since you copied the link
var console := Console.new()
var options := VBoxContainer.new()
var sensitivity := HSlider.new() # multiplies the player's base sensitivity
var movement := HSlider.new() # how much of your body's movement the view follows, 0-1
var volume := HSlider.new() # of everything, 0-1
var arrow := Polygon2D.new() # points at whatever just hit you

# The built-in font, fattened and squeezed until it looks like something.
static func font(weight: float, width: float) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	var tags := TextServerManager.get_primary_interface()
	var apart := {} # "ffi" as one letter leaves a hole after it, because the letters are spaced out
	for joined: String in ["liga", "clig", "dlig", "calt"]:
		apart[tags.name_to_tag(joined)] = 0
	f.opentype_features = apart
	f.variation_embolden = weight
	f.variation_transform = Transform2D(Vector2(width, 0), Vector2(0, 1), Vector2.ZERO)
	return f

func _ready() -> void:
	edges.shader = Shader.new()
	edges.shader.code = BLOOD_EDGES
	blood.material = edges
	var shown := TextureRect.new()
	for c: Control in [blood, shown, glass, fps, slate]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(sheet if c == slate else self).add_child(c)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.transparent_bg = true
	sheet.disable_3d = true
	sheet.size_2d_override_stretch = true
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sheet)
	shown.texture = sheet.get_texture()
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.material = CanvasItemMaterial.new()
	shown.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA # what's half see-through has been darkened once already
	slate.draw.connect(paint)
	glass.draw.connect(paint_glass)
	get_viewport().size_changed.connect(fit_sheet)
	fit_sheet()
	for k in 9: # a claw mark, thick in the middle
		arrow.polygon += PackedVector2Array([Vector2.from_angle(lerpf(-0.42, 0.42, k / 8.0) - PI / 2) * (150 + sin(k / 8.0 * PI) * 22)])
	for k in 9:
		arrow.polygon += PackedVector2Array([Vector2.from_angle(lerpf(0.42, -0.42, k / 8.0) - PI / 2) * 148])
	arrow.color = Color("e01a14")
	arrow.modulate.a = 0
	add_child(arrow)
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fps.add_theme_font_override("font", plain)
	fps.add_theme_font_size_override("font_size", 17)
	fps.add_theme_constant_override("outline_size", 5)
	fps.add_theme_color_override("font_outline_color", INK)
	fps.modulate = DIM_BONE
	fps.offset_top = 3
	build_options()
	add_child(console)
	console.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 24)

func fit_sheet() -> void:
	sheet.size = get_window().size.max(Vector2i.ONE * 2) # as sharp as the screen
	sheet.size_2d_override = Vector2i(get_viewport().get_visible_rect().size.max(Vector2.ONE * 2))
	painted = -9.0
	make_letters()

func build_options() -> void:
	var titles: Array[Label] = [Label.new(), Label.new(), Label.new()]
	for c: Control in titles + [show_fps, invite]:
		c.add_theme_font_override("font", plain)
		c.add_theme_font_size_override("font_size", 17)
		c.add_theme_color_override("font_color", BONE)
	for look: Array in [["slider", Color("2b2f2d")], ["grabber_area", BLOOD], ["grabber_area_highlight", Color("d8241c")]]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = look[1]
		bar.content_margin_top = 5
		bar.content_margin_bottom = 5
		for slider: HSlider in [sensitivity, movement, volume]:
			slider.add_theme_stylebox_override(look[0], bar)
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("2b2f2d") if state == "normal" else Color("3c423f")
		box.border_color = BLOOD
		box.border_width_bottom = 2
		box.set_content_margin_all(4)
		box.content_margin_left = 14
		box.content_margin_right = 14
		for b: Button in [show_fps, invite]:
			b.add_theme_stylebox_override(state, box)
			b.add_theme_color_override("font_%s_color" % state, BONE)
	var config := ConfigFile.new()
	config.load(SETTINGS) # missing on the first run, which leaves the default
	var sliders := HBoxContainer.new()
	sliders.add_theme_constant_override("separation", 36)
	for of: Array in [[sensitivity, "mouse", "sensitivity", 0.1, 3.0, func(v: float) -> String: return "MOUSE SENSITIVITY  %.1f" % v],
		[movement, "view", "movement", 0.0, 1.0, func(v: float) -> String: return "VIEW MOVEMENT  %d%%" % roundi(v * 100)],
		[volume, "sound", "volume", 0.0, 1.0, func(v: float) -> String: return "VOLUME  %d%%" % roundi(v * 100)]]:
		var slider: HSlider = of[0]
		var title: Label = titles.pop_front()
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slider.min_value = of[3]
		slider.max_value = of[4]
		slider.step = 0.1 if slider != volume else 0.05
		slider.custom_minimum_size = Vector2(236, 32)
		slider.value = config.get_value(of[1], of[2], 1.0)
		title.text = of[5].call(slider.value)
		slider.value_changed.connect(func(v: float) -> void:
			title.text = of[5].call(v)
			config.set_value(of[1], of[2], v)
			config.save(SETTINGS))
		var column := VBoxContainer.new()
		column.add_child(title)
		column.add_child(slider)
		sliders.add_child(column)
	var loud := func(v: float) -> void: AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v * v, 0.00001))) # squared, because that's how ears work
	loud.call(volume.value)
	volume.value_changed.connect(loud)
	options.mouse_filter = Control.MOUSE_FILTER_STOP # a near miss shouldn't start the game
	show_fps.toggle_mode = true
	show_fps.focus_mode = Control.FOCUS_NONE # or Space would flip it while playing
	fps.visible = config.get_value("video", "fps", false)
	show_fps.button_pressed = fps.visible
	show_fps.text = "FPS COUNTER: " + ("ON" if fps.visible else "OFF")
	show_fps.toggled.connect(func(on: bool) -> void:
		fps.visible = on
		show_fps.text = "FPS COUNTER: " + ("ON" if on else "OFF")
		config.set_value("video", "fps", on)
		config.save(SETTINGS))
	invite.focus_mode = Control.FOCUS_NONE
	invite.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS # browsers only let you copy something in the middle of a click
	invite.pressed.connect(func() -> void:
		arena.invite()
		invited = 6.0)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 20)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_child(invite)
	buttons.add_child(show_fps)
	options.add_child(buttons)
	options.add_child(sliders)
	add_child(options)
	options.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 24)

# The FPS counter changes twice a second. The slowest frame shows hitches that the average hides.
func _process(delta: float) -> void:
	invited -= delta
	fps_frames += 1
	fps_time += delta
	slowest = maxf(slowest, delta)
	if fps_time >= 0.5:
		fps.text = "%d FPS   slowest frame %d ms" % [roundi(fps_frames / fps_time), roundi(slowest * 1000)]
		fps_frames = 0
		fps_time = 0.0
		slowest = 0.0
	time += delta
	banner_time += delta
	pulse = move_toward(pulse, 0, delta * 2.6)
	hit = move_toward(hit, 0, delta * 1.5)
	marker = move_toward(marker, 0, delta * 6)
	slosh = move_toward(slosh, 0, delta * 0.7)
	for pop in pops:
		pop[1] += delta
	pops = pops.filter(func(pop: Array) -> bool: return pop[1] < 1.1)

# Makes every letter in every size it's used in. Drawing them without this sends the whole sheet of letters to the graphics
# chip again for each new one, which took four seconds of loading.
func make_letters() -> void:
	var writer := TextServerManager.get_primary_interface()
	var over := get_viewport().get_oversampling()
	if is_equal_approx(over, lettered):
		return
	if lettered == 0: # the signs in the world: the same sizes on any screen
		for size: int in [32, 40, 48]:
			for outline: int in [0, 10, 12]:
				writer.font_render_range(ThemeDB.fallback_font.get_rids()[0], Vector2i(size, outline), 32, 126)
	lettered = over
	for f: Font in [heavy, plain]:
		var rid: RID = f.get_rids()[0]
		writer.font_set_oversampling(rid, over)
		for size: int in SIZES:
			for outline: int in ([0, 6] if f == heavy else [0, 4, 5] if size < 30 else []) + ([8, 18] if f == heavy and size == 84 else []):
				writer.font_render_range(rid, Vector2i(roundi(size * over), roundi(outline * over)), 33, 126)

# All of those, for the arena's warm_up.
func letters() -> Control:
	var all := Control.new()
	var text := ""
	for i in range(33, 127):
		text += char(i)
	all.draw.connect(func() -> void:
		for f: Font in [heavy, plain]:
			for size: int in SIZES if f == heavy else SIZES.filter(func(size: int) -> bool: return size < 30):
				for outline: int in [6] if f == heavy else [4, 5]:
					all.draw_string_outline(f, Vector2(0, 90), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0, 0, 0, 0.01))
				all.draw_string(f, Vector2(0, 90), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, 0.01)))
	blood.visible = true
	return all

# How badly hurt you look, 0-1. Nothing until a quarter is gone, then faster and faster.
func damage() -> float:
	return pow(clampf((0.8 - float(arena.player.health) / arena.player.max_health) / 0.8, 0, 1), 1.8)

func refresh(from: Node3D, is_paused: bool) -> void:
	arena = from
	paused = is_paused
	var p = arena.player
	var left: int = arena.alive + arena.to_spawn
	if floor_shown != arena.wave:
		floor_shown = arena.wave
		most = 1
	most = maxi(most, left)
	if arena.score > score_was:
		if pops and pops[-1][1] < 0.12:
			pops[-1][0] += arena.score - score_was
		else:
			pops.append([arena.score - score_was, 0.0])
	score_was = arena.score
	drained = lerpf(drained, float(p.health) / p.max_health, 0.15)
	var bad := 1.0 if arena.over else 0.42 if p.down else damage() # down, you still want to see what you shoot at
	blood.visible = bad > 0 or hit > 0
	if blood.visible:
		edges.set_shader_parameter("hurt", bad)
		edges.set_shader_parameter("pulse", pulse)
		edges.set_shader_parameter("hit", hit)
		edges.set_shader_parameter("aspect", ink.size.x / ink.size.y)
	options.visible = paused and not arena.over # needs a free cursor
	if options.visible:
		invite.text = friends()
	if not visible:
		return
	glass.queue_redraw()
	# At 120 frames a second every other one also has a physics step. The sheet goes with the ones that don't.
	var stepped := step_was != Engine.get_physics_frames()
	step_was = Engine.get_physics_frames()
	var ago := time - painted
	if paused or arena.over or ago > REPAINT * 1.6 or ago > REPAINT and not stepped or ago < 0:
		painted = time
		slate.queue_redraw()
		sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

# Who's in the room with you, on the button that brings in more.
func friends() -> String:
	if not arena.coop:
		return "PLAY WITH FRIENDS"
	if invited > 0:
		return "LINK COPIED. SEND IT TO A FRIEND"
	var c = arena.coop
	if not c.net.is_in():
		return "CONNECTING"
	if not c.net.others():
		return "NOBODY HERE YET. COPY THE LINK AGAIN"
	return "%s (YOU), %s" % [c.name_of(c.net.me), ", ".join(c.net.others().map(c.name_of))]

func hit_marker(head: bool) -> void:
	marker = 1
	marker_head = head

func hurt_flash(angle: float) -> void:
	arrow.position = ink.size / 2
	arrow.rotation = angle
	arrow.modulate.a = 1
	create_tween().tween_property(arrow, "modulate:a", 0.0, 0.5).set_delay(0.3)
	hit = 1
	slosh = 1
	edges.set_shader_parameter("side", Vector2.UP.rotated(angle))

func announce(text: String) -> void:
	banner = text
	banner_time = 0

# --- Drawing ---

# x is the left end, the middle or the right end, for -1, 0 and 1. y is the bottom of the letters. Returns the width.
func text(at: Vector2, what: String, size: int, color := BONE, align := -1, f: Font = heavy, outline := 6) -> float:
	var width := f.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	at.x -= width * (align + 1) / 2
	if outline:
		ink.draw_string_outline(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(0.02, 0.02, 0.02, 0.85 * color.a))
	ink.draw_string(f, at, what, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return width

# Letters cut into stone: a light edge below, dark inside.
func carved(at: Vector2, what: String, size: int, align := 0, color := Color("161a18")) -> void:
	text(at + Vector2(1.5, 2), what, size, Color(1, 1, 1, 0.22), align, heavy, 0)
	text(at, what, size, color, align, heavy, 0)

# A torn strip.
func strip(area: Rect2, color := INK, torn := 7.0) -> void:
	var points := PackedVector2Array()
	var steps := maxi(int(area.size.x / 22), 3)
	for k in steps + 1:
		points.append(area.position + Vector2(area.size.x * k / steps, (hash(k * 7 + int(area.size.x)) % 100) / 100.0 * torn - torn / 2))
	points.append(area.position + Vector2(area.size.x + torn, area.size.y * 0.4))
	for k in range(steps, -1, -1):
		points.append(area.position + Vector2(area.size.x * k / steps, area.size.y + (hash(k * 13 + int(area.size.x)) % 100) / 100.0 * torn - torn / 2))
	points.append(area.position + Vector2(-torn, area.size.y * 0.6))
	ink.draw_colored_polygon(points, color)

func key_width(what: String, size: int) -> float:
	return maxf(plain.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 14, size + 10)

# A keyboard key. Returns its width.
func key(at: Vector2, what: String, size := 17) -> float:
	var width := key_width(what, size)
	var high := size + 9.0
	ink.draw_rect(Rect2(at + Vector2(0, 3), Vector2(width, high)), Color("6b1512"))
	ink.draw_rect(Rect2(at, Vector2(width, high)), BONE)
	ink.draw_rect(Rect2(at + Vector2(2, 2), Vector2(width - 4, high - 5)), Color("d2c8ae"))
	text(at + Vector2(width / 2, high - 7), what, size, Color("1b1d1c"), 0, plain, 0)
	return width

# How far down the top of a rounded gravestone is, x from -1 to 1. It's as wide as it needs to be.
static func brow(x: float, wide: float) -> float:
	return (1 - sqrt(maxf(1 - x * x, 0))) * wide * 0.8

func gravestone(foot: Vector2, wide: float, tall: float, color: Color) -> void:
	var points := PackedVector2Array()
	for k in 25:
		var x := k / 12.0 - 1
		points.append(foot + Vector2(x * wide, -tall + brow(x, wide)))
	points.append(foot + Vector2(wide, 0))
	points.append(foot + Vector2(-wide, 0))
	ink.draw_colored_polygon(points, color)

func paint_glass() -> void:
	if not arena or arena.over or paused:
		return
	ink = glass
	paint_way()
	if arena.coop:
		for id: int in arena.coop.mates:
			var m: Node3D = arena.coop.mates[id]
			if m.down:
				point_at(m.global_position + Vector3.UP, 2.5, "%s IS DOWN" % m.look().name, Color("ff5a3a"))
	if arena.player.fall.armed():
		paint_cross()

func paint() -> void:
	if not arena:
		return
	ink = slate
	if arena.over:
		paint_death()
	elif paused:
		paint_menu()
	else:
		paint_health()
		paint_tower()
		paint_money()
		paint_ammo()
		paint_boss()
		paint_powers()
		if arena.coop and arena.coop.words():
			paint_friends()
		else:
			paint_prompt()
		paint_banner()

func paint_health() -> void:
	var p = arena.player
	var bad := damage()
	var foot := Vector2(84, ink.size.y - 26)
	if bad > 0.4: # it trembles
		foot += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (bad * 1.6 + pulse * 3)
	var tall := 118.0 * (1.2 if p.max_health > 100 else 1.0)
	gravestone(foot + Vector2(3, 3), 57, tall + 5, Color(0, 0, 0, 0.5))
	gravestone(foot, 56, tall + 5, STONE.lerp(Color("5a2622"), bad))
	gravestone(foot + Vector2(0, -3), 48, tall - 6, Color("141817"))
	# The blood in it, with waves on top.
	var level := foot.y - 3 - (tall - 6) * drained
	var points := PackedVector2Array()
	for k in 25:
		var x := k / 12.0 - 1
		var wave := sin(time * 3 + x * 4) * (1.5 + slosh * 6) + sin(time * 5.3 - x * 7) * (0.8 + slosh * 3)
		points.append(Vector2(foot.x + x * 48, minf(maxf(level + wave, foot.y - 3 - (tall - 6) + brow(x, 48)), foot.y - 4)))
	ink.draw_polyline(points, Color("ff5a4a"), 2)
	points.append(foot + Vector2(48, -3))
	points.append(foot + Vector2(-48, -3))
	if drained > 0.02:
		ink.draw_colored_polygon(points, BLOOD.lerp(Color("ff2a1c"), pulse * 0.6))
	for k in CRACKS.size():
		if drained < 0.76 - k * 0.25:
			for line: Array in CRACKS[k]:
				var crack := PackedVector2Array()
				for c: Vector2 in line:
					crack.append(foot + Vector2(c.x * 54, -tall * (1 - c.y) + (brow(c.x, 54) if c.y < 0.3 else 0.0)))
				ink.draw_polyline(crack, Color("060807"), 3.5)
				ink.draw_polyline(crack, Color(1, 1, 1, 0.12), 1)
	text(foot + Vector2(0, -tall * 0.34), str(p.health), 48, BONE if bad < 0.5 else Color("ffd0c8"), 0)
	var dirt := PackedVector2Array([foot + Vector2(-78, 14)]) # its mound of earth
	for k in 13:
		dirt.append(foot + Vector2(-72 + k * 12, -6 - sin(k / 12.0 * PI) * 7 + hash(k) % 5))
	dirt.append(foot + Vector2(78, 14))
	ink.draw_colored_polygon(dirt, Color("241a12"))
	paint_breath(foot + Vector2(74, -12), tall * 0.8)
	# A candle for each perk.
	for k in p.perks.size():
		var at := foot + Vector2(92 + k * minf(27, 380.0 / p.perks.size()), 6)
		var color := Color(Shop.PERKS[p.perks[k]].color)
		var high := 26.0 + hash(k * 3) % 12
		ink.draw_rect(Rect2(at + Vector2(-6, -high), Vector2(13, high)), Color("cfc4a6").lerp(color, 0.35))
		ink.draw_rect(Rect2(at + Vector2(3, -high), Vector2(4, high)), Color(0, 0, 0, 0.25))
		var lean := sin(time * 7 + k * 2.1) * 2.2
		var flame := at + Vector2(0.5, -high - 2)
		ink.draw_circle(flame + Vector2(0, -8), 15 + sin(time * 11 + k) * 1.5, Color(color, 0.16))
		ink.draw_colored_polygon([flame + Vector2(-5, -5), flame + Vector2(lean, -20 - sin(time * 9 + k) * 3), flame + Vector2(5, -5), flame + Vector2(0, 1)], color)
		ink.draw_colored_polygon([flame + Vector2(-2, -4), flame + Vector2(lean / 2, -11), flame + Vector2(2, -4), flame], Color("fff6dc"))
		if p.perks[k] == "trophies" and p.trophies:
			text(flame + Vector2(0, -26), str(p.trophies), 17, color, 0)

# What you have left to run with: a bone, white from the bottom up. It isn't there until you need it.
func paint_breath(foot: Vector2, tall: float) -> void:
	var p = arena.player
	tired = move_toward(tired, float(p.stamina < 0.999), get_process_delta_time() * 3)
	if tired <= 0:
		return
	if p.winded:
		foot.x += sin(time * 38) * 1.2
	var bone := func(grow: float, share: float, color: Color) -> void:
		var top := foot.y - tall * share
		ink.draw_rect(Rect2(foot.x - 3.5 - grow, top, 7 + grow * 2, foot.y - top), color)
		for side: int in [-1, 1]:
			ink.draw_circle(foot + Vector2(side * 4.5, 0), 5.5 + grow, color)
			if share > 0.97:
				ink.draw_circle(foot + Vector2(side * 4.5, -tall), 5.5 + grow, color)
	bone.call(3.0, 1.0, Color(0, 0, 0, 0.55 * tired))
	bone.call(0.0, 1.0, Color(Color("4a4640"), tired))
	var color := Color("e0342a").lerp(Color("ff8a70"), 0.5 + 0.5 * sin(time * 12)) if p.winded else BONE.lerp(AMBER, clampf(1.4 - p.stamina * 3, 0, 1))
	bone.call(0.0, maxf(p.stamina, 0.02), Color(color, tired))

# The floor you're on: a tower with a light on for every zombie left.
func paint_tower() -> void:
	var left: int = arena.alive + arena.to_spawn
	var across := maxi(6, ceili(most / 11.0))
	var rows := ceili(float(most) / across)
	var wide := across * 15.0 + 12
	var roof := Vector2(ink.size.x - 26 - wide, 78)
	var high := maxf(rows * 13.0 + 14, 72 if arena.next else 0) # room for three arrows
	ink.draw_rect(Rect2(roof + Vector2(3, 3), Vector2(wide, high)), Color(0, 0, 0, 0.5))
	ink.draw_rect(Rect2(roof, Vector2(wide, high)), Color("1a201e"))
	ink.draw_rect(Rect2(roof + Vector2(-5, -5), Vector2(wide + 10, 7)), STONE)
	var number := str(maxi(arena.wave, 1))
	var size := text(roof + Vector2(wide, -9), number, 64, BONE, 1)
	text(roof + Vector2(wide - size - 7, -12), "FLOOR", 20, DIM_BONE, 1)
	if arena.next: # everyone's dead: this way up
		var way := high - 18 # how far they travel
		for k in 3:
			var up := fposmod(time * 0.55 + k / 3.0, 1)
			var at := roof + Vector2(wide / 2, high - 11 - up * way)
			ink.draw_polyline([at + Vector2(-13, 5), at + Vector2(0, -4), at + Vector2(13, 5)], Color(AMBER, minf(1, sin(up * PI) * 2.2)), 4)
		text(roof + Vector2(wide, high + 27), "CLIMB", 24, AMBER, 1)
		return
	for k in most:
		var at := roof + Vector2(8 + k % across * 15, 8 + k / across * 13)
		var on := hash(k * 31 + arena.wave)
		var lit: bool = (k * 7919 + arena.wave * 13) % most < left # a prime, so they go out in a jumble but never two at once
		var glow := AMBER.darkened((on % 5) * 0.07 + 0.1 * float(sin(time * (2 + on % 3) + on) > 0.93))
		ink.draw_rect(Rect2(at, Vector2(10, 8)), glow if lit else Color("0c0f0e"))
	if left <= 3 and left > 0:
		text(roof + Vector2(wide, high + 25), "%d LEFT" % left, 20, BONE, 1)

# Where the stairs are, however far away: over them if they're in view, at the edge of the screen if not.
func paint_way() -> void:
	var machine = arena.press_stand()
	if machine and (machine.press.at >= 0 and machine.press.whose < 0 or machine.press.at < 0 and arena.cash >= machine.price() and not machine.blocked()): # when it's any use to you
		point_at(machine.global_position + Vector3.UP * 2.6, 7.0, "YOUR GUN" if machine.press.at >= 0 else "PACK-A-PUNCH", Color(machine.COLORS.pap).lerp(Color.WHITE, 0.25))
	if arena.next:
		point_at(arena.stairs_foot(), 16.0 if arena.coffins else 4.0, "STAIRS", AMBER) # closer than that it would cover their signs

# Which way something is, and how far.
func point_at(goal: Vector3, near: float, what: String, color: Color) -> void:
	var camera: Camera3D = arena.player.camera
	var middle := ink.size / 2
	var seen := camera.to_local(goal)
	var at := middle + Vector2(seen.x, -seen.y) / maxf(-seen.z, 0.01) * middle.y / tan(deg_to_rad(camera.fov / 2))
	var room := Rect2(Vector2(150, 150), ink.size - Vector2(300, 330))
	if seen.z > -0.5 or not room.has_point(at): # slide along to the edge
		var way := Vector2(seen.x, -seen.y if seen.z < 0 else absf(seen.z)).normalized()
		var reach := (room.size / 2 / way.abs().max(Vector2.ONE * 0.001))
		at = room.get_center() + way * minf(reach.x, reach.y)
	var far := goal.distance_to(arena.player.position)
	if far < near:
		return
	var bounce := sin(time * 5) * 4
	for k in 2:
		var tip := at + Vector2(0, bounce - k * 11)
		ink.draw_polyline([tip + Vector2(-15, -9), tip, tip + Vector2(15, -9)], Color(0, 0, 0, 0.6), 9)
		ink.draw_polyline([tip + Vector2(-15, -9), tip, tip + Vector2(15, -9)], color, 5)
	text(at + Vector2(0, 28 + bounce), "%s %d m" % [what, far], 17, color, 0)

func paint_money() -> void:
	var cash := "$" + thousands(arena.cash)
	var wide := heavy.get_string_size(cash, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	strip(Rect2(18, 20, wide + 34, 42))
	ink.draw_rect(Rect2(18, 22, 5, 38), BLOOD)
	text(Vector2(34, 55), cash, 38, AMBER, -1, heavy, 0)
	text(Vector2(34, 84), "SCORE " + thousands(arena.score), 17, DIM_BONE, -1, plain, 5)
	for k in pops.size():
		var age: float = pops[k][1]
		text(Vector2(62 + wide + age * 14, 52 - age * 26), "+%d" % pops[k][0], 24, Color(AMBER if pops[k][0] < 200 else Color("ff5a3c"), 1 - age * age * 0.8), -1)

static func thousands(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s

func paint_ammo() -> void:
	var p = arena.player
	if p.suit:
		paint_levers()
		return
	var g: Dictionary = p.weapon()
	var s: Dictionary = g.stats
	var glow := Color(s.glow).lerp(BONE, 0.35)
	var corner := ink.size - Vector2(30, 28)
	if g.has("away"):
		text(corner, "IN THE MACHINE", 24, Color("c04dff").lerp(BONE, 0.35 + 0.2 * sin(time * 5)), 1, heavy)
		return
	var title := heavy.get_string_size(s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var up := 0.0
	if s.get("mode") != "swing":
		var low: bool = g.ammo <= s.mag / 4
		var ammo: int = g.ammo
		var ready: float = 1 - clampf(p.reloading / p.reload_time, 0, 1)
		if p.reloading > 0:
			ammo = int(mini(s.mag, g.ammo + g.reserve) * ready)
		var spare := text(corner, "/ %d" % g.reserve, 24, DIM_BONE, 1) if not s.has("heat") else 0.0
		var alarm: bool = low and p.reloading <= 0 and fmod(time, 0.5) < 0.25
		var number := text(corner - Vector2(spare + 9, 0), str(ammo), 64, Color("ff4a38") if alarm or low else BONE, 1)
		# What's in the gun, one by one.
		var shown := mini(s.mag, 42)
		var fat := 13.0 if s.mag <= 10 else 8.0 if s.mag <= 24 else 6.0
		var full := roundi(float(ammo) / s.mag * shown)
		if s.has("heat"):
			var bar := Rect2(corner + Vector2(-230, -66), Vector2(230, 9))
			ink.draw_rect(bar.grow(2), INK)
			ink.draw_rect(Rect2(bar.position, Vector2(230 * p.heat, 9)), AMBER.lerp(Color("ff2a1c"), p.heat))
			text(corner + Vector2(-238, -57), "OVERHEATED" if p.reloading > 0 else "HEAT", 14, DIM_BONE, 1, plain, 4)
		else:
			var black: int = p.smith.black() if shown == s.mag else 0
			for k in shown:
				var at := corner + Vector2(-(k + 1) * (fat + 2), -60)
				var gone := k >= full
				var shell: bool = s.has("pellets") or s.has("heavy")
				var brass := Color(0, 0, 0, 0.45) if gone else Color("a3221b") if shell else Color("c99a3c")
				if k + 1 == black: # the devil's own
					var next: bool = black == g.ammo
					ink.draw_rect(Rect2(at + Vector2(-3, -25), Vector2(fat + 6, 28)), Color(Color("ff2412"), 0.35 + 0.35 * sin(time * (14 if next else 4))))
					ink.draw_rect(Rect2(at + Vector2(0, -12), Vector2(fat, 12)), Color("120c0c"))
					ink.draw_colored_polygon([at + Vector2(0, -12), at + Vector2(fat * 0.2, -17), at + Vector2(fat * 0.5, -22), at + Vector2(fat * 0.8, -17), at + Vector2(fat, -12)], Color("ff3a22"))
					continue
				ink.draw_rect(Rect2(at + Vector2(0, -12), Vector2(fat, 12)), brass)
				if shell or gone:
					ink.draw_rect(Rect2(at + Vector2(0, -4), Vector2(fat, 4)), Color("c99a3c") if not gone else brass)
				if not shell:
					var tip := Color(0, 0, 0, 0.45) if gone else Color("8d4a2a")
					ink.draw_colored_polygon([at + Vector2(0, -12), at + Vector2(fat * 0.2, -17), at + Vector2(fat * 0.5, -20), at + Vector2(fat * 0.8, -17), at + Vector2(fat, -12)], tip)
			if p.reloading > 0:
				text(corner - Vector2(spare + number + 22, 4), "RELOADING", 20, Color(AMBER, 0.6 + 0.4 * sin(time * 12)), 1)
		up = 84
	strip(Rect2(corner.x - title - 16, corner.y - up - 26, title + 26, 33))
	ink.draw_rect(Rect2(corner.x + 6, corner.y - up - 24, 5, 29), Color(s.glow))
	text(corner - Vector2(4, up), s.name, 24, glow, 1, heavy, 0)
	if g.get("fit", ""):
		var gauge: Array = p.smith.gauge()
		var full: bool = gauge and gauge[1] >= 1
		var width := text(corner - Vector2(title + 26, up + 2), Guns.FITS[g.fit].tag, 17, DIM_BONE if not full else AMBER.lerp(BONE, 0.5 + 0.5 * sin(time * 9)), 1, plain, 5)
		if gauge:
			var bar := Rect2(corner.x - title - 26 - 74, corner.y - up - 26, 74, 7)
			ink.draw_rect(bar.grow(2), INK)
			ink.draw_rect(Rect2(bar.position, Vector2(74 * gauge[1], 7)), AMBER if not full else Color("ff7a2a"))
			if full and g.stats.has("urn"):
				key(corner - Vector2(title + 26 + width + 32, up + 20), "G", 14)
	if p.guns.size() > 1:
		var other: String = p.guns[1 - p.slot].stats.name
		var width := text(corner - Vector2(0, up + 37), other, 17, DIM_BONE, 1, plain, 5)
		key(corner - Vector2(width + 32, up + 55), str(2 - p.slot), 14)
	paint_kit(corner - Vector2(0, up + 37 + 34))

# What the levers of the iron coffin do. How it's doing is on its own gauges.
func paint_levers() -> void:
	var suit = arena.player.suit
	if not suit.worn():
		return
	var at := ink.size - Vector2(30, 28)
	var seen := clampf(9 - suit.t, 0.45, 1) if suit.mood == "worn" else 1.0
	var all := [["F", "climb out"], ["R", "blow it up"], ["C", "ram them"], ["SPACE", "jets"], ["RIGHT", "grab. Let go: throw. Keep on: crush"], ["CLICK", "cannon"]] if suit.mood == "worn" else []
	for it: Array in all:
		text(at, it[1], 17, Color(BONE, seen), 1, plain, 5)
		var wide := plain.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		key(at - Vector2(wide + 14 + key_width(it[0], 14), 17), it[0], 14)
		at.y -= 28
	text(at - Vector2(0, 6), "IRON COFFIN" if suit.mood == "worn" else "IT'S GOING UP", 24, Color("ffb040") if suit.mood == "worn" or fmod(time, 0.24) < 0.12 else Color("ff2a1c"), 1, heavy, 6)

# What's in your pockets, above your guns, and how long what's flying out there still lasts.
func paint_kit(at: Vector2) -> void:
	var kit = arena.player.kit
	for i: int in [1, 0]:
		if kit.have[i]:
			var thing: Dictionary = Shop.Kit.ALL[kit.have[i]]
			var width := text(at, thing.name, 17, Color(thing.color).lerp(BONE, 0.4), 1, plain, 5)
			key(at - Vector2(width + 32, 18), str(i + 3), 14)
			at.y -= 32
	for it: Array in lasting():
		var d: Node3D = it[0]
		var id: String = d.name.rstrip("0123456789")
		var share := clampf(d.left / d.LASTS, 0, 1)
		var low := share < 0.2 and fmod(time, 0.4) < 0.2
		var width := text(at, Shop.Kit.ALL[id].name, 14, Color(DIM_BONE, it[1]), 1, plain, 4)
		ink.draw_rect(Rect2(at.x - width - 92, at.y - 10, 82, 9), Color(INK, INK.a * it[1]))
		ink.draw_rect(Rect2(at.x - width - 91, at.y - 9, 80 * share, 7), Color(Color("ff4a38") if low else Color(Shop.Kit.ALL[id].color), it[1]))
		at.y -= 26 * it[1]

# What's still up there for you, and how clearly it says so: a second after it's done, its bar fades away.
func lasting() -> Array:
	var all := []
	for d: Variant in arena.player.kit.flying:
		if is_instance_valid(d) and not d.is_queued_for_deletion():
			var seen: float = clampf((1.4 - d.since) / 0.4, 0, 1) if d.get("mood") in ["leave", "fall", "dive"] else 1.0
			if seen > 0:
				all.append([d, seen])
	return all

func paint_cross() -> void:
	var p = arena.player
	if p.suit:
		paint_slit()
		return
	var s: Dictionary = p.weapon().stats
	var at := ink.size / 2
	var kick: float = maxf(p.recoil[0], p.recoil[1])
	at += p.aim_spot() * ink.size.y / 2 # where the barrel points, which is never quite where you look
	var gap: float = 5 + p.scatter(s) * 260 + kick * 9 + Vector2(p.velocity.x, p.velocity.z).length() * 0.45
	var shown: float = (1 - clampf(p.aim * 2, 0, 1) if p.optic() else 1.0) * (1 - p.dash)
	gap += p.dash * 22
	gap *= 1 - p.aim * 0.4
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		ink.draw_line(at + way * (gap - 1), at + way * (gap + 9), Color(0, 0, 0, 0.55 * shown), 2.6)
		ink.draw_line(at + way * gap, at + way * (gap + 8), Color(BONE, shown), 1.2)
	ink.draw_circle(at, 1.1, Color(BONE, shown))
	paint_marker(at)

# In the iron coffin: a square for the cannon that gets wider as it fires, and red when it's too hot.
func paint_slit() -> void:
	var suit = arena.player.suit
	if not suit.worn():
		return
	var at: Vector2 = ink.size / 2 + arena.player.aim_spot() * ink.size.y / 2 # where its arms point
	var wide: float = 15 + suit.spin * 5 + suit.heat * 9 + (5 if suit.flash > 0 else 0)
	var color := Color("ffcf80").lerp(Color("ff2a1c"), suit.heat) if suit.jammed <= 0 else Color("ff2a1c")
	for x: float in [-1, 1]:
		for y: float in [-1, 1]:
			var corner := at + Vector2(x, y) * wide
			for pass_of: Array in [[Color(0, 0, 0, 0.55), 5.0], [color, 2.6]]:
				ink.draw_line(corner, corner - Vector2(x * 8, 0), pass_of[0], pass_of[1])
				ink.draw_line(corner, corner - Vector2(0, y * 8), pass_of[0], pass_of[1])
	ink.draw_circle(at, 1.6, color)
	paint_marker(at)

func paint_marker(at: Vector2) -> void:
	if marker > 0:
		var color := Color("ff3222") if marker_head else BONE
		var far := 9 + (1 - marker) * (12 if marker_head else 7)
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			ink.draw_line(at + way * far, at + way * (far + (11 if marker_head else 7)), Color(color, marker), 4 if marker_head else 3)

# A coffin, seen from the side, that empties.
func paint_boss() -> void:
	if not is_instance_valid(arena.boss) or arena.boss.health <= 0:
		return
	var share: float = float(arena.boss.health) / arena.boss.max_health
	var at := Vector2(ink.size.x / 2 - 270, 52)
	coffin(at + Vector2(-5, -5), 550, 32, 1, STONE)
	coffin(at, 540, 22, 1, Color("120606"))
	coffin(at, 540, 22, share, BLOOD)
	for k in range(1, 8):
		ink.draw_line(at + Vector2(k * 67.5, 0), at + Vector2(k * 67.5, 22), Color(0, 0, 0, 0.45), 2)
	text(Vector2(ink.size.x / 2, 103), Floors.theme(arena.tower_seed, arena.wave).boss, 24, BONE, 0)

func coffin(at: Vector2, long: float, high: float, share: float, color: Color) -> void:
	var points := PackedVector2Array([at + Vector2(0, high * 0.22)])
	var end := long * share
	var shoulder := long * 0.16
	points.append(at + Vector2(minf(shoulder, end), 0))
	points.append(at + Vector2(end, high * 0.25 * maxf(end - shoulder, 0) / (long - shoulder)))
	points.append(at + Vector2(end, high - high * 0.25 * maxf(end - shoulder, 0) / (long - shoulder)))
	points.append(at + Vector2(minf(shoulder, end), high))
	points.append(at + Vector2(0, high * 0.78))
	if share > 0.01:
		ink.draw_colored_polygon(points, color)

func paint_powers() -> void:
	var on := []
	if arena.insta > 0: on.append(["INSTA-KILL", arena.insta, Color("ff4a4a")])
	if arena.double > 0: on.append(["DOUBLE POINTS", arena.double, AMBER])
	for k in on.size():
		var at := Vector2(ink.size.x / 2 + (k - (on.size() - 1) / 2.0) * 150, ink.size.y - 62)
		if on[k][1] < 4 and fmod(time, 0.4) < 0.15:
			continue
		ink.draw_circle(at, 25, INK)
		ink.draw_arc(at, 22, -PI / 2, -PI / 2 + TAU * on[k][1] / arena.POWER_TIME, 40, on[k][2], 5)
		text(at + Vector2(0, 9), str(ceili(on[k][1])), 24, BONE, 0, heavy, 0)
		text(at + Vector2(0, 45), on[k][0], 17, on[k][2], 0, plain, 5)

# The moment to stab it. Dark until then.
func paint_stab() -> void:
	var now: bool = arena.player.stab.ready()
	var at := Vector2(ink.size.x / 2, ink.size.y * 0.91) + (Vector2(randf_range(-3, 3), randf_range(-3, 3)) if now else Vector2.ZERO)
	strip(Rect2(at.x - 130, at.y - 40, 260, 72))
	key(at + Vector2(-108, -26 + (5 if now else 0)), "F", 38)
	var s = arena.player.stab
	if not now:
		ink.draw_rect(Rect2(at.x - 114, at.y - 32, 56, 56), Color(0, 0, 0, 0.62))
		ink.draw_arc(at + Vector2(-86, -4), lerpf(96, 34, clampf(s.t / s.opens, 0, 1)), 0, TAU, 40, Color(BONE, 0.7), 4) # closes in on the key
	text(at + Vector2(-42, 8), "TAP" if now else "WAIT", 38, Color("ff5a3a") if now else DIM_BONE, -1, heavy, 0)

# Which key to smash, and how far along you are.
func paint_leech() -> void:
	var grip: float = arena.player.grip
	var down := fmod(time, 0.24) < 0.12
	var at := Vector2(ink.size.x / 2 + randf_range(-2, 2) * grip, ink.size.y * 0.76)
	strip(Rect2(at.x - 190, at.y - 40, 380, 92))
	key(at + Vector2(-166, -26 + (4 if down else 0)), "F", 38)
	text(at + Vector2(-100, 8), "RIP IT OFF", 38, BONE if down else Color("ff6a55"), -1, heavy, 0)
	ink.draw_rect(Rect2(at.x - 166, at.y + 30, 332, 12), Color("3a0d0b"))
	ink.draw_rect(Rect2(at.x - 166, at.y + 30, 332 * clampf(grip, 0, 1), 12), BLOOD.lerp(Color("ff5a3a"), grip))

func paint_prompt() -> void:
	if arena.player.stab.how:
		if arena.player.stab.how == "hold":
			paint_stab()
		return
	if arena.player.leech:
		paint_leech()
		return
	var what: String = arena.shop.prompt() if arena.shop and not arena.player.hands_full() else ""
	var stands: bool = what == ""
	for d: Variant in arena.player.kit.flying if stands else []:
		if is_instance_valid(d) and d.has_method("prompt") and d.prompt():
			what = d.prompt()
	if what == "":
		return
	var usable := what.begins_with("[F] ")
	what = what.trim_prefix("[F] ")
	var width := plain.get_string_size(what, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + (40 if usable else 0)
	var at := Vector2(ink.size.x / 2 - width / 2, ink.size.y * 0.72)
	var more: Array[String] = arena.shop.details() if not stands else ([] as Array[String])
	var wide := width
	for line in more:
		wide = maxf(wide, plain.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	strip(Rect2(ink.size.x / 2 - wide / 2 - 20, at.y - 28, wide + 40, 42 + more.size() * 22))
	for i in more.size():
		text(Vector2(ink.size.x / 2, at.y + 25 + i * 22), more[i], 17, AMBER if i == 0 and more.size() > 1 else DIM_BONE, 0, plain, 0)
	if usable:
		key(at + Vector2(0, -23), "F", 20)
		at.x += 40
	text(at, what, 24, BONE if not usable or stands or arena.cash >= arena.shop.price() else Color("ff6a55"), -1, plain, 0)

# When you're down, when you help someone, and when the others aren't there yet.
func paint_friends() -> void:
	var said: Array = arena.coop.words()
	var at := Vector2(ink.size.x / 2, ink.size.y - 74)
	var wide := maxf(maxf(heavy.get_string_size(said[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x, plain.get_string_size(said[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x), 332)
	strip(Rect2(at.x - wide / 2 - 30, at.y - 40, wide + 60, 104))
	text(at, said[0], 38, Color("ff6a55") if arena.player.down else BONE, 0, heavy, 0)
	text(at + Vector2(0, 26), said[1], 17, DIM_BONE, 0, plain, 0)
	if said[2] >= 0:
		ink.draw_rect(Rect2(at.x - 166, at.y + 40, 332, 12), Color("3a0d0b"))
		ink.draw_rect(Rect2(at.x - 166, at.y + 40, 332 * said[2], 12), AMBER)

# Slams in, holds, and tears away.
func paint_banner() -> void:
	if banner_time > 2.2 or banner == "":
		return
	var lines := banner.split("\n")
	var slam := 1 + pow(maxf(1 - banner_time / 0.14, 0), 2) * 1.2
	var gone := clampf((banner_time - 1.8) / 0.4, 0, 1)
	var wide := heavy.get_string_size(lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
	ink.draw_set_transform(Vector2(ink.size.x / 2 + gone * gone * 60, 178), -0.02, Vector2.ONE * slam)
	strip(Rect2(-wide / 2 - 50, -56, wide + 100, 74), Color(INK, INK.a * (1 - gone)), 16)
	ink.draw_rect(Rect2(-wide / 2 - 50, 20, (wide + 100) * clampf(banner_time / 0.35, 0, 1), 4), Color(BLOOD, 1 - gone))
	text(Vector2(0, 5), lines[0], 64, Color(BONE, 1 - gone), 0, heavy, 0)
	if lines.size() > 1:
		text(Vector2(0, 54), lines[1].to_upper(), 24, Color(AMBER, 1 - gone), 0)
	ink.draw_set_transform(Vector2.ZERO)

# --- Menus ---

# The title is a sign on the rooftops of its own city.
func paint_menu() -> void:
	var size := ink.size
	ink.draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.035, 0.035, 0.78))
	var moon := Vector2(size.x / 2 + 235, 118)
	for k in 3:
		ink.draw_circle(moon, 92 + k * 16, Color(0.85, 0.88, 0.75, 0.05))
	ink.draw_circle(moon, 84, Color("cfd6bb"))
	for crater: Array in [[Vector2(-26, -18), 17], [Vector2(22, 8), 11], [Vector2(-6, 34), 8], [Vector2(34, -34), 7]]:
		ink.draw_circle(moon + crater[0], crater[1], Color("b9c1a4"))
	var each := 68.0
	var from := size.x / 2 - each * TITLE.length() / 2
	for k in range(-9, TITLE.length() + 9):
		var letter := k >= 0 and k < TITLE.length()
		var x := from + k * each
		var roof := 172.0 + hash(k * 5 + 3) % 34 if letter else 235.0 + hash(k * 11) % 95
		ink.draw_rect(Rect2(x + 1, roof, each - 2, size.y - roof), Color("0b100f") if letter else Color("080c0b"))
		ink.draw_rect(Rect2(x - 1, roof - 4, each + 2, 5), Color("2a322f"))
		for w in 72:
			if hash(k * 97 + w * 13) % 9 == 0:
				var flick := 0.55 if sin(time * 0.7 + w * k) > 0.98 else 1.0
				ink.draw_rect(Rect2(x + 9 + w % 4 * 13.5, roof + 14 + w / 4 * 24, 8, 11), Color(0.75, 0.52, 0.2, (0.5 if letter else 0.25) * flick))
		if letter:
			ink.draw_line(Vector2(x + each / 2 - 12, roof - 4), Vector2(x + each / 2 - 12, roof - 22), Color("2a322f"), 3)
			ink.draw_line(Vector2(x + each / 2 + 12, roof - 4), Vector2(x + each / 2 + 12, roof - 22), Color("2a322f"), 3)
			var broken := k == 7 and sin(time * 13) + sin(time * 5.1) > 0.9 # one letter has a bad connection
			var glow := Color("5a1a16") if broken else Color("f03a28")
			if not broken:
				text(Vector2(x + each / 2, roof - 13), TITLE[k], 84, Color(1, 0.15, 0.08, 0.18), 0, heavy, 18)
			text(Vector2(x + each / 2, roof - 13), TITLE[k], 84, glow, 0, heavy, 8)
	var again: bool = arena.wave > 0
	var middle := size.x / 2
	# As wide as what's on it.
	var hint := "FLOOR %d     SCORE %s     BEST %s     SEED %d" % [arena.wave, thousands(arena.score), thousands(arena.best), arena.tower_seed] if again \
		else "After each floor, take an upgrade from a coffin by the stairs"
	var wide := plain.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if again else 17).x
	var rows := [KEYS.slice(0, 5), KEYS.slice(5)] # two rows
	var widths := rows.map(func(row: Array) -> float: return row.reduce(func(sum: float, k: Array) -> float:
		return sum + key_width(k[0], 14) + 8 + plain.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30, -30.0))
	wide = maxf(580, maxf(wide, widths.max())) + 90
	strip(Rect2(middle - wide / 2, 262, wide, 232), Color(0.03, 0.035, 0.035, 0.9), 12)
	var on: bool = arena.coop and not arena.get_tree().paused # for the others
	text(Vector2(middle, 312), "CLICK TO CLIMB" if not again else "THE OTHERS PLAY ON" if on else "PAUSED", 48, BONE, 0)
	text(Vector2(middle, 339), "nobody hunts you in here. click or press Esc to go on" if again and on else "click or press Esc to go on" if again else "clear each floor, take the stairs, don't look down", 17, Color(AMBER, 0.75 + 0.25 * sin(time * 3)), 0, plain, 0)
	ink.draw_rect(Rect2(middle - 290, 354, 580, 2), BLOOD)
	for r in rows.size():
		var at := Vector2(middle - widths[r] / 2, 372 + r * 38)
		for k: Array in rows[r]:
			at.x += key(at, k[0], 14) + 8
			at.x += text(at + Vector2(0, 17), k[1], 17, BONE, -1, plain, 0) + 30
	text(Vector2(middle, 474), hint, 20 if again else 17, DIM_BONE, 0, plain, 0)
	if again:
		paint_build(middle - wide / 2 - 14)

# What you've made of yourself, beside the menu: your guns on the left, and your upgrades from the right on.
func paint_build(room: float) -> void:
	var p = arena.player
	var y := 232.0
	for g: Dictionary in p.guns:
		y = entry(Vector2(28, y), g.stats.name, Guns.about(g.id, g.level, g.get("fit", "")), Color(g.stats.glow), 20) + 6
	var at := Vector2(ink.size.x - room + 4, 232)
	for k in p.perks.size():
		var perk: Dictionary = Shop.PERKS[p.perks[k]]
		if at.x > 28 and at.y > ink.size.y - 40: # go on under the guns
			at = Vector2(28, y + 14)
		at.y = entry(at, perk.name, [perk.what], Color(perk.color), 17)

# A name with a few lines under it. Returns where the next one goes.
func entry(at: Vector2, name: String, lines: Array, color: Color, size: int) -> float:
	text(at, name, size, color, -1, plain, 5)
	for line: String in lines:
		at.y += 16
		text(at, line, 14, BONE.darkened(0.12), -1, plain, 4)
	return at.y + 21

func paint_death() -> void:
	var size := ink.size
	var t := clampf(arena.over_time / 0.8, 0, 1)
	ink.draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0, 0, 0.5 * t))
	var up := 1 - pow(1 - t, 3) # it comes out of the ground
	var foot := Vector2(size.x / 2, size.y + 20 + (1 - up) * 560)
	gravestone(foot + Vector2(8, 6), 236, 560, Color(0, 0, 0, 0.5))
	gravestone(foot, 230, 560, Color("59625e"))
	gravestone(foot, 214, 540, Color("6b7571"))
	for line: Array in CRACKS[0] + CRACKS[1]:
		var crack := PackedVector2Array()
		for c: Vector2 in line:
			crack.append(foot + Vector2(c.x * 224, -560 * (1 - c.y) + (brow(c.x, 224) if c.y < 0.3 else 0.0)))
		ink.draw_polyline(crack, Color("3c4441"), 4)
	carved(foot + Vector2(0, -432), "R.I.P.", 84)
	carved(foot + Vector2(0, -374), "FELL ON FLOOR", 30)
	carved(foot + Vector2(0, -290), str(arena.wave), 84, 0, Color("5c0f0c"))
	carved(foot + Vector2(0, -238), "SCORE  " + thousands(arena.score), 30)
	carved(foot + Vector2(0, -206), "NEW BEST" if arena.score >= arena.best and arena.score > 0 else "BEST  " + thousands(arena.best), 20)
	carved(foot + Vector2(0, -164), "Buried in tower %d" % arena.tower_seed, 17)
	carved(foot + Vector2(0, -144), "add ?seed=%d to the address to dig it up" % arena.tower_seed, 14)
	var together: bool = arena.coop and arena.coop.net.others()
	if arena.over_time > (3.5 if together else 1.0):
		text(Vector2(size.x / 2, size.y - 60), "CLICK TO CLIMB AGAIN" + (" TOGETHER" if together else ""), 38, Color(BONE, 0.7 + 0.3 * sin(time * 4)), 0)
