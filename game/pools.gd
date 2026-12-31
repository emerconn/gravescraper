extends RefCounted
# What the floor remembers of the blood (issue 39). A picture of this floor from above, a dot for every 12 cm: how much blood lies there, and how fresh the
# blood is. The graphics chip paints each drop into the picture (`lands`) and lets the blood run on and dry (`flows`), and paint.gd lays the picture over the
# floor, block by block: the seams fill first, then the hollows, and a pool covers the stones. Nothing here costs the main thread more than a few calls.
# Blood on walls, crates and stairs is still a stain (stains.gd).

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const WIDE := 1024 # dots to the picture, which covers 128 m, as wide as any floor
const DOTS := 8.0 # to a metre
const SHIFT := 32.0 # metres that the picture begins before zero, because floors do, too. The same number stands in paint.gd
const FLOWS := 0.35 # seconds from one step of the running blood to the next
const DRIES := 140.0 # seconds until a pool is dry in the middle. The edges and thin drops are quicker
const RESTS := 240.0 # seconds after the last drop when nothing moves any more
const KEEPS := 900 # stains that are written down, for the day the player comes back to the floor (memory.gd)
const NEAR := 0.5 # metres to a cell of the rough map of wet places that the main thread keeps, for boots. Reading the picture back would take a whole frame
const STAYS_WET := 45.0 # seconds that a boot gets bloody there
const SMEAR := 0.45 # and a body that slides, from one smear to the next
const STEP := 0.42 # metres an enemy goes from one print to the next
const DROP := """
shader_type texture_blit;
render_mode blend_add;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void blit() { // red: how much. green: which one, for the shape. blue: how the drop is turned. alpha: how thin the drop is
	vec2 q = UV * 2.0 - 1.0;
	float turn = MODULATE.b * 6.2831853;
	q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	q.y /= max(MODULATE.a, 0.04);
	float grain = rnd(floor(FRAGCOORD.xy) + MODULATE.g * 97.0);
	float much = MODULATE.r * smoothstep(1.0, 0.2, length(q) * (0.7 + 0.6 * grain));
	COLOR0 = vec4(much, much > 0.015 ? 1.0 : 0.0, 0.0, 1.0);
}
"""
const SPLASH := """
shader_type texture_blit;
render_mode blend_add;
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void blit() { // water: the third channel. red: how much
	vec2 q = UV * 2.0 - 1.0;
	COLOR0 = vec4(0.0, 0.0, MODULATE.r * smoothstep(1.0, 0.1, length(q) * (0.75 + 0.5 * rnd(floor(FRAGCOORD.xy) + MODULATE.g * 97.0))), 1.0);
}
"""
const RUN := """
shader_type texture_blit;
render_mode blend_disabled;
uniform sampler2D was : hint_blit_source0;
uniform vec2 down = vec2(0.0); // which way the floor leans, and how much
uniform float dries = 0.0;
uniform float keeps = 1.0; // 0 wipes the picture
void blit() {
	ivec2 c = ivec2(FRAGCOORD.xy);
	vec4 me = texelFetch(was, c, 0);
	float much = me.r, wet = me.g, comes = 0.0, goes = 0.0, water = me.b, beside = 0.0;
	for (int k = 0; k < 4; k++) {
		ivec2 d = ivec2(k == 0 ? 1 : (k == 1 ? -1 : 0), k == 2 ? 1 : (k == 3 ? -1 : 0));
		vec4 n = texelFetch(was, clamp(c + d, ivec2(0), ivec2(1023)), 0);
		float slope = dot(vec2(d), down);
		goes += me.g * min(max(me.r - 0.55, 0.0), max(me.r - n.r + slope, 0.0));
		float in_ = n.g * min(max(n.r - 0.55, 0.0), max(n.r - me.r - slope, 0.0));
		comes += in_;
		wet = max(wet, in_ > 0.01 ? n.g : 0.0);
		beside += n.b;
	}
	much = clamp(much + 0.2 * (comes - goes), 0.0, 1.0);
	wet = max(wet - dries * (1.0 + 2.0 * (1.0 - much)), 0.0);
	water = max(water + (beside * 0.25 - water) * 0.35 * step(0.2, max(water, beside * 0.25)) - dries * 3.2, 0.0); // spreads, and is dry in half a minute
	much = max(much - water * 0.16, 0.0); // and washes the blood away
	COLOR0 = vec4(vec2(much, wet) * keeps, water * keeps, 1.0);
}
"""

static var drop: ShaderMaterial
static var run: ShaderMaterial
static var splash: ShaderMaterial
static var blank: ImageTexture
static var spare: DrawableTexture2D # is painted along with every picture and never looked at. The engine leaves the second picture of the last `blit_rect_multi` (laid.gd) attached, and then cuts off every stroke at the size of that picture: whatever was painted right after a wall of 256 dots was laid out was gone

var arena: Node3D
var ground: ShaderMaterial # what this floor is made of
var pictures: Array[DrawableTexture2D] = [] # the picture, and the picture before, which the running blood is worked out from
var part := Rect2i() # of the picture that this floor covers
var quiet := INF # seconds since the last drop
var due := 0.0
var fell := [] # every stain: [where, how big, thin, turned, how much]
var wet := {} # cell: [how much, when]
var boots := {} # who, by instance: [how bloody, where the last print is, which foot]
var next := 0
var clock := 0.0
var well := Rect2i() # where the stairs came up: closed with something else than the floor

func _init(from: Node3D) -> void:
	arena = from

# The player is on another floor.
func moves_in() -> void:
	var site: Node = Arena.Mason.site_of(arena.level)
	ground = site.ground if site else null
	pictures.clear()
	fell.clear()
	wet.clear()
	boots.clear()
	quiet = INF
	if not ground:
		return
	if not drop:
		drop = Arena.shaded(DROP)
		run = Arena.shaded(RUN)
		splash = Arena.shaded(SPLASH)
		blank = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
		spare = DrawableTexture2D.new()
		spare.setup(WIDE, WIDE, DrawableTexture2D.DRAWABLE_FORMAT_RGBA8, Color.BLACK)
	for k in 2:
		pictures.append(DrawableTexture2D.new())
		pictures[k].setup(WIDE, WIDE, DrawableTexture2D.DRAWABLE_FORMAT_RGBA8, Color.BLACK)
	var number: int = site.number
	var area: Rect2i = Floors.area(arena.tower_seed, number)
	part = Rect2i(Vector2i((Vector2(area.position) * Arena.CELL + Vector2.ONE * SHIFT) * DOTS), Vector2i(Vector2(area.size) * Arena.CELL * DOTS)).grow(4).intersection(Rect2i(0, 0, WIDE, WIDE))
	well = Arena.stairs_of(number - 1).cells if number > 1 else Rect2i()
	paint(Vector3.ZERO, 0.1, 1.0, 0.0, 0.0) # both shaders are read while the game loads, and not in the first fight
	waters(Vector3.ZERO, 0.1, 0.0)
	flows(0.0)
	ground.set_shader_parameter("blood", pictures[0])
	ground.set_shader_parameter("bled", 1.0)
	recalls(site)

# What the player left on this floor once, dry by now. The floor may still be dressed while the player arrives (`haunt` in memory.gd), so either comes first.
func recalls(site: Node) -> void:
	if site.blood.is_empty() or pictures.is_empty() or arena.level != site.root:
		return
	for old: Array in site.blood:
		paint(Vector3(old[0].x, 0, old[0].y), old[1], old[2], old[3], old[4])
		fell.append(old)
	site.blood.clear()
	flows(DRIES * 1.1)

# Whether that is this floor, and not a crate, the steps or a floor further up.
func is_floor(at: Vector3, normal: Vector3) -> bool:
	if not ground or normal.y < 0.9 or absf(at.y - arena.level.global_position.y) > 0.16:
		return false
	var cell: Vector2i = arena.cell_of(at)
	return arena.map.get(cell, " ") in ".SPT" and not well.has_point(cell)

# Blood lands on the floor. True if the floor took the blood, so nobody else has to.
func lands(at: Vector3, normal: Vector3, size: float, color: Color, thin := 1.0, turned := randf()) -> bool:
	if color.r < 0.18 or color.g > color.r * 0.35 or not is_floor(at, normal): # soot, acid and cracks are stains
		return false
	leaves(at, size, thin, turned, clampf(0.48 + size * 0.2, 0.0, 0.9))
	var reach := ceili(size * 0.35 / NEAR)
	var here := cell_of(at)
	for x in range(here.x - reach, here.x + reach + 1):
		for y in range(here.y - reach, here.y + reach + 1):
			var was: Variant = wet.get(Vector2i(x, y))
			wet[Vector2i(x, y)] = [minf((was[0] if was and clock - was[1] < STAYS_WET else 0.0) + size * 0.7, 1.0), clock]
	return true

static func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / NEAR), floori(at.z / NEAR))

func leaves(at: Vector3, size: float, thin: float, turned: float, much: float) -> void:
	paint(at, size, thin, turned, much)
	arena.bleeds.takes(at, size * size * thin)
	fell.append([Vector2(at.x, at.z), size, thin, turned, much])
	if fell.size() > KEEPS:
		fell.pop_front()
	quiet = 0.0

# --- What boots and crawlers drag along ---

# How a long thin drop has to be turned to lie along that way.
static func along(way: Vector3) -> float:
	return -atan2(way.z, way.x) / TAU

# Something wet is dragged from there on: a limb that crawls, the heap, an enemy without legs. True if this is the floor.
func drags(at: Vector3, way: Vector3, long: float, wide: float, much := 0.5) -> bool:
	if not is_floor(Vector3(at.x, arena.level.global_position.y, at.z), Vector3.UP) or absf(at.y - arena.level.global_position.y) > 0.5:
		return false
	leaves(at, long, clampf(wide / long, 0.1, 1.0), along(way), much)
	return true

# A body that slides over the floor leaves a red trail, whatever makes the body slide (sled.gd, a throw, a blast).
func smears(e: Node3D) -> void:
	var at: Vector3 = e.parts[0].position
	var mine: Array = boots.get_or_add(e.get_instance_id(), [0.0, at, 1.0])
	if mine[1] == Vector3.INF or absf(at.y - arena.level.global_position.y) > 0.45:
		mine[1] = at
	var went: Vector3 = (at - mine[1]) * Vector3(1, 0, 1)
	if went.length() < SMEAR:
		return
	mine[1] = at
	if went.length() < 1.5:
		lands(Vector3(at.x, arena.level.global_position.y, at.z) - went / 2, Vector3.UP, went.length() * 2.6, Arena.BLOOD, 0.45, along(went))

# A boot comes down there. In a fresh pool the boot gets bloody, and the next steps leave prints, fainter and fainter.
func treads(who: Object, at: Vector3, way: Vector3, big := 1.0) -> void:
	var mine: Array = boots.get(who.get_instance_id(), [0.0, Vector3.INF, 1.0])
	var here: Array = wet.get(cell_of(at), [0.0, -INF])
	if here[0] > 0.25 and clock - here[1] < STAYS_WET:
		mine[0] = maxf(mine[0], minf(here[0] + 0.2, 1.0))
	elif mine[0] > 0.12 and is_floor(Vector3(at.x, arena.level.global_position.y, at.z), Vector3.UP):
		leaves(at, 0.36 * big, 0.5, along(way), 0.42 + 0.45 * mine[0])
	mine[0] *= 0.88
	boots[who.get_instance_id()] = mine

# Three enemies in each step. An enemy who has gone far enough since the last print leaves the next one.
func follow_enemies() -> void:
	var all := arena.get_tree().get_nodes_in_group("enemies")
	for k in mini(3, all.size()):
		next += 1
		var e: Node3D = all[next % all.size()]
		if e.parts or e.rising > 0 or e.below > 0 or e.giant or e.kind in ["crow", "leech", "floater", "gargoyle"]:
			continue
		var mine: Array = boots.get_or_add(e.get_instance_id(), [0.0, e.position, 1.0])
		if mine[1] == Vector3.INF:
			mine[1] = e.position
		var went: Vector3 = (e.position - mine[1]) * Vector3(1, 0, 1)
		if went.length() < STEP:
			continue
		var way := went.normalized()
		if e.crawling: # without legs the blood never stops
			if went.length() < 2.0:
				drags(e.position - went / 2, way, went.length() * 1.5, 0.3, 0.42)
		else:
			treads(e, e.position + way.cross(Vector3.UP) * 0.12 * mine[2], way, e.size)
			mine = boots[e.get_instance_id()]
			mine[2] = -mine[2]
		mine[1] = e.position

func paint(at: Vector3, size: float, thin: float, turned: float, much: float) -> void:
	var wide := maxi(ceili(size * 1.25 * DOTS), 3)
	var middle := (Vector2(at.x, at.z) + Vector2.ONE * SHIFT) * DOTS
	var where := Rect2i(Vector2i((middle - Vector2.ONE * wide / 2.0).round()), Vector2i.ONE * wide)
	if part.encloses(where) or not part.has_area():
		pictures[0].blit_rect_multi(where, [blank], [spare], Color(much, randf(), fposmod(turned, 1.0), clampf(thin, 0.05, 1.0)), 0, drop)

# Water from a hose lands there (hose.gd).
func waters(at: Vector3, size: float, much := 0.5) -> void:
	if pictures.is_empty() or much > 0 and not is_floor(at, Vector3.UP):
		return
	var wide := maxi(ceili(size * 1.4 * DOTS), 4)
	var where := Rect2i(Vector2i(((Vector2(at.x, at.z) + Vector2.ONE * SHIFT) * DOTS - Vector2.ONE * wide / 2.0).round()), Vector2i.ONE * wide)
	if part.encloses(where):
		pictures[0].blit_rect_multi(where, [blank], [spare], Color(much, randf(), 0, 1), 0, splash)
		quiet = 0.0

# The blood runs on a little and dries a little.
func flows(delta: float) -> void:
	run.set_shader_parameter("dries", delta / DRIES)
	run.set_shader_parameter("down", Vector2(arena.lean.way.x, arena.lean.way.z) * minf(arena.lean.far / 30.0, 1.0) * 0.5 if arena.lean and arena.lean.far > 1.0 else Vector2.ZERO)
	pictures[1].blit_rect_multi(part, [pictures[0]], [spare], Color.WHITE, 0, run)
	pictures.reverse()
	ground.set_shader_parameter("blood", pictures[0])

func step(delta: float) -> void:
	if pictures.is_empty() or not is_instance_valid(arena.level):
		return
	clock += delta
	follow_enemies()
	quiet += delta
	due += delta
	if due >= FLOWS and quiet < RESTS:
		flows(due)
		due = 0.0
