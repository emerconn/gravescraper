extends Node3D
# Fire that eats what the fire touches (issue 39, step 5). Coffins, pews, desks, pallets, plants, hedges, carpet and boards catch fire, glow in the seams,
# turn black and go block by block (holes.gd), and the fire jumps to whatever stands near. Rain puts the fire out.
# The game that leads says which cell catches (`catches`, `starts`), and from there every game burns the cell in the same way, by the cell's own dice.
# Every fire has fuel for some seconds only and every jump makes the fire weaker, so each fire ends, and no floor waits for a fire.

const Arena := preload("res://game/arena.gd")
const Laid := preload("res://game/laid.gd")
const Wreck := preload("res://game/wreck.gd")
const Shade := preload("res://game/shade.gd")
const FUEL := { # what burns: [the lowest row of blocks that burns, seconds of fuel, how high the flames begin, how tall the flames are]
	coffin = [2, 17.0, 1.1, 2.1], pallet = [0, 15.0, 1.1, 2.0], planter = [3, 9.0, 0.9, 1.6], desk = [0, 17.0, 0.9, 2.0], gurney = [3, 10.0, 0.9, 1.5],
	pew = [0, 16.0, 1.0, 2.1], slot = [1, 14.0, 1.1, 1.8], hedge = [2, 15.0, 3.6, 2.4],
	carpet = [0, 8.0, 0.02, 0.9], boards = [0, 12.0, 0.02, 1.1], rubble = [0, 7.0, 0.05, 1.3]} # rubble: what has fallen apart burns on for some seconds
const MOST := 24 # cells on fire at the same time
const EVER := 70 # and on one floor, all told
const JUMPS := 7 # from the first cell to the last
const STARTS := 2.6 # seconds until a cell can light the next one
const EDGE := 0.35 # share of the time that a block takes from the first glow until the block is gone
const GROWS := 1.3 # the fire is through the whole cell a little before the fuel is gone
const RAIN := 3.0 # seconds that a fire lives in the rain
const PITS := 8 # cells of the floor that fall at most, burnt or blown up
const HURTS := 5 # what the fire does to a player, twice a second
const LAMPS := 3 # for all fires together
const NEAR := 6.0 # metres: fires so close to each other share one lamp
const LEAPS := 0.12 # metres a fire's lamp moves at once, which looks like a flame that flickers
const SMOKES := 6 # columns of smoke (mist.gd)
const EACH := 24 # blocks to a copy
const TONGUES := 36 # copies to a cell, for a hedge. Everything lower has fewer
# Flames are blocks as well: 24 of the blocks rise one behind the other as a tongue that sways, thin at the tip, from yellow to black, and after a second or two the tongue is at another place.
const LOOK := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode unshaded, skip_vertex_transform, shadows_disabled;
uniform float now = 0.0;
uniform vec3 wind = vec3(0.0);
varying vec3 fire;
varying vec3 cube;
varying float coal;
varying float parts;
vec3 rnd(float n) {
	uvec3 k = uvec3(uint(int(n)), uint(int(n)) * 747796405u + 2891336453u, uint(int(n)) ^ 277803737u);
	k = k * 1664525u + 1013904223u;
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	k ^= k >> uvec3(16u);
	k.x += k.y * k.z; k.y += k.z * k.x; k.z += k.x * k.y;
	return vec3(k & uvec3(65535u)) / 65535.0;
}
void vertex() { // one copy is one tongue. The copy: how wide the cell is, how high the flames begin and how tall the flames are. INSTANCE_CUSTOM: when the fire began, when the fire ends, any number, 1 for plastic
	float seed = INSTANCE_CUSTOM.z;
	vec3 a = rnd(seed), b = rnd(seed + 7919.0 + UV.x * 17.0);
	float stays = now / (1.1 + 1.3 * a.y) + a.z, v = fract(stays); // then the tongue licks up at another place
	vec3 c = rnd(seed * 3.0 + mod(floor(stays), 997.0) * 131.0), d = rnd(seed * 5.0 + mod(floor(stays), 991.0) * 71.0);
	float power = smoothstep(0.0, 3.0, now - INSTANCE_CUSTOM.x) * smoothstep(0.0, 4.0, INSTANCE_CUSTOM.y - now);
	float strong = power * smoothstep(0.0, 0.18, v) * smoothstep(1.0, 0.75, v);
	float wide = MODEL_MATRIX[0].x, foot = MODEL_MATRIX[1].y, tall = MODEL_MATRIX[2].z;
	cube = VERTEX;
	coal = 0.0;
	parts = 2.0;
	fire = vec3(0.0);
	if (d.x > 0.25 + power || strong < 0.05) {
		VERTEX = vec3(0.0, 0.0, 10.0); // behind the player
	} else {
		float u = fract(now / (0.6 + 0.45 * a.x) + UV.x * 0.618 + b.x * 0.2); // from the foot of the tongue, 0, to the tip, 1
		float side = floor(c.y * 7.0); // four sides, and three times the top
		vec2 on = (c.xz - 0.5) * wide;
		float start = foot;
		if (side < 4.0 && foot > 0.3) { // up along the sides
			on = side < 1.0 ? vec2(wide * 0.55, on.y) : side < 2.0 ? vec2(-wide * 0.55, on.y) : side < 3.0 ? vec2(on.x, wide * 0.55) : vec2(on.x, -wide * 0.55);
			start = foot * (0.15 + 0.7 * d.y);
		}
		float high = tall * (0.4 + 0.85 * d.z) * (0.3 + 0.7 * strong), up = high * (0.65 * u + 0.35 * u * u);
		float thick = (foot > 0.3 ? 0.17 : 0.13) * (0.45 + 0.55 * strong) * (0.6 + 0.6 * d.y);
		vec2 off = (b.yz - 0.5) * 2.0;
		float middle = 1.0 - clamp(length(off), 0.0, 1.0);
		vec2 sway = vec2(sin(now * 6.1 + seed + up * 3.1), cos(now * 5.3 + seed * 1.7 + up * 2.7)) * 0.13 * u;
		vec3 at = MODEL_MATRIX[3].xyz + vec3(on.x, start + up, on.y) + vec3(off.x, 0.0, off.y) * thick * (1.0 - u * 0.85) * 1.15 + vec3(sway.x, 0.0, sway.y) + wind * u * u * 0.45;
		float size = thick * mix(0.75, 0.2, u) * (0.65 + 0.6 * b.y);
		size *= smoothstep(0.3, 1.4, length(at - CAMERA_POSITION_WORLD)); // right before the player's eyes a block would hide everything
		float heat = 1.0 - u * (0.62 + 0.4 * b.x) + 0.16 * middle - 0.1;
		coal = 1.0 - smoothstep(0.1, 0.8, heat);
		parts = 2.0;
		vec3 hue = mix(vec3(0.6, 0.17, 0.015), vec3(1.0, 0.4, 0.025), smoothstep(0.25, 0.6, heat));
		hue = mix(hue, vec3(1.0, 0.76, 0.34), smoothstep(0.72, 1.0, heat));
		if (INSTANCE_CUSTOM.w > 0.5 && d.y > 0.6) { hue = mix(hue, d.x > 0.5 ? vec3(0.08, 0.9, 0.7) : vec3(0.8, 0.12, 0.9), 0.8); } // plastic and wires
		float turn = b.z * 3.1416 + now * (b.y - 0.5) * 3.0, co = cos(turn), si = sin(turn);
		vec3 box = vec3(VERTEX.x * co - VERTEX.z * si, VERTEX.y * 1.5, VERTEX.x * si + VERTEX.z * co);
		fire = hue * smoothstep(0.08, 0.4, heat) * mix(1.0, 2.3, smoothstep(0.6, 1.0, heat)) * (0.6 + 0.4 * abs(NORMAL.y));
		VERTEX = (VIEW_MATRIX * vec4(at + box * size, 1.0)).xyz;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() {
	float grain = fract(sin(dot(floor((cube + 0.5) * parts * 0.999), vec3(12.9898, 78.233, 37.719)) + parts) * 43758.5453);
	if (grain < coal * 1.3 - 0.45) { discard; } // what burns down is eaten up, in smaller blocks
	ALBEDO = to_light(fire * (1.0 - coal * 0.6 * fract(grain * 7.0)) + vec3(0.02, 0.017, 0.015));
}
"""

var arena: Node3D
var cells := {} # cell: what burns there, {t, secs, from, jumps, what, order, eaten, lit, wet, eats}
var black := {} # cell: [how far the cell has burnt, 0 to 1, where the fire began], for everything that has ever burnt on this floor
var was := [] # what had burnt here before, and what burns at a friend's, until the floor is dressed
var kinds := {} # sign on the map: what stands or lies there on this floor, if the thing burns
var number := -1 # that floor
var clock := 0.0
var turn := 0 # which cell is next
var tick := 0.0
var bite := 0.0
var roar: AudioStreamPlayer3D
var puffs := 0.0
var dirty := false
var flames := MultiMeshInstance3D.new()
var look := ShaderMaterial.new()
var lamps: Array[OmniLight3D] = []
var weighed := {} # cells that enemies would rather walk around

func _ready() -> void:
	name = "blaze"
	flames.multimesh = MultiMesh.new()
	flames.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	flames.multimesh.use_custom_data = true
	flames.multimesh.mesh = Arena.Bits.blocks(EACH)
	flames.multimesh.instance_count = MOST * TONGUES
	flames.multimesh.visible_instance_count = 0
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.material_override = looking()
	look = flames.material_override
	add_child(flames)

static func looking() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var made := Shader.new()
	made.code = LOOK
	mat.shader = made
	return mat

# Drawn once while the game loads (warmup.gd).
static func sample() -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = Arena.Bits.blocks(EACH)
	copies.instance_count = 1
	copies.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3(0.02, 0.01, 0.02)), Vector3.ZERO))
	copies.set_instance_custom_data(0, Color(-9, 99, 5, 0))
	return Arena.drawn(copies, looking())

# The player is on another floor.
func moves_in() -> void:
	arena.hush(roar)
	roar = null
	cells.clear()
	black.clear()
	weighed.clear()
	flames.multimesh.visible_instance_count = 0
	for l in lamps:
		l.queue_free()
	lamps.clear()
	var site: Node = Arena.Mason.site_of(arena.level)
	was = Arena.Memory.unpack(site.note.get("burnt", PackedByteArray())).get("all", []) if site else []

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# --- What burns ---

# What stands or lies there and can burn, or "".
func what(cell: Vector2i) -> String:
	if number != arena.wave: # the floor's number may come a little later than the floor
		number = arena.wave
		var theme: Dictionary = Arena.Floors.theme(arena.tower_seed, maxi(number, 1))
		kinds = {"c": theme.crate, "#": theme.wall, ".": Laid.OF[theme.name][0]}
		for sign_: String in kinds.keys():
			if kinds[sign_] not in FUEL:
				kinds.erase(sign_)
	return kinds.get(arena.map.get(cell, " "), "")

func is_low(cell: Vector2i) -> bool:
	return arena.map.get(cell) == "."

# Where the fire of a cell is, in the world.
func spot(cell: Vector2i) -> Vector3:
	return arena.cell_center(cell.x, cell.y) + Vector3.UP * arena.level.global_position.y

# How far a place is from what burns in that cell.
func gap(cell: Vector2i, at: Vector3) -> float:
	var off := at - spot(cell)
	var high: float = arena.WALL_H if arena.map.get(cell) == "#" else 0.6 if is_low(cell) else arena.CRATE_H
	return Vector3(maxf(absf(off.x) - 1, 0), maxf(maxf(-off.y, off.y - high), 0), maxf(absf(off.z) - 1, 0)).length()

# Something hot is there: an explosion, a burning enemy, a burning arrow. odds: how likely each thing nearby is to catch.
# Nothing burns on the next floor before the player is there.
func heat(at: Vector3, reach: float, odds := 1.0) -> void:
	if arena.over or arena.quiet or not is_instance_valid(arena.level) or arena.upper.get("level") == arena.level or not arena.level.has_meta("dressed") or cells.size() >= MOST:
		return
	var low: Vector2i = arena.cell_of(at - Vector3(reach, 0, reach))
	var high: Vector2i = arena.cell_of(at + Vector3(reach, 0, reach))
	var near := []
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if cell not in cells and cell not in black and what(cell) and gap(cell, at) < reach:
				near.append([gap(cell, at), cell])
	if not near:
		return
	if not leads():
		if randf() < odds:
			arena.coop.net.tell("heat", [arena.wave, at, minf(reach, 8)])
		return
	near.sort()
	for n: Array in near.slice(0, 3):
		if randf() < odds:
			catches(n[1], at, 0)

# A shot meets a torch or a candle on a wall: burning pieces fall down, and whatever stands there may catch.
func knocks(at: Vector3) -> void:
	for l: Light3D in arena.get_tree().get_nodes_in_group("candles"):
		if l.light_color.r > l.light_color.b * 1.6 and l.light_energy > 0.05 and l.global_position.distance_squared_to(at) < 0.6:
			arena.play("torch_sparks", at)
			var falls = arena.burst(at, Color("ffa040"), 24, 0.05)
			falls.shine = 4
			falls.slowest = 0.5
			falls.fastest = 3.0
			falls.life = 1.2
			heat(Vector3(at.x, arena.level.global_position.y + 0.6, at.z), 2.0, 0.6)
			return

# The game that leads lights a cell, and tells the friends.
func catches(cell: Vector2i, at: Vector3, jumps: int) -> bool:
	if cells.size() >= MOST or black.size() >= EVER or drowns(cell) and jumps > 0 or not starts(cell, at, jumps):
		return false
	if arena.coop:
		arena.coop.net.tell("blaze", [arena.wave, cell, at, jumps])
	return true

func starts(cell: Vector2i, at: Vector3, jumps: int, began := 0.0) -> bool:
	var kind := what(cell)
	if not kind or cell in cells or cell in black or cells.size() >= MOST:
		return false
	if not is_low(cell) and cell not in arena.holes.slot and not arena.holes.opens(cell):
		return false
	var fire := {t = began, secs = FUEL[kind][1] * (0.8 + 0.4 * chance(cell, 1)), from = at - spot(cell), jumps = jumps, what = kind, order = PackedInt32Array(), eaten = 0, lit = 0,
		wet = 0.0, eats = arena.map[cell] == "c" or arena.holes.may_fall(cell), place = 0}
	if not is_low(cell):
		arena.holes.cuts(cell, true)
		fire.order = order(cell, fire.from, FUEL[kind][0])
	cells[cell] = fire
	black[cell] = [began / fire.secs, fire.from]
	redraws()
	weigh()
	var near := jumps == 0 and gap(cell, arena.player.position) < 5
	if began == 0 and (cells.size() == 1 or near and Time.get_ticks_msec() - arena.heard.get("wood_flare", -1500) > 1200):
		arena.play("wood_flare", spot(cell) + Vector3.UP * 0.8)
	return true

static func chance(cell: Vector2i, no: int) -> float:
	return float(hash(Vector3i(cell.x, cell.y, no)) & 1023) / 1023.0

# The blocks of a cell in the order that the fire gets to the blocks: away from where the fire began, upwards first. When, in 4096ths of the time, times 1024, and which block.
func order(cell: Vector2i, from: Vector3, lowest: int) -> PackedInt32Array:
	var all := PackedInt32Array()
	var N: Vector3i = arena.holes.N
	from = from.clamp(Vector3(-1, 0, -1), Vector3(1, 4, 1))
	var high := ceili(arena.holes.top(cell) / arena.holes.SIZE)
	for y in range(lowest, high):
		for z in N.z:
			for x in N.x:
				var off := Vector3(x * 0.25 - 0.875, y * 0.25 + 0.125, z * 0.25 - 0.875) - from
				off.y *= 0.45 if off.y > 0 else 1.2
				var rough := float(hash(Vector3i(x + cell.x * 8, y, z + cell.y * 8)) & 255) / 255.0
				all.append(int(clampf(off.length() * 0.2 + rough * 0.3, 0, 0.95) * 4096) << 10 | (x + N.x * (y + N.y * z)))
	all.sort()
	return all

# Rain falls on that cell.
func drowns(cell: Vector2i) -> bool:
	var at := spot(cell) + Vector3.UP
	return arena.city.now.rain > 0.25 and not (arena.shell and arena.shell.is_covered(at)) and not (arena.rig and arena.rig.covers(at))

# --- Every step ---

func step(delta: float) -> void:
	clock += delta
	if was and arena.level.has_meta("dressed"):
		recalls(was)
		was = []
	if not cells:
		if lamps:
			shine(delta)
		return
	look.set_shader_parameter("now", clock)
	look.set_shader_parameter("wind", Vector3(arena.flutter.WAY.x, 0, arena.flutter.WAY.y) * arena.flutter.strong * (1.0 if not arena.shell else 0.2))
	for d: Dictionary in arena.holes.drawn.values():
		d.look.set_shader_parameter("now", clock)
	for cell: Vector2i in cells:
		cells[cell].t += delta
	turn += 1
	burns(cells.keys()[turn % cells.size()])
	if dirty and Shade.beats():
		dirty = false
		arena.holes.shows_soon()
	tick -= delta
	if tick <= 0:
		tick = 0.25
		rains()
		if leads():
			spreads()
		scorches()
	bite -= delta
	puffs -= delta
	if cells:
		breathes()
	shine(delta)

# One cell burns on: the next blocks glow, and the first blocks go.
func burns(cell: Vector2i) -> void:
	var f: Dictionary = cells[cell]
	var p := clampf(f.t / f.secs, 0, 1)
	black[cell][0] = p
	if is_low(cell) and (f.what == "rubble" or not f.order):
		if f.place < 1 and p > 0.12 or f.place < 2 and p > 0.4 or f.place < 3 and p > 0.7: # soot spreads over the floor
			f.place += 1
			arena.splat(spot(cell) + Vector3(chance(cell, 5 + f.place) - 0.5, 0.01, chance(cell, 9 + f.place) - 0.5) * Vector3(1.4, 1, 1.4), Vector3.UP, [1.4, 2.0, 2.3][f.place - 1], Arena.SOOT, 1)
	elif arena.map.get(cell) in ["c", "#"]:
		chars(cell, f, p * GROWS)
	elif arena.map.get(cell) == "." and f.what != "rubble": # fallen apart, and the pieces burn on
		cells[cell] = {t = 2.0, secs = FUEL.rubble[1], from = f.from, jumps = f.jumps, what = "rubble", order = PackedInt32Array(), eaten = 0, lit = 0, wet = f.wet, eats = false, place = 1}
		redraws()
		weigh()
		var embers = arena.burst(spot(cell) + Vector3.UP * 0.5, Color("ffa040"), 40, 0.045)
		embers.shine = 4
		embers.direction = Vector3.UP
		embers.spread = 70
		embers.slowest = 1.0
		embers.fastest = 5.0
		embers.gravity = 0.6
		embers.damping = 1.5
		embers.life = 2.2
		return
	elif not is_low(cell):
		ends(cell)
		return
	if p >= 1:
		ends(cell)

# How far the blocks are, with the fire at `front`. cold: the fire is out, so nothing glows.
func chars(cell: Vector2i, f: Dictionary, front: float, cold := false) -> void:
	var order_: PackedInt32Array = f.order
	var holes = arena.holes
	while f.lit < order_.size() and (order_[f.lit] >> 10) / 4096.0 < front:
		f.lit += 1
	var lost := false
	for k in range(f.eaten, f.lit):
		var far := (front - (order_[k] >> 10) / 4096.0) / EDGE
		var i := order_[k] & 1023
		if far >= 1 and f.eats and not cold:
			f.eaten += 1
			lost = holes.eats(cell, i) or lost
		else:
			holes.singes(cell, i, minf(far, 1.0) * 0.48 + (0.5 if cold else 0.0))
	if not f.has("stone") and front > 0.35: # what the thing stands on doesn't burn, but gets black
		f.stone = true
		for i in 1024:
			if i / 8 % 16 < FUEL[f.what][0]:
				holes.singes(cell, i, 0.5 + 0.1 + 0.25 * chance(cell, i))
	dirty = true
	if lost and randf() < 0.3:
		var sparks = arena.burst(spot(cell) + Vector3(randfn(0, 0.5), arena.holes.top(cell) * randf_range(0.4, 0.9), randfn(0, 0.5)), Color("ffa040"), 9, 0.035)
		sparks.shine = 4
		sparks.gravity = 1.5
		sparks.life = 1.6

# The fuel is gone, or the rain has won.
func ends(cell: Vector2i, wet := false) -> void:
	var f: Dictionary = cells[cell]
	cells.erase(cell)
	if not cells:
		arena.hush(roar)
		roar = null
	redraws()
	weigh()
	var at := spot(cell)
	if arena.map.get(cell) in ["c", "#"] and f.order:
		chars(cell, f, black[cell][0] * GROWS, true)
		arena.holes.shows_soon()
		arena.holes.unsettled[cell] = Vector3.ZERO # what the fire has left may hang from nothing
	if wet:
		if Time.get_ticks_msec() - arena.heard.get("wet_ash", -1500) > 900:
			arena.play("wet_ash", at + Vector3.UP)
		var steam = arena.burst(at + Vector3.UP * 0.8, Color("9aa2a4"), 26, 0.4)
		steam.smoke = true
		steam.direction = Vector3.UP
		steam.spread = 50
		steam.slowest = 0.6
		steam.fastest = 2.6
		steam.gravity = 0.8
		steam.life = 2.2
	elif leads() and arena.map.get(cell) == "." and "." in kinds and not arena.quiet: # a floor of wood gives way
		if Wreck.list(arena).size() < PITS and chance(cell, 3) < 0.2 and not arena.boss_due and not arena.crane and not arena.is_dark() and Wreck.can_tear(arena, cell):
			arena.holes.pit(at)
			if arena.coop:
				arena.coop.net.tell("torn", [arena.wave, at])

func rains() -> void:
	for cell: Vector2i in cells.keys():
		if drowns(cell):
			cells[cell].wet += 0.25
			if cells[cell].wet > RAIN:
				ends(cell, true)

# From each cell to the next: often to a neighbour, sometimes across a way that enemies walk, and further with the wind.
func spreads() -> void:
	var blows := Vector2.ZERO
	if not arena.shell:
		blows = arena.flutter.WAY * arena.flutter.strong
	for cell: Vector2i in cells.keys():
		var f: Dictionary = cells[cell]
		if f.t < STARTS or f.jumps >= JUMPS or f.t > f.secs * 0.9:
			continue
		for x in range(-2, 3):
			for z in range(-2, 3):
				var to := cell + Vector2i(x, z)
				var far := maxi(absi(x), absi(z))
				if randf() > (0.05 if far == 1 else 0.012) * (1 + blows.dot(Vector2(x, z).normalized())) or to == cell or to in black or not what(to) or is_low(to) and randf() > 0.4:
					continue
				if (far == 1 or not arena.ray(spot(cell) + Vector3(x, 0, z).normalized() * 1.05 + Vector3.UP, spot(to) - Vector3(x, 0, z).normalized() * 1.05 + Vector3.UP, Arena.WORLD)):
					catches(to, spot(to) - Vector3(signf(x), -0.4, signf(z)), f.jumps + 1)

# How dark the pieces are of what stood there: black if the thing has burnt.
func dark(cell: Vector2i) -> float:
	return lerpf(1.0, 0.16, clampf(black[cell][0] * 1.6, 0, 1)) if cell in black else 1.0

# Everybody who stands in the fire.
func scorches() -> void:
	var p = arena.player
	var edge := func(cell: Vector2i) -> float: return 0.0 if is_low(cell) else 0.5
	for cell: Vector2i in cells:
		var f: Dictionary = cells[cell]
		if f.t < 1.5:
			continue
		if bite <= 0 and p.health > 0 and not p.last.how and gap(cell, p.position + Vector3.UP * 0.05) <= edge.call(cell) + 0.02:
			bite = 0.5
			p.hurt(HURTS, spot(cell) + Vector3.UP * 0.5)
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.rising > 0 or e.health <= 0 or not arena.is_ours(e) or e.position.y < arena.level.global_position.y - 1:
			continue
		var c: Vector2i = arena.cell_of(e.position)
		for x in range(-1, 2):
			for z in range(-1, 2):
				var cell := c + Vector2i(x, z)
				if cell in cells and cells[cell].t > 1.5 and gap(cell, e.position + Vector3.UP * 0.05) <= edge.call(cell) + 0.02:
					p.smith.light(e, 3.5, maxi(int(e.max_health * (0.035 if not e.boss else 0.002)), 1), 2)

# --- What the player sees and hears ---

func redraws() -> void:
	var copies := flames.multimesh
	var n := 0
	for cell: Vector2i in cells:
		var f: Dictionary = cells[cell]
		var kind: Array = FUEL[f.what]
		for k in 13 if is_low(cell) else TONGUES if kind[2] > 2 else 22:
			copies.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3(1.8, kind[2], kind[3])), spot(cell)))
			copies.set_instance_custom_data(n, Color(clock - f.t, clock - f.t + f.secs, float(hash(cell) & 1023) * 200.0 + k * EACH, float(f.what == "slot")))
			n += 1
	copies.visible_instance_count = n
	if n:
		flames.custom_aabb = AABB(spot(cells.keys()[0]), Vector3.ZERO).grow(90)

# Smoke, embers and the crackling of the fires near the player.
func breathes() -> void:
	if puffs <= 0:
		puffs = 0.16
		var near := by_distance()
		sound_of_fire(near)
		var cell: Vector2i = near[randi() % mini(near.size(), 7)]
		var f: Dictionary = cells[cell]
		var kind: Array = FUEL[f.what]
		var at := spot(cell) + Vector3(randfn(0, 0.45), kind[2] + kind[3] * 0.8, randfn(0, 0.45))
		var smoke = arena.burst(at, Color("1d1a18"), 5, 0.4 if not is_low(cell) else 0.26)
		smoke.smoke = true
		smoke.shine = 0.25
		smoke.direction = Vector3.UP
		smoke.spread = 25
		smoke.slowest = 0.8
		smoke.fastest = 1.8
		smoke.gravity = 0.7
		smoke.life = 2.6
		if randf() < 0.6:
			var embers = arena.burst(at - Vector3.UP * 0.5, Color("ffa848"), 4, 0.028)
			embers.shine = 4
			embers.direction = Vector3.UP
			embers.spread = 40
			embers.slowest = 0.8
			embers.fastest = 3.2
			embers.gravity = 1.6
			embers.life = 2.0

# One fire across the floor. Follow the nearest flame, with the heat of the others behind.
func sound_of_fire(near: Array) -> void:
	var at := spot(near[0]) + Vector3.UP * 0.8
	var ear: Vector3 = arena.player.camera.global_position
	if ear.distance_to(at) > 22:
		arena.hush(roar)
		roar = null
		return
	if not is_instance_valid(roar) or not roar.is_in_group("playing"):
		roar = arena.sounds.play_on("floor_fire", at)
		if not roar:
			return
		roar.volume_db = -30
	var heat_here := 0.0
	for cell: Vector2i in near:
		heat_here += strong(cells[cell]) * (1.0 - smoothstep(4, 21, ear.distance_to(spot(cell))))
	var size := smoothstep(0, 3, sqrt(heat_here))
	# Stop the ray just short of the burning crate or wall.
	var behind: bool = ear.distance_to(at) > 1.6 and not arena.ray(ear, at.move_toward(ear, 1.5), Arena.WORLD).is_empty()
	roar.global_position = roar.global_position.lerp(at, 0.44)
	roar.attenuation_filter_cutoff_hz = 1200 if behind else 8900
	roar.attenuation_filter_db = -23 if behind else -7
	roar.pitch_scale = lerpf(1.09, 0.8, size)
	roar.volume_db = lerpf(roar.volume_db, roar.max_db - 12 * (1 - size) - (6 if behind else 0), 0.48)

func by_distance() -> Array:
	var all := cells.keys()
	var me: Vector3 = arena.player.position
	all.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return spot(a).distance_squared_to(me) < spot(b).distance_squared_to(me))
	return all

# How strong the fire in a cell is, 0 to 1.
func strong(f: Dictionary) -> float:
	return smoothstep(0, 3, f.t) * smoothstep(0, 4, f.secs - f.t) * (1 - f.wet / (RAIN + 1))

# A few lamps for all fires: each lamp stands among the fires nearest to the player, moves with the fire, and flickers.
func shine(delta: float) -> void:
	var groups := [] # [place, how strong]
	var smokes := PackedVector4Array() # of the nearest fires, one column each
	for cell: Vector2i in by_distance():
		var much := strong(cells[cell]) * (0.55 if is_low(cell) else 1.0)
		var at: Vector3 = spot(cell) + Vector3.UP * (FUEL[cells[cell].what][2] + 1.4)
		if smokes.size() < SMOKES:
			smokes.append(Vector4(at.x, at.y, at.z, much))
		var found := false
		for g: Array in groups:
			if g[0].distance_to(at) < NEAR:
				g[0] = g[0].lerp(at, much / (g[1] + much + 0.01))
				g[1] += much
				found = true
				break
		if not found and groups.size() < LAMPS:
			groups.append([at, much])
	smokes.resize(SMOKES)
	arena.mist.material.set_shader_parameter("fires", smokes)
	arena.mist.material.set_shader_parameter("murky", clampf(cells.size() / 14.0, 0, 1))
	while lamps.size() < groups.size():
		var l := OmniLight3D.new()
		l.light_color = Color("ff7a26")
		l.light_energy = 0
		l.omni_range = 10.0
		l.omni_attenuation = 1.1
		l.position = groups[lamps.size()][0]
		add_child(l)
		lamps.append(l)
	for i in lamps.size():
		var l := lamps[i]
		var want := 0.0
		if i < groups.size():
			want = 4.2 * minf(sqrt(groups[i][1]), 2.1)
			var at: Vector3 = groups[i][0] if l.light_energy < 0.1 else l.get_meta("at", l.position).lerp(groups[i][0], 1 - exp(-delta * 2.5))
			l.set_meta("at", at)
			if at.distance_to(l.position) > LEAPS and Shade.beats(): # a lamp that creeps along draws all shadows anew in every frame: four lamps, 5,000 shadows, for as long as anything burned (#58)
				l.position = at
		var flicker := 1 + 0.16 * sin(clock * 11.3 + i * 2) + 0.12 * sin(clock * 23.7 + i * 5) + 0.07 * sin(clock * 47.1)
		l.light_energy = lerpf(l.light_energy, want * flicker, 1 - exp(-delta * 14))
	if not groups and lamps.all(func(l: OmniLight3D) -> bool: return l.light_energy < 0.03):
		for l in lamps:
			l.queue_free()
		lamps.clear()

# Enemies walk around a fire if there is another way, and through the fire if there is none.
func weigh() -> void:
	for cell: Vector2i in weighed:
		if arena.grid.is_in_boundsv(cell):
			arena.grid.set_point_weight_scale(cell, arena.dear.get(cell, 1.0))
	weighed.clear()
	for cell: Vector2i in cells:
		if is_low(cell):
			weighed[cell] = 6.0
		else:
			for x in range(-1, 2):
				for z in range(-1, 2):
					weighed[cell + Vector2i(x, z)] = maxf(weighed.get(cell + Vector2i(x, z), 1.0), 2.2)
	for cell: Vector2i in weighed:
		if arena.grid.is_in_boundsv(cell):
			arena.grid.set_point_weight_scale(cell, maxf(weighed[cell], arena.dear.get(cell, 1.0)))

# --- Friends, and floors the player comes back to ---

# [cell, where the fire began, how many jumps, seconds, or -1 for a cold cell, how far the cell had burnt]
func about(cold := false) -> Array:
	var all := []
	for cell: Vector2i in black:
		var f: Dictionary = cells.get(cell, {}) if not cold else {}
		all.append([cell, black[cell][1], f.get("jumps", 0), f.get("t", -1.0), black[cell][0]])
	return all

func recalls(all: Array) -> void:
	for a: Variant in all.slice(0, EVER):
		if not (a is Array and a.size() == 5 and a[0] is Vector2i and a[1] is Vector3 and a[2] is int and a[3] is float and a[4] is float) or not what(a[0]):
			continue
		if a[3] >= 0:
			starts(a[0], spot(a[0]) + a[1], a[2], a[3])
			continue
		black[a[0]] = [a[4], a[1]]
		if not is_low(a[0]) and (a[0] in arena.holes.slot or arena.holes.opens(a[0])):
			var kind := what(a[0])
			arena.holes.cuts(a[0], true)
			chars(a[0], {order = order(a[0], a[1], FUEL[kind][0]), eaten = 0, lit = 0, eats = false, what = kind}, a[4] * GROWS, true)
			arena.holes.shows_soon()
