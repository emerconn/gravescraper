extends RefCounted
# The film the whole game is shot on: bright things burn out to white in the middle and keep the colour around the white, the dark is dark,
# and each theme has two colours, `lamp` for what has light and `shade` for what hasn't (floors.gd). The air, the moon and the
# haze are toned with the second in city.gd. What's left to do is worked out here, once for each theme: a table with every colour there
# is and what becomes of the colour, which the graphics chip looks up for each pixel. Blood is left out of the grading and only gets redder.

const Gore := preload("res://game/gore.gd")
const Floors := preload("res://game/floors.gd")
const N := 32 # steps in a table, for each of red, green and blue
const SLIDE := 0.16 # how much of the way to the next theme's colours the film goes at a time,
const EVERY := 0.07 # and the seconds between
const YOURS := "" # the theme of your grave, which has none
const BACK_OUT := Basis(Vector3(0.57077, 0.13062, 0.08907), Vector3(0.37762, 0.84296, 0.18740), Vector3(0.05161, 0.02642, 0.72353))
const BACK_IN := Basis(Vector3(2.11447, -0.37050, -0.16593), Vector3(-1.02738, 1.55293, -0.25472), Vector3(-0.08709, -0.18242, 1.42065))
const STARK := "lightning" # and as long as that lasts there's only black, white and blood (bolt.gd)

var tables := {} # theme: [the theme's slices, and the same slices nearly see-through, to be laid over another theme's]
var asked := {} # themes whose tables are being made
var stock := {} # theme: the table the graphics chip has
var here := ImageTexture3D.new() # the table the player sees up there, on the way from one theme to the next
var mix: Array[Image] = []
var shows := "" # whose colours that is, or nobody's on the way
var goes := "" # and the theme the table is on the way to
var laid := 0
var wait := 0.0
var busy := false
var seen_with := 1.2 # the contrast the tables were worked out for: the slider in the menu changes what the renderer makes of blood
var light := false # the screen can show more than white (HDR). Then the engine wants the tables in light and not in screen colours
var peak := 1.0 # and how many times as bright as white. A Mac changes that number with the brightness of the screen

func _init() -> void:
	var plain: Array[Image] = [] # or everything on the screen would compile again when the first real one comes
	for b in 2:
		plain.append(Image.create_from_data(2, 2, false, Image.FORMAT_RGB8, PackedByteArray([0, 0, b * 255, 255, 0, b * 255, 0, 255, b * 255, 255, 255, b * 255])))
	here.create(Image.FORMAT_RGB8, 2, 2, 2, false, plain)
	stock[YOURS] = here

# The colours of a theme, made on another thread the first time.
func make(theme: String) -> void:
	if theme in asked:
		return
	asked[theme] = true
	var with := seen_with
	if theme == STARK:
		if theme not in stock:
			stock[STARK] = here
		Gore.later(starkly.bind(with, peak, light), func(all: Array[Image]) -> void:
			var t := ImageTexture3D.new()
			t.create(Image.FORMAT_RGBAH, N, N, N, false, all)
			stock[STARK] = t)
		return
	var look := {} if theme == YOURS else Floors.THEMES[Floors.THEMES.find_custom(func(t: Dictionary) -> bool: return t.name == theme)] as Dictionary
	Gore.later(table.bind(Color(look.get("lamp", "ffd8a8")), Color(look.get("shade", "4a5a68")), look.get("left", 1.0), 0.5 if theme != YOURS else 0.12, with, peak, light), func(all: Array) -> void:
		if with != seen_with: # the slider has moved on
			return
		tables[theme] = all
		if theme == YOURS or not mix: # nothing has been there yet
			var t := ImageTexture3D.new()
			t.create(Image.FORMAT_RGBAH, N, N, N, false, all[0])
			if theme == YOURS:
				stock[YOURS] = t
			else:
				here = t
				mix = all[0]
				shows = theme
				goes = theme
		elif theme == shows: # the same, seen with another contrast
			mix = all[0]
			here.update(mix))

# The slider in the menu has come to rest.
func sees(with: float) -> void:
	if is_equal_approx(with, seen_with):
		return
	again(with)

# What the player's screen can show. Asked in every frame, because the player may move the window to another screen.
func shows_on(window: Window) -> void:
	var most := clampf(window.get_output_max_linear_value(), 1.0, 8.0)
	if light != window.use_hdr_2d or absf(most / peak - 1) > 0.08:
		light = window.use_hdr_2d
		peak = most
		again(seen_with)

# All tables anew.
func again(with: float) -> void:
	seen_with = with
	var had := asked.keys()
	tables.clear()
	asked.clear()
	for theme: String in had:
		if theme in [YOURS, STARK, goes]:
			make(theme)

# The theme of the floor the player is on. The film slides there in some two seconds.
func turn_to(theme: String, delta: float) -> void:
	make(theme)
	if theme not in tables or not mix or busy:
		return
	if goes != theme:
		goes = theme
		shows = "" # nobody's, on the way
		laid = 0
	wait -= delta
	if shows == goes or wait > 0:
		return
	wait = EVERY
	laid += 1
	busy = true
	var last := laid > 26
	var whole: Array[Image] = tables[goes][0]
	Gore.later(over.bind(mix, tables[goes][1]) if not last else func() -> Array[Image]: return whole, func(all: Array[Image]) -> void:
		busy = false
		mix = all
		here.update(all)
		if last:
			shows = goes)

static func over(below: Array[Image], thin: Array[Image]) -> Array[Image]:
	var out: Array[Image] = []
	for i in N:
		var one: Image = below[i].duplicate()
		one.blend_rect(thin[i], Rect2i(0, 0, N, N), Vector2i.ZERO)
		out.append(one)
	return out

# The slider in the menu: at 0 the dark is black, at 1 the player sees into every corner, and lamps and faces in the light look the same at every setting.
static func contrast(slider: float) -> float:
	return lerpf(1.6, 0.8, slider)

static func bright(c: Color) -> float:
	return c.r * 0.3 + c.g * 0.55 + c.b * 0.15

# That color, as bright as white is, and with something of red, green and blue in the color, or whatever the light falls on would go black.
static func even(c: Color, most := 2.1) -> Color:
	var l := bright(c)
	var out := Color(c.r / l, c.g / l, c.b / l)
	var top := maxf(out.r, maxf(out.g, out.b))
	return out.lerp(Color.WHITE, (top - most) / (top - 1)) if top > most else out

# The same brightness in another color. by: from `even`.
static func toned(c: Color, by: Color, much: float) -> Color:
	var l := bright(c)
	return c.lerp(Color(by.r * l, by.g * l, by.b * l), much)

static func table(lamp: Color, shade: Color, left: float, hold: float, with := 1.2, peak_ := 1.0, light_ := false) -> Array:
	lamp = even(lamp)
	shade = even(shade)
	var solid: Array[Image] = []
	var thin: Array[Image] = []
	for b in N:
		var all := PackedFloat32Array()
		all.resize(N * N * 4)
		var i := 0
		for g in N:
			for r in N:
				var from := usual(Vector3((r + 0.5) / N, (g + 0.5) / N, (b + 0.5) / N), with, peak_)
				var c := sent(grade(from.x, from.y, from.z, lamp, shade, left, hold, with), from.w, light_)
				all[i] = c.r
				all[i + 1] = c.g
				all[i + 2] = c.b
				all[i + 3] = 1.0
				i += 4
		solid.append(packed(all))
		for k in N * N:
			all[k * 4 + 3] = SLIDE
		thin.append(packed(all))
	return [solid, thin]

# What lightning leaves of all that. The white is cold, and what's as red as blood stays that way.
static func starkly(with := 1.2, peak_ := 1.0, light_ := false) -> Array[Image]:
	var out: Array[Image] = []
	for b in N:
		var all := PackedFloat32Array()
		all.resize(N * N * 4)
		var i := 0
		for g in N:
			for r in N:
				var from := usual(Vector3((r + 0.5) / N, (g + 0.5) / N, (b + 0.5) / N), with, peak_)
				var l := from.x * 0.3 + from.y * 0.5 + from.z * 0.2
				l = lerpf(l, smoothstep(0.05, 0.72, l), 0.85) # and hardly anything between
				var red := smoothstep(0.62, 0.8, (from.x - maxf(from.y, from.z)) / maxf(from.x, 0.03)) * smoothstep(0.17, 0.34, from.x) * (1 - smoothstep(0.04, 0.14, (from.y - from.z) / maxf(from.x, 0.03))) # no brick and no rust
				red = maxf(red, spilled(from.x, from.y, from.z, with))
				var c := sent(Color(lerpf(l * 0.95, minf(from.x * 1.5, 1.0), red), lerpf(l * 0.985, from.y * 0.3, red), lerpf(minf(l * 1.09 + 0.01, 1.0), from.z * 0.3, red)), from.w, light_)
				all[i] = c.r
				all[i + 1] = c.g
				all[i + 2] = c.b
				all[i + 3] = 1.0
				i += 4
		out.append(packed(all))
	return out

# How much of a bright color is blood in the light of a lamp, a shot or a fire. The tone mapping makes that orange, and then pink, so what counts is
# what the color was before: this function goes the same way back (tonemap_agx in the engine). with: the contrast (`contrast`).
static func spilled(r: float, g: float, b: float, with := 1.2) -> float:
	if r < 0.29 * with or r < maxf(g, b) * 1.25: # darker than that, and blood can't be told from brown
		return 0.0
	var c := Color(r, g, b).srgb_to_linear()
	var v := BACK_OUT * Vector3(c.r, c.g, c.b)
	for k in 3:
		v[k] = before(clampf(v[k], 0, 0.999), with)
	v = BACK_IN * v
	return smoothstep(0.93, 0.975, (v.x - maxf(v.y, v.z * 0.8)) / maxf(v.x, 0.001))

static func before(y: float, with := 1.2, peak_ := 1.0) -> float:
	var foot := 0.82 / 0.18 * pow(0.18, with)
	if y < 0.18:
		return pow(foot * y / (1 - y), 1 / with)
	y -= 0.18
	var steep := with * 0.82 # how steep the curve is in the middle
	var top := peak_ - 0.18
	var a := top / (16.29 * peak_ - 0.18) ** 2
	var b := steep - y * steep / top
	return 0.18 + (sqrt(b * b + 4 * a * y) - b) / (2 * a)

# And the way there.
static func after(x: float, with := 1.2, peak_ := 1.0) -> float:
	if x < 0.18:
		var low := pow(maxf(x, 0.0), with)
		return low / (0.82 / 0.18 * pow(0.18, with) + low)
	x -= 0.18
	var steep := with * 0.82
	var top := peak_ - 0.18
	return 0.18 + (top / (16.29 * peak_ - 0.18) ** 2 * x * x + steep * x) / (1 + steep * x / top)

# On a screen that shows more than white the engine's curve goes on up to `peak`, and city.gd has divided by `peak` (`adjustment_brightness`), so that everything fits into the table.
# Gives back the colour an ordinary screen would have got, and how many times brighter this screen shows that.
static func usual(c: Vector3, with: float, peak_: float) -> Vector4:
	if peak_ <= 1.0:
		return Vector4(c.x, c.y, c.z, 1.0)
	var bright_ := Color(c.x, c.y, c.z).srgb_to_linear() * peak_
	var v := BACK_OUT * Vector3(bright_.r, bright_.g, bright_.b)
	for k in 3:
		v[k] = after(before(clampf(v[k], 0, peak_ - 0.001), with, peak_), with)
	v = BACK_OUT.inverse() * v
	var out := Color(clampf(v.x, 0, 1), clampf(v.y, 0, 1), clampf(v.z, 0, 1))
	var more := clampf(maxf(bright_.r, maxf(bright_.g, bright_.b)) / maxf(maxf(out.r, maxf(out.g, out.b)), 0.001), 1.0, peak_)
	out = out.linear_to_srgb()
	return Vector4(out.r, out.g, out.b, more)

static func sent(c: Color, more: float, light_: bool) -> Color:
	return c.srgb_to_linear() * more if light_ else c

static func packed(all: PackedFloat32Array) -> Image:
	var out := Image.create_from_data(N, N, false, Image.FORMAT_RGBAF, all.to_byte_array())
	out.convert(Image.FORMAT_RGBAH) # every chip can draw between the steps of such a table
	return out

# What becomes of one color. left: how much of the color stays. hold: how much of the theme's color the result takes on.
static func grade(r: float, g: float, b: float, lamp: Color, shade: Color, left: float, hold: float, with := 1.2) -> Color:
	var l := r * 0.3 + g * 0.55 + b * 0.15
	var most := maxf(r, maxf(g, b))
	var strong := (most - minf(r, minf(g, b))) / maxf(most, 0.04) # signs, neon, acid: whatever has a strong color keeps the color, also where there's hardly any
	left = lerpf(left, 1.0, smoothstep(0.55, 0.9, strong) * smoothstep(0.3, 0.6, most))
	# Blood is what's red and nothing else. Rust, brick and wood have some yellow as well, and roses some blue.
	var red := smoothstep(0.76, 0.9, (r - maxf(g, b)) / maxf(r, 0.03)) * smoothstep(0.08, 0.2, r) * (1 - smoothstep(0.05, 0.14, (g - b) / maxf(r, 0.03)))
	red = maxf(red, spilled(r, g, b, with) * smoothstep(0.29 * with, 0.29 * with + 0.15, r))
	var much := (1 + 0.5 * smoothstep(0.02, 0.25, l) * smoothstep(1.0, 0.6, l)) * left # the film took some away
	var c := Color(l + (r - l) * much, l + (g - l) * much, l + (b - l) * much)
	# What has light goes one way, and what hasn't the other. A lamp's light is warm, or bright.
	var lit := smoothstep(-0.35, 0.75, (l - 0.22) * 1.6 + clampf((r - b) / maxf(most, 0.04), -1, 1) * 0.5)
	var tint := shade.lerp(lamp, lit)
	c = c.lerp(Color(tint.r * l, tint.g * l, tint.b * l), hold * (1 - smoothstep(0.6, 0.92, l)) * (1 - 0.6 * smoothstep(0.35, 0.8, strong) * smoothstep(0.15, 0.4, most)))
	var m := bright(c)
	if m > 0.001: # and more between dark and bright
		var by := lerpf(m, smoothstep(0.0, 1.0, m), 0.3) / m
		c = Color(c.r * by, c.g * by, c.b * by)
	c.g = maxf(c.g, c.r * 0.42) # what's red without being blood is rust
	c = c.lerp(Color(r * 1.35, g * 0.55, b * 0.6), red)
	return Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1))
