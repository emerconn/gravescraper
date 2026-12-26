extends Node3D
# The toe tag that hangs from your gun on a bit of string: its name, what's left in it and what's left for it. It's paper, so it
# swings with every step and shot, spins when you reload, gets bloody as you run dry and burns with a minigun that's too hot.
# It hangs on the camera, not on the gun, or it would turn away from you.

const Letters := preload("res://game/letters.gd")
const PAGE := Vector2(104, 92) # in the units of the screen, so it needs no letters of its own
const FAR := 0.25 # from your eyes: nearer than the gun, or its stock would hide it
const WIDE := 0.21 * FAR # in metres
const HANGS := 0.045 * FAR # how long the string is
const PAPER := Color("d6c79c")
const LINES := Color("2b1c12")
const RED := Color("a3130c")
const LOOK := """
shader_type spatial;
render_mode cull_disabled, shadows_disabled, specular_disabled;
uniform sampler2D page : source_color, filter_linear;
void fragment() {
	vec4 c = texture(page, FRONT_FACING ? UV : vec2(1.0 - UV.x, UV.y));
	if (c.a < 0.5) discard;
	if (!FRONT_FACING) c.rgb = vec3(0.45, 0.4, 0.29);
	ALBEDO = c.rgb * 0.5;
	EMISSION = c.rgb * 0.5; // you must be able to read it in the dark
	ROUGHNESS = 1.0;
}
"""

var arena: Node3D
var hud: CanvasLayer
var sheet := SubViewport.new()
var pen := Control.new()
var card := MeshInstance3D.new()
var string := MeshInstance3D.new()
var swing := 0.0 # how far it hangs to one side
var speed := 0.0
var spin := 0.0 # around its string
var spin_speed := 0.0
var was := Vector3.ZERO # where it hung
var pace_was := Vector3.ZERO
var said := [] # what's written on it
var gun_was := ""
var loading := false
var bumped := 0.0 # it jumps with each shot
var shots := 0
var aside := 0.0

func _init(from: Node3D, on: CanvasLayer) -> void:
	arena = from
	hud = on

func _ready() -> void:
	process_priority = 1 # after the gun has been put where it's drawn
	sheet.disable_3d = true
	sheet.transparent_bg = true
	sheet.size_2d_override_stretch = true
	sheet.size_2d_override = Vector2i(PAGE)
	sheet.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sheet.add_child(pen)
	pen.draw.connect(write)
	add_child(sheet)
	card.mesh = QuadMesh.new()
	card.mesh.size = Vector2(WIDE, WIDE * PAGE.y / PAGE.x)
	card.mesh.center_offset.y = -card.mesh.size.y / 2 * 0.86
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = LOOK
	look.set_shader_parameter("page", sheet.get_texture())
	card.material_override = look
	string.mesh = arena.box_mesh(Vector3.ONE)
	string.material_override = arena.matte(Color("8a7a5a"))
	for m in [card, string]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)

func fit(sharp: float) -> void:
	sheet.size = Vector2i(PAGE * sharp)
	said = []

func _process(delta: float) -> void:
	var p = arena.player
	var there: bool = not hud.bare and not arena.over and not p.hands_full() and p.fall.armed() and p.stowed < 0.5 and not p.gun.visible == false
	visible = there
	if not there or get_tree().paused:
		return
	delta = minf(delta, 0.05)
	var g: Dictionary = p.weapon()
	# It hangs beside your gun, and never leaves the view.
	var hold: Transform3D = p.gun.transform
	var zoom := Vector3(p.zoom(), p.zoom(), 1)
	var at: Vector3 = hold.origin / zoom + Vector3(0.125, 0.01, 0.0) + (hold.basis * Vector3(0, 0, -0.1))
	aside = move_toward(aside, float(p.reloading > 0), delta * 4)
	at += Vector3(0.09, -0.03, 0) * smoothstep(0, 1, aside) # out of the way of your hands
	at *= FAR / maxf(-at.z, 0.2)
	var half := Vector2(tan(deg_to_rad(arena.player.FOV / 2)) * FAR, 0)
	half = Vector2(half.x * hud.slate.size.x / hud.slate.size.y, half.x)
	at.x = clampf(at.x, 0.14 * FAR, half.x - WIDE * 0.62)
	at.y = clampf(at.y, -half.y + card.mesh.size.y + HANGS, half.y * 0.2)
	var pace := (at - was) / maxf(delta, 0.001)
	if was == Vector3.ZERO or pace.length() > 6:
		pace = pace_was
	speed -= (pace.x - pace_was.x) * 12.0 + p.wrist.speed.y * delta * 2.0
	pace_was = pace
	was = at
	if g.id != gun_was:
		gun_was = g.id
		spin_speed += 16
		speed += 3
	if g.ammo != shots:
		if g.ammo < shots:
			bumped = 1.0
			speed += randf_range(-1.6, 1.6) + 0.8
		shots = g.ammo
	if (p.reloading > 0) != loading:
		loading = p.reloading > 0
		spin_speed += 13
	bumped = move_toward(bumped, 0, delta * 9)
	var hangs := 0.0 # straight down, unless the floor leans
	if arena.lean.far > 1:
		var down: Vector3 = p.camera.global_basis.inverse() * arena.lean.down
		hangs = clampf(atan2(down.x, maxf(-down.y, 0.2)), -0.7, 0.7)
	for i in 2:
		speed += ((hangs - swing) * 90 - speed * 5.0) * delta / 2
		swing += speed * delta / 2
		spin_speed += (-sin(spin) * 70 - spin_speed * 4.2) * delta / 2
		spin += spin_speed * delta / 2
	swing = clampf(swing, -0.8, 0.8)
	var low := urgent(p, g)
	var big := 1 + low * 0.22 + bumped * 0.06
	position = at * zoom
	rotation = Vector3(0, 0, swing - 0.04)
	scale = zoom * big
	var hole := card.position + Vector3(0, -WIDE * 0.05, 0) # and the string goes from there to the gun
	var knot: Vector3 = transform.affine_inverse() * (hold * Vector3(0.05, 0.03, 0.02))
	var way := knot - hole
	string.transform = Transform3D(Basis(way.normalized().cross(Vector3.BACK).normalized() * 0.004 * FAR, way, Vector3.BACK * 0.004 * FAR), hole + way / 2)
	card.position = Vector3(0, -HANGS * 0.8, 0)
	card.rotation = Vector3(0, spin, 0)
	var now := [g.id, g.level, g.ammo, g.reserve, g.has("away"), g.get("fit", ""), roundi(p.heat * 20), p.smith.black(), roundi(low * 4), count(p, g), gauge(p), g.get("hot", 0)]
	if now != said:
		said = now
		pen.queue_redraw()
		sheet.render_target_update_mode = SubViewport.UPDATE_ONCE

# Where that is on the screen, so nothing is written over it (signs.gd).
func area() -> Rect2:
	if not is_visible_in_tree():
		return Rect2()
	var eye: Camera3D = arena.player.camera
	var half: float = WIDE / 2 * 1.04
	var top: Vector3 = card.position
	var there := Rect2(eye.unproject_position(global_transform * (top + Vector3(-half, 0.12 * WIDE, 0))), Vector2.ZERO)
	for corner: Vector2 in [Vector2(half, 0.12 * WIDE), Vector2(-half, -WIDE * 0.83), Vector2(half, -WIDE * 0.83)]:
		there = there.expand(eye.unproject_position(global_transform * (top + Vector3(corner.x, corner.y, 0))))
	return there

# 0 with plenty in it, 1 with nothing.
static func urgent(p, g: Dictionary) -> float:
	var s: Dictionary = g.stats
	if s.has("heat"):
		return p.heat if p.heat > 0.6 else 0.0
	if s.get("mode") == "swing" or g.has("away"):
		return 0.0
	return clampf(1 - float(g.ammo) / maxf(s.mag * 0.3, 1.01), 0, 1)

# What's in the magazine, which fills up as you reload.
static func count(p, g: Dictionary) -> int:
	if p.reloading <= 0:
		return g.ammo
	return int(mini(g.stats.mag, g.ammo + g.reserve) * (1 - clampf(p.reloading / p.reload_time, 0, 1)))

func gauge(p) -> float:
	var it: Array = p.smith.gauge()
	return snappedf(it[1], 0.05) if it else -1.0

func write() -> void:
	var p = arena.player
	var g: Dictionary = p.weapon()
	var s: Dictionary = g.stats
	var low := urgent(p, g)
	var was_ink: Control = hud.ink
	hud.ink = pen
	hud.paper(Rect2(2, 2, PAGE.x - 4, PAGE.y - 4), PAPER.lerp(Color("c23a26"), low * 0.55), hash(g.id))
	var middle := PAGE.x / 2
	pen.draw_circle(Vector2(middle, 11), 5, Color("8b7a52"))
	pen.draw_circle(Vector2(middle, 11), 3, Color("1a120c"))
	hud.text(Vector2(middle, 30), s.name, hud.fitting(s.name, PAGE.x - 14, [17, 14]), LINES, 0, hud.plain, 0)
	if g.has("away"):
		hud.text(Vector2(middle, 56), "IN THE", 20, RED, 0, hud.heavy, 0)
		hud.text(Vector2(middle, 78), "MACHINE", 20, RED, 0, hud.heavy, 0)
	elif s.has("heat"): # it burns from below
		var top: float = PAGE.y - 6 - (PAGE.y - 40) * p.heat
		var edge := PackedVector2Array()
		for k in 11:
			edge.append(Vector2(6 + k * (PAGE.x - 12) / 10, minf(top + (hash(k * 5 + int(p.heat * 20)) % 9) - 4, PAGE.y - 7)))
		edge.append(Vector2(PAGE.x - 5, PAGE.y - 5))
		edge.append(Vector2(5, PAGE.y - 5))
		pen.draw_colored_polygon(edge, Color("1c0f0a"))
		pen.draw_polyline(edge.slice(0, 11), Color("ff7a22"), 3)
		hud.text(Vector2(middle, 74), "TOO HOT" if p.reloading > 0 else "%d%%" % roundi(p.heat * 100), 24 if p.reloading > 0 else 38, Color("ff9a3a") if p.heat > 0.4 else LINES, 0, hud.heavy, 0)
	elif s.get("mode") == "swing":
		for k in 3: # what it has cut
			pen.draw_line(Vector2(22 + k * 20, 72), Vector2(36 + k * 20, 42), RED, 4)
	else:
		var now := count(p, g)
		var spare := 0.0
		if g.reserve or s.reserve:
			spare = hud.text(Vector2(PAGE.x - 9, 76), "%d" % g.reserve, 20, LINES if g.reserve else RED, 1, hud.heavy, 0)
		var wide: float = hud.heavy.get_string_size(str(now), HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		hud.text(Vector2(maxf((PAGE.x - 14 - spare - wide) / 2, 1) + 6, 74), str(now), 48, Color("e0480c") if g.get("hot", 0) > 0 and now else RED if low > 0.05 else LINES, -1, hud.heavy, 0)
		if now == 0 and g.reserve == 0:
			pen.draw_line(Vector2(12, 74), Vector2(PAGE.x - 14, 40), RED, 5) # crossed out
		# And one by one, as far as they fit.
		var each: float = (PAGE.x - 16) / s.mag
		var black: int = p.smith.black()
		for k: int in s.mag if each >= 2 else 0:
			var fat := minf(each - 1.0 if each > 3 else each - 0.4, 7)
			var there := k < now
			pen.draw_rect(Rect2(8 + k * each, PAGE.y - 13, fat, 6), RED if k + 1 == black else Color("ff5a10") if there and now - k <= g.get("hot", 0) else LINES if there else Color(LINES, 0.2))
	var full := gauge(p)
	if full >= 0:
		pen.draw_rect(Rect2(8, 32, (PAGE.x - 16) * full, 5), RED if full < 1 else Color("ff6a1a"))
	if low > 0.3: # your thumb was here
		for k in 5:
			pen.draw_circle(Vector2(12 + hash(k * 3 + 1) % 80, 16 + hash(k * 7 + 2) % 60), 2.0 + low * (hash(k) % 5), Color(RED, 0.35 + low * 0.25))
	hud.ink = was_ink
