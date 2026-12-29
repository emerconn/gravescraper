extends RefCounted
# Light that bounces, and corners that stay dark. A picture of the player's floor from above, a dot for every half metre: how much light the floor and the
# walls around that dot give back, and how much of the sky the dot sees. The graphics chip works the picture out anew in every step, from the plan of the floor
# and the lamps nearby, so a smashed crate, an open door, a hole in the ceiling, a shot and an explosion count at once. paint.gd adds the light to
# everything solid, and takes the sky's light away where no sky is. The engine's own bounced light (SDFGI) looks at the walls again only when the player has walked far.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const WIDE := 256 # dots to the picture, which covers 128 m from 32 m before zero on, like the blood (pools.gd). The same numbers stand in paint.gd
const DOTS := 2.0 # to a metre
const SHIFT := 32.0
const CELLS := 64 # to the plan, a dot for each cell
const MOST := 48 # lamps, the nearest to the player
const NEAR := 24.0 # metres from the player to a lamp. From here on the lamp counts less and less
const FAR := 32.0
const PANES := 0.06 # of a church window's light comes through the window's picture (dressing.gd)
const SHOT := 6.0 # times the light of a shot, or nobody would notice the light: a shot lasts three steps
const GIVES := 0.2 # how much of the light the floor and the walls give back
const GLASS := 0.25 # how much of the sky comes in through the windows
const LOOKS_UP := 22.0 # metres from the eyes to a lamp beside the hole over the stairs: from there on the lamp fades. The hole can be seen from far away
const CORNERS: Array[Vector2] = [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]
const PLANNED := """
uniform sampler2D plan : filter_nearest; // red: a wall. green: something overhead. blue: a floor
vec3 cell(vec2 p) { return texelFetch(plan, clamp(ivec2(p / 4.0), ivec2(0), ivec2(63)), 0).rgb; }
"""
# How much light falls on the floor there, straight from the lamps and the moon, and what of the light the floor gives back.
const LIT := """
shader_type texture_blit;
render_mode blend_disabled;
uniform sampler2D was : hint_blit_source0; // what came from all sides a moment ago
uniform int many = 0;
uniform vec4 lamps[48]; // where, from the picture's corner and over the floor, in metres, and how far each lamp reaches
uniform vec4 hues[48]; // the light, and how the light falls off
uniform vec4 ways[48]; // which way a spotlight shines, and how wide. -2: all around
uniform vec3 moon = vec3(0.0);
uniform vec2 aside = vec2(0.0); // how far to one side the moon's light goes for each metre down
uniform vec3 gives = vec3(0.3);
//PLANNED
bool sees(vec2 a, vec2 b) {
	vec2 d = b - a;
	float n = ceil(max(abs(d.x), abs(d.y)) * 0.5);
	for (float i = 1.0; i < n; i++) {
		if (cell(a + d * i / n).r > 0.5) { return false; }
	}
	return true;
}
void blit() {
	vec2 p = floor(FRAGCOORD.xy) + 0.5;
	vec3 sum = vec3(0.0);
	if (cell(p).r < 0.5) {
		for (int k = 0; k < many; k++) {
			vec3 to = lamps[k].xyz - vec3(p.x * 0.5, 0.0, p.y * 0.5);
			float far = length(to), near = far / lamps[k].w;
			if (near >= 1.0) { continue; }
			float window = 1.0 - near * near * near * near, much = window * window * pow(max(far, 0.3), -hues[k].w) * (0.35 + 0.65 * max(to.y, 0.0) / far);
			if (ways[k].w > -1.5) {
				much *= smoothstep(ways[k].w, mix(ways[k].w, 1.0, 0.3), dot(-to / far, ways[k].xyz));
			}
			if (much > 0.002 && sees(p, lamps[k].xz * 2.0)) { sum += hues[k].rgb * much; }
		}
		vec2 hole = p + aside * 8.0; // where the moon's light came through the ceiling, 4 m up
		if (sees(p, hole)) { sum += moon * (1.0 - cell(hole).g); }
	}
	COLOR0 = vec4((sum + texelFetch(was, ivec2(p), 0).rgb) * gives, 1.0);
}
"""
# What comes to each dot from all sides: from the floor around (the nearer, the more), from the first wall that way, and how much of the sky is there overhead.
const GATHER := """
shader_type texture_blit;
render_mode blend_disabled;
uniform sampler2D lit : hint_blit_source0;
uniform float glass = 1.0;
//PLANNED
void blit() {
	vec2 p = floor(FRAGCOORD.xy) + 0.5;
	vec4 all = vec4(0.0);
	bool inside = cell(p).r > 0.5; // of a wall: the top of the wall, and the edge of the picture's dots beside the wall
	for (int k = 0; k < 16; k++) {
		float turn = (float(k) + 0.5) * 0.39269908, far = 0.0, low = 0.0, up = 0.0;
		vec2 way = vec2(cos(turn), sin(turn));
		vec3 last = inside ? vec3(0.0) : texelFetch(lit, ivec2(p), 0).rgb;
		bool open = true;
		for (int s = 0; s < 22; s++) {
			far += s < 6 ? 1.0 : 2.0;
			vec2 q = p + way * far;
			vec3 there = cell(q);
			if (there.r > 0.5) {
				if (inside && far < 4.5) { continue; }
				open = false;
				break;
			}
			if (there.b < 0.5) { // past the edge there's only the sky
				all.a += (1.0 - up) * glass;
				last = vec3(0.0);
				open = false;
				break;
			}
			float metres = far * 0.5, low_ = 1.0 - 1.3 / sqrt(1.69 + metres * metres), up_ = 1.0 - 2.7 / sqrt(7.29 + metres * metres);
			last = texelFetch(lit, ivec2(q), 0).rgb;
			all.rgb += last * (low_ - low);
			all.a += (1.0 - there.g) * (up_ - up);
			low = low_;
			up = up_;
		}
		all.rgb += last * (1.0 - low);
		all.a += open ? (1.0 - up) * glass : 0.0;
	}
	COLOR0 = all / 16.0;
}
"""

static var fall: ShaderMaterial
static var gather: ShaderMaterial
static var spare: DrawableTexture2D # see pools.gd
static var lit: DrawableTexture2D
static var picture: DrawableTexture2D # always the same: every surface in the game looks at this picture

var arena: Node3D
var lights := [] # every lamp there is
var part := Rect2i() # of the picture that this floor covers
var plan := Image.create_empty(CELLS, CELLS, false, Image.FORMAT_RGB8)
var planned: ImageTexture
var grated := {} # cells with a walkway over the cell
var due := 0.0 # seconds until the plan is looked at again
var there := 0.0 # how much the picture counts: comes up slowly when the player comes to a floor
var walls := PackedInt64Array() # the cells that nobody sees through: a number for each row, a bit for each cell
var looks := {} # cell: the cells that can be seen from there, laid out like the walls
var eyed := [] # the cells around the player's eyes at the last look
var overhead := [] # what the lamps upstairs were last set for
var asked := false # another thread is working out more looks

func _init(from: Node3D) -> void:
	arena = from

static func made(code: String) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = Shader.new()
	out.shader.code = code.replace("//PLANNED", PLANNED)
	return out

static func empty() -> DrawableTexture2D:
	var out := DrawableTexture2D.new()
	out.setup(WIDE, WIDE, DrawableTexture2D.DRAWABLE_FORMAT_RGBAH, Color(0, 0, 0, 1))
	return out

# The player is on another floor.
func moves_in(floor_number: int) -> void:
	if not fall:
		fall = made(LIT)
		gather = made(GATHER)
		spare = empty()
		lit = empty()
		picture = empty()
		RenderingServer.global_shader_parameter_set("bounced", picture)
	there = 0.0
	due = 0.0
	planned = null
	overhead.clear()
	eyed.clear()
	all_shine() # the lamps upstairs were off until now
	looks.clear()
	walls = PackedInt64Array() # a new list, never the old list emptied: another thread may still be reading the old list (looks_from)
	walls.resize(CELLS)
	var area: Rect2i = Floors.area(arena.tower_seed, floor_number)
	part = Rect2i(Vector2i((Vector2(area.position) * Arena.CELL + Vector2.ONE * SHIFT) * DOTS), Vector2i(Vector2(area.size) * Arena.CELL * DOTS)).grow(4).intersection(Rect2i(0, 0, WIDE, WIDE))
	var ground := Color(Floors.theme(arena.tower_seed, floor_number).ground).srgb_to_linear()
	var most := maxf(ground.r, maxf(ground.g, ground.b))
	fall.set_shader_parameter("gives", Vector3(ground.r, ground.g, ground.b).lerp(Vector3.ONE * most, 0.5) / most * GIVES)

func draws_plan() -> void:
	plan.fill(Color.BLACK)
	var rows := PackedInt64Array()
	rows.resize(CELLS)
	var shell: Node3D = arena.shell
	if not planned: # asking the walkways about every cell takes 1.7 ms
		grated = {}
		if arena.rig:
			for at: Vector2i in arena.map:
				if arena.rig.covers(arena.cell_center(at.x, at.y) + arena.rig.global_position + Vector3.UP):
					grated[at] = true
	for at: Vector2i in arena.map:
		var what: String = arena.map[at]
		var spot := at + Vector2i.ONE * CELLS / 4
		if what == " " or not Rect2i(0, 0, CELLS, CELLS).has_point(spot):
			continue
		var wall: bool = what == "#" or (what == "D" and shell and at in shell.doors and shell.doors[at].shut and not shell.doors[at].broken)
		var roof := float(at in shell.covered) if shell else 0.6 * float(at in grated) # light comes through the grating
		plan.set_pixelv(spot, Color(float(wall), roof, 1.0))
		if wall and arena.holes.gone.get(at, PackedByteArray()).count(1) < 8: # a hole right through a wall is eight blocks deep
			rows[spot.y] |= 1 << spot.x
	if planned:
		planned.update(plan)
	else:
		planned = ImageTexture.create_from_image(plan)
		for m: ShaderMaterial in [fall, gather]:
			m.set_shader_parameter("plan", planned)
	gather.set_shader_parameter("glass", GLASS if shell else 1.0)
	for y in range(1, CELLS - 1): # who sees a place beside a wall that is gone sees further now
		var gone := walls[y] & ~rows[y]
		if gone:
			for at: Vector2i in looks.keys():
				if (looks[at][y - 1] | looks[at][y + 1]) & gone or looks[at][y] & (gone << 1 | gone >> 1):
					looks.erase(at)
					eyed.clear()
	walls = rows

# Nobody asks any more what the player's eyes see.
func all_shine() -> void:
	for l: Variant in lights:
		if is_instance_valid(l):
			l.layers = 1
			as_before(l)

# A lamp beside the hole over the stairs again fades as far away as all lamps do.
func as_before(l: Light3D) -> void:
	if l.distance_fade_begin == LOOKS_UP:
		arena.shade(l)

# --- Lamps that light nothing the player can see ---
# The engine reckons with every lamp wherever the lamp reaches, also behind walls: in a church more than half of the lamps are in other rooms, and cost 0.8 ms of each frame. So indoors,
# where no light comes over a wall, a lamp is only drawn if some cell can be seen from the lamp and from the cells around the player's eyes. In doubt a lamp is drawn.
# `layers`, not `visible`, because light that bounces still counts.

static func looks_from(at: Vector2i, solid: PackedInt64Array) -> PackedInt64Array:
	var out := PackedInt64Array()
	out.resize(CELLS)
	for c in 5:
		for k in 120:
			var way := Vector2.from_angle((k + c * 0.2) * TAU / 120.0) * 0.5
			var p := Vector2(at) + Vector2(0.5, 0.5) + CORNERS[c] * 0.45
			while true:
				p += way
				var x := int(p.x)
				var y := int(p.y)
				if p.x < 0.0 or p.y < 0.0 or x >= CELLS or y >= CELLS or solid[y] >> x & 1:
					break
				out[y] |= 1 << x
	return out

func hides(ground: float) -> void:
	var eyes: Camera3D = arena.get_viewport().get_camera_3d()
	var now := []
	if arena.shell and arena.shell.covered and eyes and eyes.global_position.y > ground and eyes.global_position.y < ground + Arena.WALL_H:
		for c in CORNERS:
			now.append(spot_of(eyes.global_position + Vector3(c.x, 0, c.y) * 0.7))
	if now == eyed:
		return
	eyed = now
	var seen := PackedInt64Array()
	seen.resize(CELLS)
	var wanted := {}
	for at: Vector2i in eyed:
		if at in looks:
			for y in CELLS:
				seen[y] |= looks[at][y]
		elif is_free(at):
			wanted[at] = true
	var blind := not eyed.any(func(at: Vector2i) -> bool: return at in looks)
	for l: Variant in lights:
		if not is_instance_valid(l) or l.get_parent() != arena.level:
			continue
		var at := spot_of(l.global_position)
		if eyed and at not in looks and is_free(at):
			wanted[at] = true
		if not blind and at in looks: # a small light without a shadow, or too far away for a shadow, goes through walls
			var stops: bool = l.shadow_enabled and (not l.is_in_group("candles") or l.global_position.distance_to(eyes.global_position) < l.distance_fade_shadow - Arena.CELL)
			l.layers = int(meets(seen, looks[at] if stops else seen, at, l.omni_range if l is OmniLight3D else l.spot_range))
		else:
			l.layers = 1
	if wanted and not asked:
		asked = true
		var some := wanted.keys().slice(0, 6)
		var solid := walls
		Arena.Gore.later(func() -> Array: return some.map(func(at: Vector2i) -> PackedInt64Array: return looks_from(at, solid)), func(all: Array) -> void:
			asked = false
			eyed.clear() # look again
			if solid == walls:
				for i in some.size():
					looks[some[i]] = all[i])

# The floor that hangs over the player: the slab lies between that floor's lamps and everything the player sees, and still each lamp cost as much as a lamp down here (#58: a sixth of a
# cleared floor). Only the lamps beside the hole over the stairs light something that the player sees from down here, and on the way up all lamps do.
func hides_upstairs(ground: float) -> void:
	var eyes: Camera3D = arena.get_viewport().get_camera_3d()
	if not is_instance_valid(arena.next) or not eyes:
		return
	var hole := arena.by_stairs(0, -6) as Vector3
	var climbs := eyes.global_position.y > ground + 2.4 or eyes.global_position.y < ground # or falls past the floor, and sees the lamps at the edge
	var now := [climbs, lights.size(), arena.next.get_instance_id()]
	if now == overhead:
		return
	overhead = now
	for l: Variant in lights:
		if is_instance_valid(l) and l.get_parent() == arena.next:
			var beside: bool = Vector2(l.global_position.x - hole.x, l.global_position.z - hole.z).length() < (l.omni_range if l is OmniLight3D else l.spot_range) * (1.0 if l.is_in_group("candles") else 0.75) # at the end of the reach a big lamp lights next to nothing and costs as much as any other
			l.layers = int(climbs or beside)
			if climbs:
				as_before(l)
			elif beside: # fades softly with the distance. Switched on from 13 m on, the light popped on before the player's eyes
				l.distance_fade_begin = minf(l.distance_fade_begin, LOOKS_UP)

func meets(a: PackedInt64Array, b: PackedInt64Array, at: Vector2i, reach: float) -> bool:
	var far := ceili(reach / Arena.CELL)
	for y in range(maxi(at.y - far, 0), mini(at.y + far + 1, CELLS)):
		if (a[y] & b[y]) >> maxi(at.x - far, 0) & (1 << 2 * far + 1) - 1:
			return true
	return false

func spot_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL)) + Vector2i.ONE * CELLS / 4

func is_free(at: Vector2i) -> bool:
	return Rect2i(0, 0, CELLS, CELLS).has_point(at) and not walls[at.y] >> at.x & 1

func shines() -> void:
	var ground: float = arena.floor_y(maxi(arena.wave, 1))
	var corner := Vector3(-SHIFT, ground, -SHIFT)
	var me: Vector3 = arena.player.position
	var near := []
	for l: Variant in lights:
		if not is_instance_valid(l) or l.light_energy < 0.02 or l.light_cull_mask != 0xFFFFFFFF or not l.is_visible_in_tree():
			continue
		var at: Vector3 = l.global_position
		var far := Vector2(at.x - me.x, at.z - me.z).length()
		if far < FAR and at.y > ground - 1 and at.y < ground + Arena.FLOOR_H + 1:
			near.append([far, l, at])
	if near.size() > MOST:
		near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		near.resize(MOST)
	var lamps := PackedVector4Array()
	var hues := PackedVector4Array()
	var ways := PackedVector4Array()
	for n: Array in near:
		var l: Light3D = n[1]
		var at: Vector3 = n[2] - corner
		var c := l.light_color.srgb_to_linear() * l.light_energy * smoothstep(FAR, NEAR, n[0]) * (PANES if l.light_projector else SHOT if l.is_in_group("bare") and l != arena.player.glimmer else 1.0)
		var round_ := l is OmniLight3D
		lamps.append(Vector4(at.x, maxf(at.y, 0.2), at.z, l.omni_range if round_ else l.spot_range))
		hues.append(Vector4(c.r, c.g, c.b, l.omni_attenuation if round_ else l.spot_attenuation))
		var way := Vector3.ZERO if round_ else -l.global_basis.z.normalized()
		ways.append(Vector4(way.x, way.y, way.z, -2.0 if round_ else cos(deg_to_rad(l.spot_angle))))
	fall.set_shader_parameter("many", lamps.size())
	for all: PackedVector4Array in [lamps, hues, ways]:
		all.resize(MOST)
	fall.set_shader_parameter("lamps", lamps)
	fall.set_shader_parameter("hues", hues)
	fall.set_shader_parameter("ways", ways)
	var up: Vector3 = arena.moonlight.global_basis.z
	var light: Color = arena.moonlight.light_color.srgb_to_linear() * arena.moonlight.light_energy * maxf(up.y, 0) if up.y > 0.1 else Color.BLACK
	fall.set_shader_parameter("moon", Vector3(light.r, light.g, light.b))
	fall.set_shader_parameter("aside", Vector2(up.x, up.z) / maxf(up.y, 0.1))

func step(delta: float) -> void:
	if not picture or not is_instance_valid(arena.level):
		return
	due -= delta
	if due <= 0:
		due = 0.3
		lights = lights.filter(is_instance_valid)
		draws_plan()
	hides(arena.floor_y(maxi(arena.wave, 1)))
	hides_upstairs(arena.floor_y(maxi(arena.wave, 1)))
	shines()
	lit.blit_rect_multi(part, [picture], [spare], Color.WHITE, 0, fall)
	picture.blit_rect_multi(part, [lit], [spare], Color.WHITE, 0, gather)
	there = move_toward(there, float(not arena.city.is_below() and arena.wave > 0), delta * 2)
	RenderingServer.global_shader_parameter_set("bounce_at", Vector4(0, arena.floor_y(maxi(arena.wave, 1)), 0, there))
