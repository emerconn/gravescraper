extends Node
# Photographs of a run (issue 39). arena.gd says when something happens, the album takes a picture a few frames later, when the bodies fly, and at the end the
# best pictures hang in the player's grave (grave.gd). A click there keeps a picture as a file, and one more click shows the file. Nobody is told while the player plays.
# A picture never stops the game: `Lens` hands over what the engine has drawn of the world, before the display comes on top, and the graphics chip copies that
# onto a print, with the same film as on the screen (film.gd). Only a click reads a print back.

const Arena := preload("res://game/arena.gd")
const Film := preload("res://game/film.gd")
const WIDE := 1280
const HIGH := 800
const MOST := 6 # pictures at the end. Each is 5 MB on the graphics chip
const AT_ONCE := 0.5 # seconds between the first and the last enemy who die at once
const APART := 2.0 # seconds between two pictures, or the two look alike
const CLOSE := 4.5 # metres, for a shot in the face
const NUMBERS := ["NOBODY", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE"]
const LAST := 1000.0 # what the last moment is worth: always there
const COMES := {death = 1.5, out = 0.5, every = 0.34, falls = 0.26} # seconds until the first picture drops into the grave, from one picture to the next, and how long each falls
const PAPER := Vector2(1.0, 0.76) # a print, before the print is made as big as there's room for
const SHOWN := Vector2(0.92, 0.575) # and the picture on the print
const READS := 0.8 # metres from the player's eyes, of the print the player looks at
const TONED := """
shader_type texture_blit;
render_mode blend_disabled;
#include "res://game/light.gdshaderinc"
uniform sampler2D view : hint_blit_source0;
uniform sampler3D grade : filter_linear, repeat_disable; // the colours of the floor
uniform vec2 part = vec2(1.0); // of the view that is on the picture
uniform float contrast = 1.2;
uniform mat3 into; // the engine's own way from light to what a screen can show (AgX), which film.gd goes back
uniform mat3 back;
void blit() {
	vec3 c = into * max(texture(view, 0.5 + (UV - 0.5) * part).rgb, 0.0);
	vec3 low = pow(max(c, 0.0001), vec3(contrast)), over = max(c - 0.18, 0.0);
	float steep = contrast * 0.82;
	low = low / (0.82 / 0.18 * pow(0.18, contrast) + low);
	c = mix(low, 0.18 + (0.00316 * over * over + steep * over) / (1.0 + steep * over / 0.82), step(0.18, c));
	COLOR0 = vec4(texture(grade, clamp(to_screen(back * c), 0.0, 1.0)).rgb, 1.0);
}
"""
# The picture on the paper: pale in the dark parts and brown at the edges like an old print, with dust and scratches, all in hard little blocks.
const PRINT := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, fog_disabled, shadows_disabled;
uniform sampler2D picture : filter_linear_mipmap, repeat_disable;
uniform float number = 0.0;
uniform float near = 0.0; // the player looks at the picture
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + number) * 43758.5453); }
void fragment() {
	vec3 c = texture(picture, UV).rgb;
	vec2 block = floor(UV * vec2(96.0, 60.0)), out_ = abs(UV - 0.5) * 2.0;
	float edge = max(out_.x, out_.y), dust = rnd(block);
	c = mix(pow(c, vec3(0.82)) * 1.2 + vec3(0.035, 0.026, 0.018), vec3(0.36, 0.27, 0.16) * (0.4 + c), smoothstep(0.82, 1.1, edge + dust * 0.1) * 0.7);
	c = mix(c, vec3(0.8, 0.74, 0.62), step(0.9965, dust) * 0.55);
	c = mix(c, vec3(0.8, 0.74, 0.62), step(0.975, rnd(vec2(block.x, 3.0))) * step(0.55, rnd(vec2(block.x, floor(block.y / 7.0)))) * 0.1);
	ALBEDO = to_light(c * mix(1.05, 1.25, near));
}
"""

# Hands over what the engine has drawn of the world, for one frame.
class Lens extends CompositorEffect:
	var to: Callable

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
		access_resolved_color = true

	func _render_callback(_when: int, data: RenderData) -> void:
		var drawn: RenderSceneBuffersRD = data.get_render_scene_buffers()
		if drawn:
			to.call_deferred(drawn.get_color_texture(), Vector2(drawn.get_internal_size()))

static var folder := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Gravescraper") if DisplayServer.get_name() != "headless" else "user://photographs"
static var opens := OS.shell_show_in_file_manager # Finder or Explorer, with the file marked
static var toned: ShaderMaterial
static var printed: Shader

var arena: Node3D
var clock := 0.0
var photos: Array[Dictionary] = [] # {what, worth, line, floor, when, picture, kept}, in the order of taking
var coming := {} # the picture to be taken next: also when (`due`), where to look, and whether the moment is still true (`holds`)
var latest := {}
var fell: Array[float] = [] # when the last enemies died
var hung := 0.0 # seconds that the player has been lying among the pictures
var lens := Lens.new()
var onto: DrawableTexture2D # the print the next frame goes on
var blanks: Array[DrawableTexture2D] = []
var spare := DrawableTexture2D.new() # painted along and never looked at (`spare` in pools.gd)

func _init() -> void:
	if not toned:
		toned = Arena.shaded(TONED)
		toned.set_shader_parameter("into", Film.BACK_IN.inverse())
		toned.set_shader_parameter("back", Film.BACK_OUT.inverse())
		printed = Shader.new()
		printed.code = PRINT
	lens.to = develop
	spare.setup(WIDE, HIGH, DrawableTexture2D.DRAWABLE_FORMAT_RGBA8, Color.BLACK)
	for k in MOST + 1:
		var blank := DrawableTexture2D.new()
		blank.setup(WIDE, HIGH, DrawableTexture2D.DRAWABLE_FORMAT_RGBA8, Color.BLACK, true)
		blanks.append(blank)

# A print keeps the print's spot on the wall, and the spot keeps the print for a click: such a ring is never freed, and every death left some 11 MB of pictures on the chip.
func _exit_tree() -> void:
	for p in photos:
		p.erase("spot")

# --- What's worth a picture ---

func died(e: Node3D) -> void:
	var at: Vector3 = e.middle()
	if e.boss:
		sees("boss", 150, "%s FALLS" % arena.Boss.NAMES.get(e.kind, "A BOSS"), at, 0.6)
	if arena.city.kaboom.sweeping() or not in_view(at):
		return
	fell = fell.filter(func(t: float) -> bool: return clock - t < AT_ONCE)
	fell.append(clock)
	var many := fell.size()
	if many > 2:
		var line := "%s AT ONCE" % (NUMBERS[many] if many < NUMBERS.size() else str(many))
		if latest.get("what") == "many" and clock - latest.when < AT_ONCE: # the picture is taken, and the counting goes on
			latest.worth = maxf(latest.worth, many * 12.0)
			latest.line = line
		else:
			sees("many", many * 12.0, line, at, 0.1)
		return
	var who := e.get_instance_id()
	var far: float = at.distance_to(arena.player.camera.global_position)
	if far < CLOSE:
		sees("close", 48 - far * 5, "RIGHT IN THE FACE", at, 0.07, func() -> bool:
			var there: Object = instance_from_id(who)
			return there and there.pieces.size() > 1 and there.pieces[1].has("gone"))
	if not photos:
		sees("first", 4, "THE FIRST BLOOD", at, 0.12)

func bang(at: Vector3, reach: float) -> void:
	var crowd: int = arena.near(at, reach + 1.0).size()
	if crowd > 2 and at.distance_to(arena.player.position) > 3.0:
		sees("bang", 8 + crowd * 9.0, "%s AROUND THE BLAST" % (NUMBERS[crowd] if crowd < NUMBERS.size() else str(crowd)), at, 0.12)

func kaboom() -> void:
	var k = arena.city.kaboom
	sees("kaboom", 130, "KABOOM", arena.player.position + k.way * 60 + Vector3.UP * 4, k.ARRIVES - 0.7, Callable(), 1.5)

# The last picture there was before the player died.
func ends() -> void:
	coming = {}
	if not arena.player.last.buried: # in there everything is dark
		take({what = "last", worth = LAST, line = "THE LAST MOMENT"})

# worth: only what's better than the picture there already is of the same kind is taken. at: what has to be in view. after: seconds until then, and for how long the album waits for the
# player to look there.
func sees(what: String, worth: float, line: String, at := Vector3.INF, after := 0.0, holds := Callable(), late := 0.3) -> void:
	if arena.over or not arena.loaded or coming.get("worth", 0.0) >= worth or not is_better(what, worth):
		return
	var due: float = minf(coming.due, clock + after) if coming and coming.what == what else clock + after
	coming = {what = what, worth = worth, line = line, at = at, due = due, late = due + late, holds = holds}

func is_better(what: String, worth: float) -> bool:
	return not photos.any(rivals.bind(what, worth)) and (photos.size() < MOST or photos.any(func(p: Dictionary) -> bool: return p.worth < worth))

# Whether that picture is in the way of a new picture.
func rivals(p: Dictionary, what: String, worth: float) -> bool:
	return p.worth >= worth and (p.what == what or clock - p.when < APART)

func in_view(at: Vector3) -> bool:
	var from := get_viewport().get_camera_3d()
	return from and from.is_position_in_frustum(at) and (from.global_position.distance_to(at) > 50 or arena.ray(from.global_position, at, Arena.WORLD).is_empty()) # no wall in between, except before a KABOOM, which is everywhere

func _physics_process(delta: float) -> void:
	if arena.over:
		return
	clock += delta
	if arena.player.edge.how == "hangs":
		sees("edge", 45, "HANGING ON", Vector3.INF, 0.6)
	if not coming or clock < coming.due or onto or arena.player.fall.daze > 0.3: # nobody wants a picture of a daze
		return
	var now := coming
	if clock > now.late:
		coming = {}
	elif (now.at == Vector3.INF or in_view(now.at)) and (not now.holds.is_valid() or now.holds.call()):
		coming = {}
		take(now)

# --- Taking a picture ---

func take(m: Dictionary) -> void:
	for p: Dictionary in photos.filter(func(p: Dictionary) -> bool: return p.what == m.what or clock - p.when < APART and m.what != "last"):
		forget(p)
	if photos.size() == MOST:
		forget(photos.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if a.worth <= b.worth else b))
	m.merge({when = clock, floor = arena.wave, picture = blanks.pop_back(), kept = "", warm = 0.0})
	photos.append(m)
	latest = m
	look(m.picture)

# A picture that something else has taken (rodeo.gd), in place of the least of the others.
func adds(what: String, worth: float, line: String, picture: Texture2D) -> void:
	for p: Dictionary in photos.filter(func(p: Dictionary) -> bool: return p.what == what):
		forget(p)
	if photos.size() == MOST:
		forget(photos.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if a.worth <= b.worth else b))
	photos.append({what = what, worth = worth, line = line, when = clock, floor = arena.wave, picture = picture, kept = "", warm = 0.0})

func forget(p: Dictionary) -> void:
	photos.erase(p)
	if p.picture is DrawableTexture2D:
		blanks.append(p.picture)

# The next frame goes on that print.
func look(print_: DrawableTexture2D) -> void:
	if not RenderingServer.get_rendering_device():
		return
	onto = print_
	arena.reflections.works([lens])

func develop(drawn: RID, size: Vector2) -> void:
	if not onto or not is_inside_tree():
		return
	arena.reflections.works([])
	var view := Texture2DRD.new()
	view.texture_rd_rid = drawn
	var shape := float(WIDE) / HIGH
	toned.set_shader_parameter("part", Vector2(minf(shape * size.y / size.x, 1.0), minf(size.x / size.y / shape, 1.0)))
	toned.set_shader_parameter("contrast", arena.air.tonemap_agx_contrast)
	toned.set_shader_parameter("grade", arena.air.adjustment_color_correction)
	onto.blit_rect_multi(Rect2i(0, 0, WIDE, HIGH), [view], [spare], Color.WHITE, 0, toned)
	onto = null

# Both shaders, once, while the game loads (warmup.gd).
func sample() -> Node3D:
	look(blanks[0])
	return sheet(blanks[0], 0)

# --- In the grave ---

static func sheet(picture: Texture2D, number: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = QuadMesh.new()
	m.mesh.size = SHOWN
	m.material_override = ShaderMaterial.new()
	m.material_override.shader = printed
	m.material_override.set_shader_parameter("picture", picture)
	m.material_override.set_shader_parameter("number", float(number))
	return m

# The prints, for the wall at the player's feet, over the list of keys, which a dead player doesn't need.
func pin(grave: Node3D) -> void:
	var each := minf(0.6, 2.3 / photos.size())
	var wide := minf(each * 1.17, 0.6)
	var top: float = grave.Pages.TABS - 0.1 - PAPER.y * wide / 2 # under the tabs, or the prints hide the tabs (the user: nothing may ever hide text in the menu)
	var steps := clampf(top - PAPER.y * wide / 2 - 0.32, 0.0, 0.15) # and nothing lower than that is ever in view
	for i in photos.size():
		var p := photos[i]
		if p.picture is DrawableTexture2D:
			p.picture.generate_mipmaps()
		p.wide = wide
		p.at = Vector2((i - (photos.size() - 1) / 2.0) * each, top if i % 2 else top - steps)
		p.tilt = randf_range(0.03, 0.09) * (1 if i % 2 else -1)
		p.on = Node3D.new()
		p.paper = Arena.matte(Color("d9d2be")).duplicate()
		p.paper.emission = Color("b8ae98")
		p.on.add_child(Arena.mesh_box(Vector3(PAPER.x, PAPER.y, 0.02), p.paper))
		var picture := sheet(p.picture, i)
		picture.position = Vector3(0, PAPER.y / 2 - 0.04 - SHOWN.y / 2, 0.012)
		p.on.add_child(picture)
		p.on.add_child(Arena.mesh_box(Vector3(0.045, 0.045, 0.06), Arena.matte(Color("4a4642")), Vector3(0.02, PAPER.y / 2 - 0.045, 0.03)))
		p.name = grave.written(says(p), 0.062, grave.INK)
		p.high = p.name.pixel_size
		fits(p)
		p.name.position = Vector3(0, -PAPER.y / 2 + 0.075, 0.013)
		p.name.rotation.z = randf_range(-0.02, 0.02)
		p.on.add_child(p.name)
		p.under = Arena.mesh_box(Vector3(0.8, 0.012, 0.004), Arena.glow(Color("b0140c"), 0.6), Vector3(0, -PAPER.y / 2 + 0.025, 0.012))
		p.on.add_child(p.under)
		if p.what == "last": # with the print of a bloody thumb
			for k in 20:
				if k not in [0, 3, 16, 19]:
					p.on.add_child(Arena.mesh_box(Vector3(0.026, 0.026, 0.004), Arena.glow(Color(["7a0c08", "5c0806", "8a100a"][k * 7 % 3]), 0.35), Vector3(0.41 + k % 4 * 0.026, -0.12 + k / 4 * 0.026, 0.014)))
		p.on.hide()
		grave.add_child(p.on)

static func says(p: Dictionary) -> String:
	return p.kept if p.kept else "FLOOR %d. %s" % [p.floor, p.line]

# A long text gets smaller letters, so that the text stays on the paper.
static func fits(p: Dictionary) -> void:
	p.name.pixel_size = p.high * minf(1.45 / 0.062 / says(p).length(), 1.0)

# In every frame that the dead player lies there: one print after the other drops onto the wall, and the print under the mouse comes closer.
func hangs(grave: Node3D, delta: float) -> void:
	if not photos or not grave.landed or not grave.is_written():
		return
	if "on" not in photos[0]:
		pin(grave)
	hung += delta
	for i in photos.size():
		var p := photos[i]
		var s: float = clampf((hung - COMES[grave.how] - i * COMES.every) / COMES.falls, 0, 1)
		if s <= 0:
			continue
		p.on.visible = grave.pages.page == grave.Pages.FIRST
		if s == 1 and "spot" not in p:
			p.spot = {wall = 1, area = Rect2(p.at - PAPER * p.wide / 2, PAPER * p.wide), use = keep.bind(p), text = says.bind(p), name = p.name, line = p.under, ink = grave.INK, warm = 0.0, page = grave.Pages.FIRST}
			grave.spots.append(p.spot)
			grave.noise("print_pin", randf_range(0.88, 1.11))
			grave.crumble(7, 0.5)
			grave.shock = maxf(grave.shock, 0.2)
		p.warm = lerpf(p.warm, p.spot.warm if "spot" in p else 0.0, 1 - exp(-delta * 12))
		var swings: float = sin(grave.clock * 1.1 + i * 2) * 0.012 + 0.16 * exp(-maxf(hung - COMES[grave.how] - i * COMES.every - COMES.falls, 0) * 5) * sin(hung * 17)
		var home: Transform3D = grave.walls[1] * Transform3D(Basis(Vector3.BACK, p.tilt + swings).scaled(Vector3.ONE * p.wide), Vector3(p.at.x, p.at.y + (1 - s * s) * 1.3, 0.05 + i * 0.012))
		var eyes: Camera3D = grave.eye
		var there: Vector3 = eyes.basis.inverse() * eyes.position.direction_to(home.origin)
		var most: Vector2 = Vector2(eyes.get_viewport().get_visible_rect().size.aspect(), 1) * tan(deg_to_rad(eyes.fov) / 2) * READS - PAPER * p.wide * 0.56 # the whole print stays on the screen
		var close := Transform3D(eyes.basis.scaled(Vector3.ONE * p.wide), eyes.transform * Vector3(clampf(there.x, -most.x, most.x), clampf(there.y, -most.y, most.y), -READS))
		p.on.transform = home.interpolate_with(close, p.warm)
		p.on.get_child(1).material_override.set_shader_parameter("near", p.warm)
		p.paper.emission_energy_multiplier = p.warm * 0.95
	for n: Node3D in grave.legend:
		n.visible = hung <= COMES[grave.how] and grave.pages.shows(n)

# The player wants that picture. The picture is read back here, and becomes a file on another thread. The next click shows the file, and not the first, because the folder's
# window takes the player out of the full screen.
func keep(p: Dictionary) -> void:
	if p.has("file"):
		opens.call(ProjectSettings.globalize_path(p.file))
	if p.kept:
		return
	arena.hud.grave.noise("instant_camera")
	p.kept = "KEEPING"
	DirAccess.make_dir_recursive_absolute(folder)
	var image: Image = p.picture.get_image()
	var file := folder.path_join("%s floor %d %s.png" % [Time.get_datetime_string_from_system().replace("T", " ").replace(":", "."), p.floor, p.line.to_lower()])
	Arena.Gore.later(func() -> int:
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGB8)
		return image.save_png(file), func(went: int) -> void:
			p.kept = "KEPT. CLICK TO SEE THE FILE" if went == OK else "THE PICTURE CAN'T BE KEPT"
			if went == OK:
				p.file = file
			if is_instance_valid(p.name): # or the next game has begun
				fits(p))
