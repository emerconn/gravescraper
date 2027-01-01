extends Node3D
# What makes a floor the inside of a building: a ceiling that comes down panel by panel, windows all around that shatter, doors
# the player pushes open and zombies smash, and lamps that flicker. One shell hangs on each inside floor ("shell"), and arena.shell is
# the shell the player is in, or null. Throwing zombies off the tower must always stay easy, so anything that flies goes through the glass.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Disco := preload("res://game/disco.gd")
const THICK := 0.25 # of the ceiling, which lies on the walls
const SILL := Arena.PARAPET_H
const HEAD := 3.5 # the top of the windows. Windows and doors end at whole blocks (holes.gd), or a strip as thin as paper would stay in the air
const BAY := 4.0 # about how wide each is
const DOOR := Vector3(1.9, 3.0, 0.12) # high enough for the iron coffin
const SOLID_ROUND := [[Vector3(0, 0.5, 0), Vector3(2, 1, 2)], [Vector3(0, 3.5, 0), Vector3(2, 1, 2)], [Vector3(-0.75, 2, 0), Vector3(0.5, 2, 2)], [Vector3(0.75, 2, 0), Vector3(0.5, 2, 2)]] # the wall around a window right through the wall
const HALO := 0.42 # how bright the light of church glass is on the stone around the glass
const RUNS := 0.8 # share of the full speed of a sprint from which on the player goes through church glass
const VEILED := 2 # doorways of a floor with cloth instead of a door
const LOWER := [0, 3] # which of the five pieces of a leaf are low down
const HANGS := 0.21 # how far a leaf on one hinge leans, in radians
const SAGS := 0.4 # share of that after which a hinge tears, and a leaf hangs crooked
const HOLDS := 1.3 # how much a door stands: a walker's strength for so many seconds
const WARNS := 1.25 # seconds of dust before a zombie comes through the ceiling
const LIT := 3.1 # how bright a lamp is
const FLIES := 3.2 # seconds the roof is in the air when a KABOOM tears the roof off
const GLASS := """
shader_type spatial;
#include "res://game/light.gdshaderinc"
render_mode cull_disabled, shadows_disabled;
uniform sampler2D pictures : filter_nearest; // the church windows beside each other, 32 blocks each (stained.gd)
uniform float church = 0.0;
varying vec2 on; // metres from the middle of the pane
varying flat int pane;
void vertex() {
	on = VERTEX.xy * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	pane = INSTANCE_ID / 7;
}
void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	vec3 glass = COLOR.rgb;
	float thick = COLOR.a, glows = step(0.5, COLOR.a) * 0.25;
	if (church > 0.5) { // narrow windows beside each other, each with a picture, and small dark panes over the arches
		vec2 b = floor(on * 32.0) + vec2(512.0, 36.0);
		float which = mod(floor(b.x / 32.0) * 5.0 + float(pane) * 3.0, 8.0);
		vec2 c = vec2(mod(b.x, 32.0), 67.0 - b.y);
		vec4 lies = texelFetch(pictures, ivec2(int(which) * 32 + int(c.x), clamp(int(c.y), 0, 63)), 0);
		float wide = c.y > 25.0 ? 15.0 : sqrt(max(900.0 - (26.0 - c.y) * (26.0 - c.y), 0.0)) - 15.0;
		bool inside = abs(c.x - 15.5) < wide && c.y >= 0.0 && c.y < 64.0;
		float net = step(min(mod(b.x + b.y, 8.0), mod(b.x - b.y, 8.0)), 0.9);
		glass = inside ? lies.rgb : mix(vec3(0.1, 0.13, 0.3), vec3(0.03), net);
		bool lead = max(glass.r, max(glass.g, glass.b)) < 0.075;
		thick = lead ? 0.97 : 0.74;
		glows = lead ? 0.0 : 0.62;
	}
	ALBEDO = glass * 0.5;
	EMISSION = glass * (0.03 + edge * 0.12) + glass * glows;
	ROUGHNESS = 0.06;
	METALLIC = 0.4;
	ALPHA = min(thick + edge * 0.3, church > 0.5 ? 0.97 : 0.85);
	ALBEDO = to_light(ALBEDO);
	EMISSION = to_light(EMISSION);
}
"""

static var glass := {} # whether for a church: the look of all panes
static var leaves := {} # theme: the mesh of half a door
static var broken_leaves := {} # and what that breaks into,
static var torn_leaves := {} # and what of a leaf hangs on when the lower pieces are gone

var arena: Node3D
var look: Dictionary
var number := 0
var plan := {}
var covered := {} # cell: true while the cell's panel is up there
var shapes := {} # cell: the panel's collision
var worn := {} # cell: how much the panel has been shot
var roof := StaticBody3D.new()
var panes: Array[Dictionary] = [] # {at: the middle, out: which way is outside, wide, broken, i: which copy, bars: the pane's boxes}
var sheets := MultiMeshInstance3D.new()
var doors := {} # cell: {node, body, leaves, along: which way the door leads, angle, speed, strain, shut, goal, broken}
var saints := {} # cell of a church wall with a window right through the wall: {out: from one side to the other, kind: which picture, broken, glass: the pane's box, lights}
var veils := {} # cell of a doorway with strips of cloth instead of a door: {out: the way through, torn}. The player, bullets and enemies go through, but no enemy sees through
var frames := {} # cell: the boxes of the door frame or the window frame there, because a frame breaks cell by cell (holes.gd)
var lamps := [] # {light, on, off, cell, mood, t}
var halo: OmniLight3D # the light of the glass that the player stands close to
var disco: Disco # the mirror balls of a nightclub, or null
var loose := Vector2i.MAX # the panel that a zombie is about to come through
var loosens := 0.0 # and seconds until the panel is ready
var torn := [] # panels in the air: [where, speed, spin, how long]
var flying: MultiMeshInstance3D
var dry: MultiMeshInstance3D # what keeps the rain off, a plate for each cell with a ceiling

static func glass_look(church := false) -> ShaderMaterial:
	if church not in glass:
		var m := Arena.shaded(GLASS)
		glass[church] = m
		if church:
			m.set_shader_parameter("church", 1.0)
			m.set_shader_parameter("pictures", Arena.Dressing.Stained.beside())
	return glass[church]

func setup(from: Node3D, floor_number: int, of: Dictionary, b: Arena.Mason.Site) -> void:
	arena = from
	number = floor_number
	look = of
	name = "shell"
	plan = Floors.generate(arena.tower_seed, number)
	covered = Floors.covered(arena.tower_seed, number).duplicate()
	roof.collision_layer = Arena.ROOF
	add_child(roof)
	for at: Vector2i in covered:
		if b.tired(): await b.go
		var shape := Arena.box_shape(Vector3(Arena.CELL, THICK, Arena.CELL), arena.cell_center(at.x, at.y) + Vector3.UP * (Arena.WALL_H + THICK / 2))
		roof.add_child(shape)
		shapes[at] = shape
	for at: Vector2i in Floors.shuffled(plan.keys().filter(func(c: Vector2i) -> bool: return plan[c] == "D"), "%d/%d/veils" % [arena.tower_seed, number]) if look.wall in Arena.Flutter.VEILS else []:
		var way := Vector2i.RIGHT if plan.get(at + Vector2i.UP, " ") == "#" else Vector2i.DOWN
		if veils.size() < VEILED and range(-2, 3).all(func(k: int) -> bool: return k == 0 or plan.get(at + way * k, " ") == "."):
			veils[at] = {out = Vector3(way.x, 0, way.y), torn = false}
	dry = arena.city.Rain.roof(shapes.keys(), Arena.WALL_H + THICK / 2)
	add_child(dry)
	for at: Vector2i in plan:
		if plan[at] == "D":
			if b.tired(): await b.go
			hang(at)
		elif look.wall == "arch" and plan[at] == "#" and hash([arena.tower_seed, number, at, "saint"]) % 100 < 85:
			for way: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var side := Vector2i(way.y, way.x)
				if plan.get(at + way) == "." and plan.get(at - way) == "." and plan.get(at + side) == "#" and plan.get(at - side) == "#":
					saints[at] = {out = Vector3(way.x, 0, way.y), kind = hash([arena.tower_seed, at, "picture"]) % Arena.Dressing.Stained.PICTURES.size(), broken = false, glass = [], lights = []}

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(sheets) and not sheets.get_parent(): # the shell never got the windows
		sheets.free()

# The rain comes in there from now on.
func leaks(at: Vector2i) -> void:
	dry.multimesh.set_instance_transform(shapes.keys().find(at), Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

func is_covered(p: Vector3) -> bool:
	return Arena.cell_at(p) in covered

func top() -> float:
	return global_position.y + Arena.WALL_H

# --- Windows ---

# The wall above a parapet: posts, a lintel, and glass between the posts. r: where the parapet is, axis: which way the parapet runs.
func add_windows(root: Node3D, r: Rect2, axis: int, out: Vector2i, rng: RandomNumberGenerator, b: Arena.Mason.Site) -> void:
	var rock: Material = Arena.Builder.rock_of(look)
	var c := r.get_center()
	var long: float = r.size[axis]
	var bays := maxi(roundi(long / BAY), 1)
	var wide := long / bays
	var high := Arena.WALL_H + THICK
	c -= Vector2(out) * (Arena.PARAPET_W - 0.5) / 2 # flush with the inside of the parapet, so that a frame is two whole blocks deep
	var spot := func(along: float, y: float) -> Vector3: return Vector3(c.x + (along if axis == 0 else 0.0), y, c.y + (along if axis == 1 else 0.0))
	var size := func(along: float, y: float, across: float) -> Vector3: return Vector3(along, y, across) if axis == 0 else Vector3(across, y, along)
	frame(spot.call(0.0, (HEAD + high) / 2), size.call(long, high - HEAD, 0.5), rock)
	for i in bays + 1:
		var along := clampf(i * wide - long / 2, 0.2 - long / 2, long / 2 - 0.2)
		frame(spot.call(along, (SILL + HEAD) / 2), size.call(0.4, HEAD - SILL, 0.5), rock)
	for i in bays:
		if b.tired(): await b.go
		var middle: Vector3 = spot.call((i + 0.5) * wide - long / 2, (SILL + HEAD) / 2)
		var bars := []
		if rng.randf() < 0.14 and look.wall != "bowels": # boarded up
			for k in 4:
				bars.append([Transform3D(Basis(Vector3(out.x, 0, out.y), rng.randf_range(-0.12, 0.12)), middle + Vector3.UP * (0.85 - k * 0.55)), size.call(wide - 0.3, 0.42, 0.07), arena.planks])
		else:
			for k: float in [-0.5, 0.0, 0.5]:
				bars.append([Transform3D(Basis(), middle + (Vector3(1, 0, 0) if axis == 0 else Vector3(0, 0, 1)) * (wide - 0.4) * k * 0.98), size.call(0.07, HEAD - SILL, 0.09), arena.slate])
			bars.append([Transform3D(Basis(), middle + Vector3.UP * 0.45), size.call(wide - 0.4, 0.07, 0.09), arena.slate])
		Arena.batch(root, bars)
		panes.append({at = middle, out = Vector3(out.x, 0, out.y), wide = wide - 0.4, broken = false, bars = bars, color = tint(rng)})

# A box of a frame, cut where a cell ends.
func frame(middle: Vector3, size: Vector3, mat: Material) -> void:
	var from := middle - size / 2
	var to := middle + size / 2
	for x in range(floori(from.x / Arena.CELL + 0.01), ceili(to.x / Arena.CELL - 0.01)):
		for z in range(floori(from.z / Arena.CELL + 0.01), ceili(to.z / Arena.CELL - 0.01)):
			var low := from.max(Vector3(x * Arena.CELL, from.y, z * Arena.CELL))
			var high := to.min(Vector3((x + 1) * Arena.CELL, to.y, (z + 1) * Arena.CELL))
			frames.get_or_add(Vector2i(x, z), []).append([Transform3D(Basis(), (low + high) / 2), high - low, mat])

# All frames at once. Each cell has a separate body, because the first hit gives the cell other shapes.
func put_frames(root: Node3D, b: Arena.Mason.Site) -> void:
	var all := []
	var bodies := {}
	for cell: Vector2i in frames:
		if b.tired(): await b.go
		all.append_array(frames[cell])
		bodies[cell] = Arena.hard(root, frames[cell].filter(is_thick).map(func(f: Array) -> Array: return [f[0].origin, f[1]]))
	for cell: Vector2i in saints:
		var turned: bool = saints[cell].out.x != 0 # the wall runs along z
		bodies[cell] = Arena.hard(root, SOLID_ROUND.map(func(s: Array) -> Array: return [arena.cell_center(cell.x, cell.y) + (Vector3(0, s[0].y, s[0].x) if turned else s[0]), Vector3(s[1].z, s[1].y, s[1].x) if turned else s[1]]))
		if not saints[cell].broken: # whole glass holds everybody who walks. Whatever flies goes through (pierce), and a player who runs (runs_through)
			saints[cell].holds = Arena.hard(root, [[arena.cell_center(cell.x, cell.y) + Vector3.UP * 2.0, Vector3(0.08, 2, 1) if turned else Vector3(1, 2, 0.08)]])
			saints[cell].holds.collision_layer = Arena.FENCE
	root.set_meta("saints", saints)
	root.set_meta("frames", frames)
	root.set_meta("frame_bodies", bodies)
	await arena.builder.batch_slowly(root, all, b)

# The trim of a door is only for show, or the way through the door would be narrower.
static func is_thick(box: Array) -> bool:
	return box[1][box[1].min_axis_index()] > 0.18

# The frame in that cell came down (holes.gd). The door goes along, and so do the panes beside and the splinters that hung from above.
func loses(cell: Vector2i, way: Vector3) -> void:
	if cell in saints:
		break_saint(cell, way, false)
		saints[cell].bare = true
		teeth_go(cell, func(_at: Vector3) -> bool: return true, way)
		return
	if arena.bowels:
		arena.bowels.tears_out(cell)
	if cell in veils:
		tears_veil(cell, way)
	elif cell in doors and way:
		break_door(cell, way, false)
	elif cell in doors: # the frame came down long ago, on a floor the player comes back to: half a leaf still hung in the air there, without a frame (the user, 2026-12-31)
		var d: Dictionary = doors[cell]
		d.merge({broken = true, shut = false, hangs = -1}, true)
		d.shape.set_deferred("disabled", true)
		for leaf: MeshInstance3D in d.leaves:
			leaf.hide()
	for p in panes:
		var side: Vector3 = p.out.cross(Vector3.UP) * (p.wide / 2 + 0.1) # as far as the posts on both sides
		if not [-1, 0, 1].any(func(k: int) -> bool: return cell_at(p.at + side * k) == cell):
			continue
		if not p.broken and way:
			break_pane(p.i, way, false)
		for k in range(p.i * 7 + 1, p.i * 7 + 7):
			var at := sheets.multimesh.get_instance_transform(k)
			if at.origin.y > p.at.y and cell_at(at.origin) == cell:
				sheets.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), p.at))

static func cell_at(at: Vector3) -> Vector2i:
	return Arena.cell_at(at)

func tint(rng: RandomNumberGenerator) -> Color:
	if look.wall == "arch": # stained
		return Color(["b02a1a", "1a4ab0", "b0841a", "1a8a4a", "6a2ab0"][rng.randi() % 5], 0.55)
	if look.wall == "neon":
		return Color("402a60", 0.5)
	if look.wall == "bowels": # skin
		return Color("a5714e", 0.62)
	return Color("9fd0d8", 0.12)

# All the panes at once. Behind each pane are six splinters that stay in the frame when the pane breaks.
func glaze() -> void:
	var copies := Arena.many_of(Arena.box_mesh(Vector3.ONE), panes.size() * 7, "colors")
	for i in panes.size():
		var p := panes[i]
		p.i = i
		copies.set_instance_transform(i * 7, Transform3D(Basis.looking_at(p.out).scaled_local(Vector3(p.wide, HEAD - SILL, 0.03)), p.at))
		for k in 7:
			copies.set_instance_color(i * 7 + k, p.color if k == 0 else Color(p.color.lightened(0.3), 0.6))
			if k:
				copies.set_instance_transform(i * 7 + k, Transform3D(Basis.from_scale(Vector3.ZERO), p.at))
	sheets.multimesh = copies
	sheets.material_override = glass_look(look.wall == "arch")
	sheets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheets)

# Something goes from here to there: a shot, or a zombie. Breaks the windows in between.
func pierce(from: Vector3, to: Vector3) -> bool:
	var a := to_local(from)
	var b := to_local(to)
	if disco:
		disco.pierced(a, b)
	if arena.bowels and arena.shell == self:
		arena.bowels.pierced(a, b)
	for cell: Vector2i in saints:
		if crosses(cell, a, b):
			break_saint(cell, (b - a).normalized())
	for cell: Vector2i in veils: # the strips fly aside, and fibres fly off
		var through: Variant = parts(cell, a, b)
		if through is Vector3:
			arena.flutter.drapes.kicks(cell, through, b - a)
			arena.burst(to_global(through), Color(Arena.Flutter.VEILS[look.wall][0][2]), 6, 0.035)
	if arena.is_roof(to) and arena.is_roof(from):
		return false
	for p in panes:
		if p.broken:
			continue
		var before: float = (a - p.at).dot(p.out)
		var after: float = (b - p.at).dot(p.out)
		if before * after > 0 or before == after:
			continue
		var at := a.lerp(b, before / (before - after))
		if absf(at.y - p.at.y) < (HEAD - SILL) / 2 + 0.3 and absf((at - p.at).dot(p.out.cross(Vector3.UP))) < p.wide / 2 + 0.3:
			break_pane(p.i, (b - a).normalized())
			return true
	return false

# Something flies up through the ceiling, or down, and takes the panel along.
func burst_through(from: Vector3, to: Vector3) -> void:
	if (from.y - top()) * (to.y - top()) < 0:
		var at := from.lerp(to, (top() - from.y) / (to.y - from.y))
		if is_covered(at):
			drop(arena.cell_of(at), Vector3.UP * signf(to.y - from.y))

func break_pane(i: int, way: Vector3, told := true) -> void:
	var p := panes[i]
	if p.broken:
		return
	p.broken = true
	arena.hud.broke()
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "pane", Vector2i(i, 0), way])
	arena.only_here(smash_pane.bind(p, way))

# Whether whole church glass is between two places on this floor.
func crosses(cell: Vector2i, a: Vector3, b: Vector3) -> bool:
	var s: Dictionary = saints[cell]
	if s.broken:
		return false
	var pane: Vector3 = arena.cell_center(cell.x, cell.y) + Vector3.UP * 2.0
	var here: float = (a - pane).dot(s.out)
	var there: float = (b - pane).dot(s.out)
	if here * there > 0 or here == there:
		return false
	var at := a.lerp(b, here / (here - there)) - pane
	return absf(at.y) < 1.05 and absf(at.dot(s.out.cross(Vector3.UP))) < 0.55

# Where something goes through the cloth in that doorway, or null.
func parts(cell: Vector2i, a: Vector3, b: Vector3) -> Variant:
	var at: Vector3 = arena.cell_center(cell.x, cell.y)
	var here: float = (a - at).dot(veils[cell].out)
	var there: float = (b - at).dot(veils[cell].out)
	if veils[cell].torn or here * there > 0 or here == there:
		return null
	var through := a.lerp(b, here / (here - there))
	return through if through.y < DOOR.y and absf((through - at).dot(veils[cell].out.cross(Vector3.UP))) < DOOR.x / 2 else null

# The cloth comes down: an explosion, or the frame has gone.
func tears_veil(cell: Vector2i, way: Vector3, told := false) -> void:
	if veils[cell].torn or arena.holes.waits(tears_veil.bind(cell, way, told)): # while the floor is being dressed the strips are only about to hang there
		return
	veils[cell].torn = true
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "door", cell, way])
	for m: MultiMeshInstance3D in arena.clings.hung():
		arena.clings.unhook(m, cell, func(_b: Array) -> bool: return true, way)

# Nobody sees through the pictures until the glass is broken, nor through cloth.
func hides(from: Vector3, to: Vector3) -> bool:
	var a := to_local(from)
	var b := to_local(to)
	return saints.keys().any(func(cell: Vector2i) -> bool: return crosses(cell, a, b)) or veils.keys().any(func(cell: Vector2i) -> bool: return parts(cell, a, b) != null)

# The picture in the middle of a church wall. From now on the player sees, shoots and climbs through there, and so do the enemies.
func break_saint(cell: Vector2i, way: Vector3, told := true) -> void:
	var s: Dictionary = saints[cell]
	if s.broken:
		return
	s.broken = true
	lets_through(s)
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "saint", cell, way])
	if s.glass:
		Arena.Holes.hides(s.glass)
	for l: Variant in s.lights:
		if is_instance_valid(l):
			l.queue_free() # no picture, no colours on the floor
	if arena.shell == self:
		arena.holes.looks_through(cell)
	if way:
		arena.only_here(shatters.bind(cell, way))

func lets_through(s: Dictionary) -> void:
	var holds: Variant = s.get("holds")
	if is_instance_valid(holds):
		holds.collision_layer = 0
		holds.queue_free()

# A blade or an axe goes round in front of the player, and the glass that the blade meets breaks. ahead: level, looks: the way the player looks. Returns whether there was any.
func struck(from: Vector3, ahead: Vector3, looks: Vector3, reach: float) -> bool:
	var met := false
	for p: Dictionary in panes:
		var off := to_global(p.at) - from
		var far := off.dot(p.out) # panes are wide, so what counts is about where the player would hit a pane, not where the pane's middle is
		if p.broken or far < 0 or far > reach or ahead.dot(p.out) < 0.5 or absf(off.y) > 1.8:
			continue
		var meets := ahead * far / ahead.dot(p.out)
		if absf((meets - off).dot(p.out.cross(Vector3.UP))) < p.wide / 2 and arena.ray(from, from + meets * 0.93, Arena.WORLD).is_empty():
			break_pane(p.i, ahead)
			met = true
	for cell: Vector2i in saints:
		for way: Vector3 in [ahead, looks]:
			var hit: Dictionary = arena.ray(from, from + way * reach, Arena.WORLD)
			if crosses(cell, to_local(from), to_local(hit.position if hit else from + way * reach)):
				break_saint(cell, ahead)
				met = true
	return met

# The player runs at whole glass on the way through a wall (the user, 2026-12-31: only a player with some speed breaks the glass, never a player who walks, nor one who has only just begun to run).
func runs_through(me: CharacterBody3D, delta: float) -> void:
	var flat := me.velocity * Vector3(1, 0, 1)
	var full: float = me.SPEED * me.SPRINT * me.weapon().stats.get("run", 1.0)
	if saints.is_empty() or flat.length() < full * (RUNS if me.sprinting else 1.15): # faster than any run: a dodge, or the player is thrown
		return
	var from := to_local(me.position + Vector3.UP)
	for cell: Vector2i in saints:
		if crosses(cell, from, from + flat.normalized() * (0.55 + flat.length() * delta)):
			break_saint(cell, flat.normalized())
			me.velocity *= Vector3(0.7, 1, 0.7)
			me.neck.speed += Vector3(-2.4, randf_range(-0.6, 0.6), randf_range(-1.2, 1.2))
			me.arms.speed += Vector3(0, 0.6, 1.4)
			me.rattle(0.8)

# Glass that glows lights the stone around the glass. In the opening the player's own body stands before every lamp of the room, and all went black there (the user, 2026-12-31). One lamp is
# enough, at the glass that the player is close to.
func glows_near(eyes: Vector3) -> void:
	var here := to_local(eyes)
	var nearest := {}
	var least := 2.6
	for cell: Vector2i in saints:
		var far: float = here.distance_to(arena.cell_center(cell.x, cell.y) + Vector3.UP * 2.0)
		if far < least and not saints[cell].broken:
			least = far
			nearest = {at = arena.cell_center(cell.x, cell.y) + Vector3.UP * 2.0, out = saints[cell].out}
	if not halo:
		if not nearest:
			return
		halo = Arena.lamp_of(Color("ffd9ac"), 2.4, 0.0)
		halo.light_specular = 0.0
		add_child(halo)
	halo.light_energy = move_toward(halo.light_energy, HALO * smoothstep(2.6, 1.3, least), 0.06)
	halo.visible = halo.light_energy > 0.01
	if nearest:
		halo.position = nearest.at + nearest.out * 0.6 * signf((here - nearest.at).dot(nearest.out)) + Vector3.UP * 0.2

# In the colours of the glass.
func shatters(cell: Vector2i, way: Vector3) -> void:
	var s: Dictionary = saints[cell]
	var middle: Vector3 = arena.cell_center(cell.x, cell.y) + Vector3.UP * 2.0
	var side: Vector3 = s.out.cross(Vector3.UP)
	var colours: Array = Arena.Dressing.Stained.GLASS.values()
	for k in 9:
		var from := to_global(middle + side * randf_range(-0.35, 0.35) + Vector3.UP * (k - 4) * 0.2)
		var b = arena.burst(from, Color(colours.pick_random()).lightened(0.15), 14 if k % 3 else 8, 0.05 if k % 3 else 0.11)
		b.direction = way + Vector3.UP * 0.2
		b.spread = 48
		b.slowest = 1.5
		b.fastest = 8.5
		b.life = 1.4
		b.smallest = 0.3
	puts_teeth(cell)
	arena.play("saint_glass", to_global(middle), randf_range(0.9, 1.2))
	arena.player.rattle(clampf(0.5 - to_global(middle).distance_to(arena.player.position) / 20, 0, 0.35))

# What of a broken church window stays in the stone (teeth in stained.gd).
func puts_teeth(cell: Vector2i) -> void:
	var s: Dictionary = saints[cell]
	s.teeth = {}
	var skin: Variant = Arena.Dressing.Stained.skins.get(s.kind)
	if not skin:
		return
	Arena.Gore.later(Arena.Dressing.Stained.teeth.bind(skin, hash([arena.tower_seed, cell, "teeth"])), func(made: Dictionary) -> void:
		if not is_instance_valid(self) or not is_inside_tree() or s.get("bare"):
			return
		var side: Vector3 = s.out.cross(Vector3.UP)
		for name: String in made:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[name])
			var m := Arena.shown(mesh, Arena.Dressing.Stained.shard_paint())
			m.transform = Transform3D(Basis(side, Vector3.UP, side.cross(Vector3.UP)), arena.cell_center(cell.x, cell.y) + Vector3.UP * (2.0 if name != "lies" else 1.0))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(m)
			s.teeth[name] = m
		if arena.shell == self:
			teeth_go(cell, func(at: Vector3) -> bool: return arena.holes.is_gone(cell, to_global(at)), Vector3.ZERO))

# The stone around a broken window has lost blocks, and the glass goes that hung on the blocks. gone: whether the block there is gone.
func teeth_go(cell: Vector2i, gone: Callable, way: Vector3) -> void:
	if cell not in saints:
		return
	var teeth: Dictionary = saints[cell].get("teeth", {})
	var middle: Vector3 = arena.cell_center(cell.x, cell.y) + Vector3.UP * 2.0
	var side: Vector3 = saints[cell].out.cross(Vector3.UP)
	for name: String in teeth.keys():
		var holds: Array = {left = [side * -0.6, side * -0.6 + Vector3.UP * 0.5, side * -0.6 - Vector3.UP * 0.6], right = [side * 0.6, side * 0.6 + Vector3.UP * 0.5, side * 0.6 - Vector3.UP * 0.6],
			above = [Vector3.UP * 1.1, Vector3.UP * 0.9 + side * 0.4, Vector3.UP * 0.9 - side * 0.4], below = [Vector3.DOWN * 1.1, Vector3.DOWN * 1.1 + side * 0.35, Vector3.DOWN * 1.1 - side * 0.35],
			lies = [-1, 1].map(func(k: int) -> Vector3: return Vector3.DOWN * 1.1 + saints[cell].out * 0.45 * k)}[name]
		if not holds.any(func(at: Vector3) -> bool: return gone.call(middle + at)):
			continue
		var m: Node3D = teeth[name]
		teeth.erase(name)
		if way:
			var at := to_global(middle + (holds[0] as Vector3) * 0.7)
			arena.only_here(func() -> void:
				var b = arena.burst(at, Color(Arena.Dressing.Stained.GLASS.values().pick_random()).lightened(0.15), 12, 0.06)
				b.direction = way
				b.fastest = 3.5
				b.life = 1.2)
		m.queue_free()

# The hole a broken pane leaves, with the splinters that stay in the frame.
func open_pane(p: Dictionary) -> void:
	p.broken = true
	var gone := Transform3D(Basis.from_scale(Vector3.ZERO), p.at)
	sheets.multimesh.set_instance_transform(p.i * 7, gone)
	for b: Array in p.bars:
		b[3].set_instance_transform(b[4], gone)
	var side: Vector3 = p.out.cross(Vector3.UP)
	for k in 6:
		var up := k % 2 == 0
		var at: Vector3 = p.at + side * randf_range(-0.48, 0.48) * p.wide + Vector3.UP * (HEAD - SILL) * (0.5 if up else -0.5)
		var tall := randf_range(0.2, 0.6)
		sheets.multimesh.set_instance_transform(p.i * 7 + 1 + k, Transform3D(Basis.looking_at(p.out).rotated(p.out, randf_range(-0.5, 0.5)).scaled_local(Vector3(randf_range(0.1, 0.35), tall, 0.03)), at))

func smash_pane(p: Dictionary, way: Vector3) -> void:
	open_pane(p)
	var side: Vector3 = p.out.cross(Vector3.UP)
	var middle := to_global(p.at)
	for k in 5:
		var from: Vector3 = middle + side * (k - 2) * p.wide * 0.2 + Vector3.UP * randf_range(-0.8, 0.8)
		for big: bool in [false, true]:
			var b = arena.burst(from, Color("bfe4ea") if look.wall not in ["arch", "bowels"] else Color(p.color, 1).lightened(0.3), 9 if big else 22, 0.13 if big else 0.05)
			b.direction = way + Vector3.UP * 0.25
			b.spread = 50
			b.slowest = 1.5
			b.fastest = 9
			b.life = 1.3
			b.smallest = 0.3
	arena.play("pane", middle, randf_range(0.84, 1.13))
	arena.player.rattle(clampf(0.5 - middle.distance_to(arena.player.position) / 20, 0, 0.35))

# --- The ceiling ---

# The ceiling has been shot. A panel stands a few hits.
func wear(at: Vector3, hurts: float) -> void:
	var cell: Vector2i = arena.cell_of(at)
	if cell in covered:
		worn[cell] = worn.get(cell, 0.0) + hurts
		if worn[cell] > 130:
			drop(cell, Vector3.DOWN)

# What a shot does to the ceiling or a door where the shot ended.
func shot(shot: Dictionary, s: Dictionary, dir: Vector3) -> void:
	if shot.what == roof:
		wear(shot.end + dir * 0.1, s.damage)
	elif shot.what.has_meta("door"):
		batter(shot.what.get_meta("door"), s.damage / 260.0, dir)

# Opens the ceiling above here: for anything that comes through the ceiling, and for explosions.
func open_roof(at: Vector3, reach: float, way := Vector3.DOWN) -> void:
	var middle := Vector2(at.x, at.z)
	for cell: Vector2i in covered.keys():
		var c: Vector3 = arena.cell_center(cell.x, cell.y)
		if middle.distance_to(Vector2(c.x, c.z)) < reach + 0.9:
			drop(cell, way)

func drop(cell: Vector2i, way: Vector3, told := true) -> void:
	if cell not in covered or (arena.map if arena.shell == self else plan).get(cell) == "#" and way == Vector3.DOWN: # what lies on a wall stays there
		return
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "panel", cell, way])
	arena.only_here(bring_down.bind(cell, way))

func take_off(cell: Vector2i) -> Array:
	covered.erase(cell)
	shapes[cell].disabled = true
	leaks(cell)
	if arena.level == get_parent():
		arena.clings.goes_out(Vector3i(cell.x, arena.Clings.OVER, cell.y))
		arena.clings.roof_due = true
	if disco:
		disco.lets_go(cell)
	var all: Array = get_parent().get_meta("panels", {}).get(cell, [])
	for lamp: Dictionary in lamps:
		if lamp.cell == cell:
			lamp.off.hide()
		if lamp.cell == cell and lamp.mood != "dead":
			lamp.mood = "dead"
			lamp.on.hide()
			lamp.off.hide()
			lamp.light.light_energy = 0
			arena.burst(lamp.light.global_position, Color("fff0c0"), 40)
			arena.play("bulb", lamp.light.global_position)
	return all

func bring_down(cell: Vector2i, way: Vector3) -> void:
	var middle: Vector3 = arena.cell_center(cell.x, cell.y) + Vector3.UP * (Arena.WALL_H + THICK / 2)
	arena.breaks.crumble(take_off(cell), to_global(middle) - Vector3.UP * 0.1, way, global_position.y)
	var at := to_global(middle) + Vector3.DOWN * 0.3
	for k in 4: # plaster dust, that hangs there for a while
		var dust = arena.burst(at + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8)), Color(look.stone).lightened(0.25).darkened(randf() * 0.4), 9, 0.3)
		dust.direction = Vector3.DOWN
		dust.spread = 40
		dust.slowest = 0.5
		dust.fastest = 4.5
		dust.damping = 2.5
		dust.gravity = 0.5
		dust.life = 1.7
		dust.shrinks = true
	arena.breaks.let_fall(AABB(to_global(middle) - Vector3(1, THICK / 2 + 0.02, 1), Vector3(2, THICK + 0.04, 2)), Vector3.DOWN, true, global_position.y)
	arena.play("ceiling", at)
	arena.play("plaster", at + Vector3.DOWN * 3)
	for e in arena.near(at + Vector3.DOWN * 4, 1.3): # on a zombie's head
		if arena.is_ours(e) and e.rising <= 0 and not e.parts:
			e.stagger(Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized(), 3)

# A KABOOM goes over the building: everything the wave reaches is torn off and carried away. until(place): how long until the wave is there, in seconds.
func sweep(until: Callable, way: Vector3) -> void:
	for p in panes:
		if not p.broken and until.call(to_global(p.at)) < 0.02:
			break_pane(p.i, way, false)
			break # one each step makes a noise that runs along
	for cell: Vector2i in covered.keys():
		var at := to_global(arena.cell_center(cell.x, cell.y) + Vector3.UP * (Arena.WALL_H + THICK / 2))
		if until.call(at) > 0:
			continue
		if roof.collision_layer: # the roof is one big body, and changing the roof bit by bit would take long
			roof.collision_layer = 0
		if not flying:
			flying = MultiMeshInstance3D.new()
			flying.multimesh = Arena.many_of(Arena.box_mesh(Vector3(1.9, THICK, 1.9)), covered.size(), "colors", 0)
			for i in covered.size():
				flying.multimesh.set_instance_color(i, Color(look.stone).darkened(randf() * 0.5))
			flying.material_override = Arena.ink(Arena.matte(Color.WHITE))[0] # a material that has been drawn before
			arena.breaks.let_fall(AABB(Vector3(-200, top() - 0.05, -200), Vector3(400, THICK + 0.1, 400)), way, false, global_position.y)
			flying.top_level = true
			add_child(flying)
		take_off(cell).map(func(b: Array) -> void:
			b[1] = Vector3.ZERO
			if b.size() > 3:
				b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)))
		torn.append([Transform3D(Basis(), at), way * randf_range(17, 36) + Vector3(randfn(0, 3), randf_range(6, 17), randfn(0, 3)), Vector3(randfn(0, 4), randfn(0, 2), randfn(0, 4)), 0.0])

func carry(delta: float) -> void:
	if not torn:
		return
	flying.multimesh.visible_instance_count = mini(torn.size(), flying.multimesh.instance_count)
	for i in flying.multimesh.visible_instance_count:
		var t: Array = torn[i]
		t[3] += delta
		if t[3] > FLIES + 0.2:
			continue
		t[1].y -= 7 * delta
		t[0].origin += t[1] * delta
		var spin: Vector3 = t[2]
		t[0].basis = t[0].basis.rotated(spin.normalized(), spin.length() * delta).orthonormalized()
		flying.multimesh.set_instance_transform(i, t[0].scaled_local(Vector3.ONE * smoothstep(FLIES, FLIES - 0.5, t[3])))
	if torn[-1][3] > FLIES:
		flying.queue_free()
		flying = null
		torn.clear()

# --- Doors ---

func hang(at: Vector2i) -> void:
	var along := Vector3.RIGHT if plan.get(at + Vector2i.UP, " ") == "#" else Vector3.BACK # the way the player goes through the door
	var node := Node3D.new()
	node.position = arena.cell_center(at.x, at.y)
	node.rotation.y = 0.0 if along == Vector3.BACK else PI / 2
	add_child(node)
	var top_at := (DOOR.y + Arena.WALL_H) / 2
	frames[at] = []
	if look.wall == "bowels": # a mouth (bowels.gd)
		for b: Array in Arena.Bowels.Look.LIPS:
			frames[at].append([Transform3D(Basis(), node.position + node.basis * b[1]), (node.basis * b[0]).abs(), Arena.Bowels.Look.meat(b[2])])
		node.free()
		return
	for b: Array in [[Vector3(2, Arena.WALL_H - DOOR.y, 1.0), Vector3(0, top_at, 0), "stone", 0.0], [Vector3(2, 0.14, 1.16), Vector3(0, DOOR.y + 0.07, 0), "stone", 0.35], [Vector3(0.123, DOOR.y, 1.163), Vector3(-0.9765, DOOR.y / 2, 0), "stone", 0.35], [Vector3(0.123, DOOR.y, 1.163), Vector3(0.9765, DOOR.y / 2, 0), "stone", 0.35]]: # an odd width: a pipe on the wall beside ends 0.92 from the middle
		frames[at].append([Transform3D(Basis(), node.position + node.basis * b[1]), (node.basis * b[0]).abs(), Arena.matte(Color(look[b[2]]).darkened(b[3]))])
	if at in veils: # only the frame
		node.free()
		return
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	body.set_meta("door", at)
	node.add_child(body)
	var shape := Arena.box_shape(Vector3(2, DOOR.y, 0.15)) # no thicker than the leaf looks, or blood hangs before the door
	shape.position.y = DOOR.y / 2
	body.add_child(shape)
	var both: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		var leaf := Arena.shown(leaf_of(look), Arena.coat)
		leaf.position.x = side * DOOR.x / 2
		leaf.scale.x = -side
		node.add_child(leaf)
		both.append(leaf)
	doors[at] = {node = node, cell = at, sag = 0, sagged = 0.0, ajar = 0.0, hangs = -1, shape = shape, leaves = both, along = along, angle = 0.0, speed = 0.0, push = 0.0, strain = 0.0, held = 0.0, shut = true, broken = false, knock = 0.0, goal = 0.0}

# Half a door, seen from the hinge, in the colours of the place.
static func leaf_of(of: Dictionary) -> ArrayMesh:
	if of.name not in leaves:
		var parts := leaf_parts(of)
		leaves[of.name] = leaf_mesh(parts)
		var hangs := [] # what still hangs from the upper hinge: without the lower half of the free side, or the leaf would stand on the floor
		var bits := [] # in five, and no two cuts at the same height. Whole, the leaf was as big as the doorway, jammed in the doorway and looked like a shut door
		for cut: Rect2 in [Rect2(0, 0, 0.55, 0.36), Rect2(0, 0.36, 0.55, 0.34), Rect2(0, 0.7, 0.55, 0.3), Rect2(0.55, 0, 0.45, 0.45), Rect2(0.55, 0.45, 0.45, 0.55)]:
			var all := []
			for p: Array in parts:
				var box := AABB(p[1] - p[0] / 2, p[0]).intersection(AABB(Vector3(cut.position.x * DOOR.x / 2, cut.position.y * DOOR.y, -1), Vector3(cut.size.x * DOOR.x / 2, cut.size.y * DOOR.y, 2)))
				if box.size.x > 0.001 and box.size.y > 0.001:
					all.append([box.size, box.get_center(), p[2]])
			if bits.size() not in LOWER:
				hangs.append_array(all)
			bits.append(leaf_mesh(all))
		broken_leaves[of.name] = bits
		torn_leaves[of.name] = leaf_mesh(hangs)
	return leaves[of.name]

# The leaf's boxes: [size, middle, colour]
static func leaf_parts(of: Dictionary) -> Array:
	var w := DOOR.x / 2
	var paints: Array = {"crypt": ["745c34", "50422a", "1c1a18"], "office": ["8a8f98", "6a4a30", "c8ccd0"], "tile": ["7fa39a", "c8d4ce", "4a5452"], "tank": ["6a523a", "4a4032", "c08a2a"], "arch": ["6c4e2a", "493721", "a88642"],
		"neon": ["2a1a3a", "120c1a", "ff4ad0"], "flat": ["2c2d34", "50525c", "8a8e96"], "hedge": ["dfe4da", "a8b0a4", "4a5a4a"], "container": ["a8641c", "4a4a48", "2a2a28"]}[of.wall]
	var parts := [[Vector3(w, DOOR.y, 0.09), Vector3(w / 2, DOOR.y / 2, 0), paints[0]]]
	for z: float in [-0.055, 0.055]:
		match of.wall:
			"crypt", "arch": # planks, and iron across the planks
				for k in 4:
					parts.append([Vector3(w / 4 - 0.02, DOOR.y - 0.06, 0.03), Vector3((k + 0.5) * w / 4, DOOR.y / 2, z), paints[k % 2]])
				for y: float in [0.5, 1.4, 2.3]:
					parts.append([Vector3(w - 0.04, 0.1, 0.05), Vector3(w / 2, y, z), paints[2]])
			"tile", "office": # a push plate, a kick plate and a small window
				parts.append([Vector3(w - 0.06, 0.4, 0.02), Vector3(w / 2, 0.24, z), paints[2]])
				parts.append([Vector3(0.3, 0.75, 0.02), Vector3(w / 2, 1.8, z), "0c1216"])
				parts.append([Vector3(0.12, 0.34, 0.03), Vector3(w - 0.14, 1.15, z), paints[1]])
			"hedge":
				for y: float in [0.75, 1.95]:
					parts.append([Vector3(w - 0.24, 0.95, 0.02), Vector3(w / 2, y, z), "5a7a70"])
			_: # sheet metal with ribs
				for k in 4:
					parts.append([Vector3(w - 0.1, 0.06, 0.04), Vector3(w / 2, 0.45 + k * 0.6, z), paints[1]])
				parts.append([Vector3(0.07, 0.5, 0.07), Vector3(w - 0.13, 1.2, z), paints[2]])
	return parts

static func leaf_mesh(parts: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new().get_mesh_arrays() # one box for all the parts, and not back from the graphics chip, which takes long
	var from: PackedVector3Array = box[Mesh.ARRAY_VERTEX]
	var out: PackedVector3Array = box[Mesh.ARRAY_NORMAL]
	for p: Array in parts:
		tool.set_color(Color(p[2]))
		for i: int in box[Mesh.ARRAY_INDEX]:
			tool.set_normal(out[i])
			tool.add_vertex(from[i] * p[0] + p[1])
	return tool.commit()

func batter(at: Vector2i, much: float, way: Vector3) -> void:
	var d: Dictionary = doors[at]
	if d.broken:
		return
	d.strain += much
	d.speed += signf(way.dot(d.along)) * minf(much, 0.5) * 3
	if d.strain >= HOLDS:
		break_door(at, way)
	elif d.strain >= HOLDS * SAGS:
		sags(at, way)

# The upper hinge of one leaf tears: the leaf leans out of the frame, with the lower corner on the floor. A door that has taken blows looks like that.
func sags(at: Vector2i, way: Vector3, told := true) -> void:
	var d: Dictionary = doors[at]
	if d.broken or d.sag:
		return
	d.sag = 1 + hash([arena.tower_seed, number, at, "sag"]) % 2
	d.ajar = 0.11 * (signf(way.dot(d.along)) if absf(way.dot(d.along)) > 0.01 else 1.0) # out of the plane of the other leaf, or both leaves would lie in one place
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "sags", at, way])
	arena.only_here(hinge_tears.bind(d))

func hinge_tears(d: Dictionary) -> void:
	var at: Vector3 = d.node.to_global(Vector3((d.sag * 2 - 3) * DOOR.x / 2, DOOR.y - 0.35, 0))
	arena.play("hinge_strips", at)
	arena.burst(at, Color("ffcf70"), 9, 0.03).life = 0.4
	arena.burst(at, Color("6a5a44"), 16, 0.07)

# One leaf: turned by yaw and leaning by tilt, around a hinge at that height.
static func leaf_at(i: int, yaw: float, tilt: float, hinge: float, lifts := 0.0) -> Transform3D:
	var side := i * 2 - 1.0
	var turn := Basis(Vector3.UP, yaw * side) * Basis(Vector3.BACK, tilt * side)
	return Transform3D(turn * Basis.from_scale(Vector3(-side, 1, 1)), Vector3(side * DOOR.x / 2, hinge + lifts, 0) - turn.y * hinge)

func poses(d: Dictionary) -> void:
	for i in 2:
		var much: float = float(d.sag == i + 1) * d.sagged
		d.leaves[i].transform = leaf_at(i, d.angle + d.ajar * much * float(d.shut), 0.085 * much, 0.3, 0.07 * much)

# Which leaf still hangs from the upper hinge once the door has burst, or -1: the same leaf on every machine. Only while the frame stands.
func left_hanging(at: Vector2i) -> int:
	if arena.holes.kind(at) != "D" or arena.holes.gone.has(at) and arena.holes.share(at, 0, 24) < 0.7:
		return -1
	var k := hash([arena.tower_seed, number, at, "hinge"]) % 10
	return k % 2 if k < 6 else -1

# How far a torn leaf can swing to each side before wood meets stone, a saint or whatever else stands on the wall beside the door: [least, most], in radians. The leaf once swung right through
# the wall and through the saint beside the door (the user, 2026-12-31).
func room_for(d: Dictionary, i: int) -> Array:
	var near := []
	for what: String in ["walls", "crates"]:
		for k in 9:
			near.append_array(get_parent().get_meta(what, {}).get(d.cell + Vector2i(k % 3 - 1, k / 3 - 1), []))
	var far := [0.0, 0.0]
	for side in 2:
		while far[side] < 1.8 and not meets_stone(d, i, (far[side] + 0.08) * (side * 2 - 1), near):
			far[side] += 0.08
	return [-maxf(far[0], 0.2), maxf(far[1], 0.2)]

static func meets_stone(d: Dictionary, i: int, angle: float, near: Array) -> bool:
	for tilt: float in [0.0, HANGS * 1.35]:
		var leaf: Transform3D = d.node.transform * leaf_at(i, angle, tilt, DOOR.y - 0.35)
		for k in 15: # not beside the hinge, where wood and stone always touch
			var at: Vector3 = leaf * Vector3(DOOR.x / 2 * [0.5, 0.75, 1.0][k % 3], lerpf(0.9, DOOR.y - 0.05, k / 3 / 4.0), 0)
			for b: Array in near:
				var off: Vector3 = (b[0] as Transform3D).affine_inverse() * at
				if absf(off.x) < b[1].x / 2 and absf(off.y) < b[1].y / 2 and absf(off.z) < b[1].z / 2:
					return true
	return false

# A leaf on one hinge: swings out, back, and comes to rest crooked. A player or an enemy who pushes past sets the leaf swinging again.
func dangles(d: Dictionary, delta: float) -> void:
	var leaf: MeshInstance3D = d.leaves[d.hangs]
	if d.room.is_empty():
		if not get_parent().has_meta("dressed"):
			return
		d.room = room_for(d, d.hangs)
		d.goal = clampf(d.goal, d.room[0] * 0.85, d.room[1] * 0.85)
		d.rests = absf(d.goal - d.angle) < 0.01
	if Engine.get_physics_frames() % 6 == 0:
		var middle: Vector3 = leaf.global_transform * Vector3(DOOR.x / 4, 1.1, 0)
		for who: Node3D in arena.near(middle, 0.9) + ([arena.player] if arena.player.position.distance_to(middle - Vector3.UP * 1.1) < 0.9 else []):
			var fast: float = who.velocity.dot(d.along)
			if absf(fast) > 0.8:
				d.turns += clampf(fast, -4, 4) * 0.35
				d.leans += fast * 0.08
				d.rests = false
	if d.rests:
		return
	var before: float = d.turns
	d.turns += ((d.goal - d.angle) * 7 - d.turns * 1.2) * delta
	d.leans += ((HANGS - d.tilt) * 34 - d.leans * 2.2) * delta
	d.angle += d.turns * delta
	d.tilt += d.leans * delta
	if d.angle < d.room[0] or d.angle > d.room[1]: # against the wall
		arena.play("frame_bang", leaf.global_position + Vector3.UP, 0.92, lerpf(-16, 0, smoothstep(1.0, 8.0, absf(d.turns))))
		d.angle = clampf(d.angle, d.room[0], d.room[1])
		d.leans += absf(d.turns) * 0.12
		d.turns *= -0.4
	elif before * d.turns < 0 and absf(d.angle - d.goal) > 0.12: # at each end of the swing the hinge groans
		var effort := smoothstep(0.08, 0.95, absf(d.angle - d.goal))
		arena.play("hinge_twists", leaf.global_position + Vector3.UP * 2, lerpf(1.46, 0.78, effort) * randf_range(0.91, 1.08), lerpf(-13, 2, effort))
	if absf(d.turns) < 0.012 and absf(d.leans) < 0.012 and absf(d.angle - d.goal) < 0.01:
		d.rests = true # and no lamp draws the shadow of the leaf again
	leaf.transform = leaf_at(d.hangs, d.angle, d.tilt, DOOR.y - 0.35)

func hangs_on(d: Dictionary, way: float) -> void:
	d.hangs = left_hanging(d.cell)
	if d.hangs >= 0:
		d.leaves[d.hangs].mesh = torn_leaves[look.name]
		d.room = room_for(d, d.hangs)
		d.goal = clampf(1.2 * way, d.room[0] * 0.85, d.room[1] * 0.85)
		d.angle = clampf(d.angle + d.ajar, d.room[0], d.room[1])
		d.turns = 11.0 * way
		d.tilt = 0.0
		d.leans = 0.0
		d.rests = false

# The last hinge goes, too.
func tears_off(d: Dictionary, way: Vector3) -> void:
	var leaf: MeshInstance3D = d.leaves[d.hangs]
	d.hangs = -1
	arena.play("hinge_snaps", leaf.global_position + Vector3.UP * 2)
	var push := (way * Vector3(1, 0, 1)).normalized()
	var planks := splinters(leaf, push, leaf.global_position + Vector3.UP * 1.3, range(5).filter(func(k: int) -> bool: return k not in LOWER))
	leaf.hide()
	for k in 6:
		get_tree().create_timer(0.6 + k * 0.3, false).timeout.connect(tip_over.bind(planks, push * (1 + k * 0.25)))

func break_door(at: Vector2i, way: Vector3, told := true) -> void:
	if at in veils: # half of the frame has gone (holes.gd)
		tears_veil(at, way)
		return
	if at not in doors: # a mouth
		return
	var d: Dictionary = doors[at]
	if d.broken:
		if d.hangs >= 0 and left_hanging(at) < 0: # the post has gone
			arena.only_here(tears_off.bind(d, way))
		return
	d.broken = true
	arena.hud.broke()
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "door", at, way])
	arena.only_here(burst_door.bind(d, way))

# What stuck to the door or in the door while the door was shut.
func bare_door(d: Dictionary) -> void:
	var size: Vector3 = d.along.abs() * 0.5 + d.along.cross(Vector3.UP).abs() * 2.0 + Vector3.UP * DOOR.y
	var through := Vector2i(roundi(d.along.x), roundi(d.along.z)) # the wall beside the door doesn't hold a zombie who's nailed to the door
	arena.breaks.let_fall(AABB(d.node.global_position - size * Vector3(0.5, 0, 0.5), size), d.along * 0.2, true, d.node.global_position.y, [through, -through], [d.shape.get_parent().get_rid()])

func burst_door(d: Dictionary, way: Vector3) -> void:
	arena.bounce.due = 0.0
	if d.shut:
		bare_door(d)
	d.shape.set_deferred("disabled", true)
	var push: Vector3 = d.along * (signf(way.dot(d.along)) if absf(way.dot(d.along)) > 0.01 else 1.0)
	var middle: Vector3 = d.node.global_position + Vector3.UP * 1.3
	var planks: Array[RigidBody3D] = []
	hangs_on(d, signf(push.dot(d.along)))
	for i in 2:
		planks.append_array(splinters(d.leaves[i], push, middle, LOWER if i == d.hangs else range(5)))
		d.leaves[i].visible = i == d.hangs
	for k in 6: # harder each time: once in a while a piece wedged in the frame stood through three pushes
		get_tree().create_timer(0.6 + k * 0.3, false).timeout.connect(tip_over.bind(planks, push * (1 + k * 0.25)))
	for k in 4:
		var b = arena.burst(middle + Vector3.UP * (k - 1.5) * 0.6, Color("6a4a2c") if look.wall in ["crypt", "arch"] else Color(look.stone).lightened(0.2), 18, [0.05, 0.12][k % 2])
		b.direction = push + Vector3.UP * 0.4
		b.spread = 55
		b.slowest = 2
		b.fastest = 10
		b.life = 1.1
		b.smallest = 0.3
	arena.play("doorburst", middle, randf_range(0.89, 1.08))
	arena.player.rattle(clampf(0.9 - middle.distance_to(arena.player.position) / 10, 0, 0.6))

# Some pieces of a leaf fly off.
func splinters(leaf: MeshInstance3D, push: Vector3, middle: Vector3, which: Array) -> Array[RigidBody3D]:
	var planks: Array[RigidBody3D] = []
	var from := leaf.global_transform
	from.basis = from.basis.orthonormalized()
	if from.basis.determinant() < 0: # the right half is the left one in a mirror
		from.basis.x *= -1
		from.origin -= from.basis.x * DOOR.x / 2
	for k: int in which:
		var bit: Mesh = broken_leaves[look.name][k]
		var m := MeshInstance3D.new()
		m.mesh = bit
		var size := bit.get_aabb().grow(-0.04) # or the piece catches on the frame
		var away: Vector3 = (from * size.get_center() - middle) * 1.6
		planks.append(arena.gib_body(m, from, size, push * randf_range(4, 10) + away + Vector3(randfn(0, 1), randf_range(0.5, 3), randfn(0, 1)), Arena.coat))
	return planks

# No piece of the door stays standing in the doorway, where the piece would look like half a door.
func tip_over(planks: Array[RigidBody3D], way: Vector3) -> void:
	for b in planks:
		if is_instance_valid(b) and b.is_inside_tree() and maxf(absf(b.basis.y.y), absf(b.basis.x.y)) > 0.4:
			b.sleeping = false
			var end := b.basis.y if absf(b.basis.y.y) > absf(b.basis.x.y) else b.basis.x
			b.apply_impulse((way * 2.4 + Vector3(randfn(0, 1), 0.6, randfn(0, 1))) * b.mass, end * signf(end.y) * 0.45)

# The player pushes a door open (threshold.gd), and then the door stays open. Zombies don't know how: zombies hammer on the door until the door gives. The machine of the player who opens or breaks a door tells
# the other machines, and each machine works out alone how the door swings.
func work_door(at: Vector2i, d: Dictionary, delta: float) -> void:
	var here: Vector3 = d.node.global_position
	var held: float = d.held
	d.held = maxf(held - delta, 0)
	if d.shut and not arena.player.threshold.meets(self, at, d, delta):
		hammer(at, d, delta)
		if d.broken:
			return
		if d.strain >= HOLDS * SAGS and not d.sag:
			sags(at, d.along * signf(d.speed + 0.01))
	if d.sag and d.sagged < 1:
		d.sagged = minf(d.sagged + delta * 5, 1)
		poses(d)
	if d.shut and absf(d.angle) < 0.01 and absf(d.speed) < 0.08:
		d.angle = 0.0
		return
	if absf(d.goal - d.angle) < 0.002 and absf(d.speed) < 0.01: # the door stands open
		return
	d.push -= delta
	if d.push <= 0: # and while a glove pushes, the door goes no faster than the glove
		d.speed += ((d.goal - d.angle) * 70 - d.speed * (9 if d.goal else 6)) * delta
	var was: float = d.angle
	d.angle += d.speed * delta
	if held > 0 and was * d.angle < 0: # slammed: the door stops dead
		d.angle = 0.0
		d.speed = 0.0
	if absf(d.angle) > 1.8:
		if not d.shut:
			var hard := smoothstep(4.0, 10.0, absf(d.speed))
			arena.play("door_stop", here + Vector3.UP + d.along * signf(d.angle) * 0.85, lerpf(1.05, 0.84, hard), lerpf(-18, 1, hard))
		d.angle = 1.8 * signf(d.angle)
		d.speed *= -0.25
	poses(d) # away from the player or zombie who pushes

# glove: how many metres from the hinge the player's glove pushes, or 0 when something flings the door open.
func open_door(at: Vector2i, way: Vector3, fast: float, told := true, glove := 0.0) -> void:
	var d: Dictionary = doors[at]
	if d.broken or not d.shut:
		return
	if arena.coop and told and not arena.quiet:
		arena.coop.net.tell("shell", [number, "push" if glove else "open", at, way])
	var here: Vector3 = d.node.global_position
	d.goal = signf(way.dot(d.along)) * 1.75
	d.speed = d.goal * (3 + fast * 1.3) if not glove else signf(d.goal) * fast / glove * 0.9 # the player comes a little after the door, and the elbow bends
	d.push = clampf(1.0 / fast, 0.12, 0.35) if glove else 0.0
	d.shut = false
	arena.bounce.due = 0.0 # the lamps behind the door light the room from the first gap on
	d.shape.set_deferred("disabled", true)
	bare_door(d)
	if fast >= 6 or (told and arena.player.sprinting and fast > 4):
		arena.play("door_latch", here + Vector3.UP)
	else:
		arena.play("door_hinge", here + Vector3.UP, 0.86, -4)
	if fast < 6 or not told:
		return
	arena.player.rattle(0.4) # shouldered open: a zombie that stands behind the door gets the door in the face
	for e in arena.near(here + way * 1.1, 1.5):
		if arena.is_ours(e) and e.rising <= 0 and not e.parts and not e.boss:
			e.hurt(25)
			if e.health > 0:
				e.stagger(way, 7)

# The tower throws the door shut and leans on the door (haunt.gd). The player can't push the door open then, but the door breaks like any other door.
func slam(at: Vector2i, secs: float) -> void:
	var d: Dictionary = doors[at]
	d.held = secs
	if d.shut:
		return
	d.shut = true
	d.goal = 0.0
	d.speed = -signf(d.angle) * 24.0
	d.shape.set_deferred("disabled", false)

# The player against a held door: walk into the door and the door shoves the player back, run into the door and the door breaks, the second time at the latest.
func shoulder(at: Vector2i, d: Dictionary, far: float) -> void:
	var now := Engine.get_physics_frames()
	var runs: bool = arena.player.sprinting or arena.player.dodging > 0
	var fast: float = arena.player.velocity.dot(d.along) * -signf(far)
	if now < d.get("rammed", 0):
		return
	if not runs and fast > 0.7:
		d.rammed = now + 27
		arena.player.velocity = d.along * signf(far) * 3.4
		arena.player.body.speed.z += 1.0
		arena.player.arms.speed.z += 1.2
		arena.player.rattle(0.3)
		d.shoved = 1.0
		arena.play("push_back", d.node.global_position + Vector3.UP * 1.3)
	elif runs and fast > 4.0:
		d.rammed = now + 28
		arena.player.rattle(0.6)
		arena.player.body.speed.z += 1.5
		arena.play_for_all("ram_door", d.node.global_position + Vector3.UP * 1.3)
		arena.player.velocity = d.along * signf(far) * 3.0 # the door throws the player back, and the player comes again
		batter(at, HOLDS * 0.55, d.along * -signf(far))

func hammer(at: Vector2i, d: Dictionary, delta: float) -> void:
	var here: Vector3 = d.node.global_position
	d.knock -= delta
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		var off: Vector3 = e.position - here
		if absf(off.x) > 1.7 or absf(off.z) > 1.7 or absf(off.y) > 2 or e.rising > 0:
			continue
		var far := off.dot(d.along)
		if absf(far) > 1.4 or e.frozen > 0 or e.held > 0:
			continue
		if e.slams or e.boss or e.parts and e.parts[0].linear_velocity.length() > 5: # straight through the door
			batter(at, HOLDS, -d.along * signf(far))
			return
		if e.parts or not e.route.any(func(c: Vector2i) -> bool: return c == at) and e.lives_here():
			continue
		d.strain += delta * (1.7 if e.kind == "runner" else 0.6 if e.crawling else 1.0) * float(e.lives_here()) # only the zombie's owner knows whether the zombie wants through
		if d.knock <= 0: # a blow
			d.knock = randf_range(0.3, 0.55)
			d.speed -= signf(far) * randf_range(1.2, 2.2)
			arena.play("giving" if d.strain > HOLDS * 0.5 else "batter", here + Vector3.UP * 1.3, randf_range(0.9, 1.2), 2)
			var b = arena.burst(here + Vector3(0, randf_range(0.8, 2.0), 0) - d.along * signf(far) * 0.1, Color("6a5a44"), 14)
			b.direction = -d.along * signf(far)
			b.slowest = 1
			b.fastest = 5
		if d.strain >= HOLDS:
			break_door(at, -d.along * signf(far))
			return

# --- Lamps ---

func add_lamps(root: Node3D) -> void:
	if look.wall == "neon":
		disco = Disco.new()
		add_child(disco)
		disco.setup(self)
	var spots := []
	for at: Vector2i in covered:
		if plan[at] in ".SHc" and not (disco and disco.is_near(at)):
			spots.append(at)
	var rng := Arena.seeded(hash([arena.tower_seed, number, "ceiling lamps"]))
	var hangs: bool = look.wall in ["crypt", "arch", "tank", "hedge", "bowels"]
	for at: Vector2i in Floors.shuffled(spots, "%d/%d/lamps" % [arena.tower_seed, number]):
		var here: Vector3 = arena.cell_center(at.x, at.y)
		if lamps.size() >= Arena.Builder.MOST_LAMPS or lamps.any(func(l: Dictionary) -> bool: return Vector2(l.at.x - here.x, l.at.z - here.z).length() < Arena.Builder.LAMP_REACH * 0.62):
			continue
		var size := Vector3(0.26, 0.36, 0.26) if hangs else Vector3(1.5, 0.07, 0.22) if rng.randf() < 0.5 else Vector3(0.22, 0.07, 1.5)
		var high := 3.05 if hangs else Arena.WALL_H - 0.12
		var shine := Arena.mesh_box(size, Arena.glow(Color(look.lamp), 2.6), here + Vector3.UP * high)
		var dead := Arena.mesh_box(size, arena.slate, here + Vector3.UP * high)
		var parts := [[Transform3D(Basis(), here + Vector3.UP * (Arena.WALL_H - 0.04)), size + Vector3(0.14, 0.0, 0.14), arena.slate]]
		if hangs:
			parts = [[Transform3D(Basis(), here + Vector3.UP * (high + Arena.WALL_H) / 2 + Vector3.UP * 0.1), Vector3(0.05, Arena.WALL_H - high - 0.2, 0.05), arena.slate], [Transform3D(Basis(), here + Vector3.UP * (high + 0.2)), Vector3(0.36, 0.06, 0.36), arena.slate], [Transform3D(Basis(), here + Vector3.UP * (high - 0.2)), Vector3(0.34, 0.05, 0.34), arena.slate]]
		Arena.batch(root, parts)
		get_or_add_panels(root, at).append_array(parts)
		root.add_child(shine)
		root.add_child(dead)
		var light := Arena.lamp_of(Color(look.lamp), Arena.Builder.LAMP_REACH * 0.85, LIT, here + Vector3.UP * (high - 0.45))
		root.add_child(light)
		var mood: String = "dead" if arena.unlit else "flickers" if rng.randf() < 0.24 else "candle" if hangs else "on"
		lamps.append({at = here, cell = at, light = light, on = shine, off = dead, mood = mood, t = rng.randf() * 9, lit = true})
		dead.visible = mood == "dead"
		shine.visible = mood != "dead"
		if mood == "dead":
			light.light_energy = 0

func get_or_add_panels(root: Node3D, at: Vector2i) -> Array:
	if not root.has_meta("panels"):
		root.set_meta("panels", {})
	var all: Dictionary = root.get_meta("panels")
	if at not in all:
		all[at] = []
	return all[at]

# All the lamps go out, until a player starts a generator (goals.gd).
# left: how much light stays all the same.
func cut_power(cut: bool, left := 0.0) -> void:
	for l: Dictionary in lamps:
		l.cut = cut
		if l.mood != "dead":
			l.on.visible = not cut
			l.off.visible = cut
			l.light.light_energy = LIT * left if cut else LIT

# A generator runs, and the lamps nearest to the generator come back one by one.
func restore(from: Vector3, all: Array, at_once := false) -> void:
	for l: Dictionary in lamps:
		var here := to_global(l.at)
		if l.get("cut", false) and range(all.size()).all(func(i: int) -> bool: return here.distance_to(all[i]) >= here.distance_to(from)):
			get_tree().create_timer(0.2 + here.distance_to(from) * 0.07 if not at_once else 0.05, false).timeout.connect(func() -> void:
				l.cut = false
				if l.mood != "dead" and not l.get("doused", false):
					if not at_once: # the lamp stutters first (burn)
						l.wakes = 0.0
						arena.play("breaker", here, randf_range(0.87, 1.14))
						return
					l.on.show()
					l.off.hide()
					l.light.light_energy = LIT)

# One goes out for a while, or flinches, and comes back (rush.gd).
func douse(l: Dictionary, much: float) -> void:
	l.doused = much < 0.99
	if l.mood == "dead" or l.get("cut", false):
		return
	l.on.visible = much > 0.4
	l.off.visible = much <= 0.4
	l.light.light_energy = LIT * much

func burn(delta: float) -> void:
	for l: Dictionary in lamps:
		if l.get("cut", false) or l.get("doused", false) or l.get("gripped", false): # the power, a tide, or the hand of the player who is the tower (haunt.gd)
			l.erase("wakes")
			continue
		if l.has("wakes"):
			l.wakes += delta
			var much: float = arena.City.Bolt.wakes(hash(l.cell), l.wakes)
			l.on.visible = much > 0.35
			l.off.visible = much <= 0.35
			l.light.light_energy = LIT * much
			if much == 1.0:
				l.erase("wakes")
		elif l.mood == "candle":
			l.t += delta
			l.light.light_energy = LIT * (0.9 + 0.1 * sin(l.t * 9) * sin(l.t * 5.3))
		elif l.mood == "flickers":
			l.t -= delta
			if l.t <= 0:
				l.lit = not l.lit
				l.t = randf_range(0.03, 0.12) if randf() < 0.75 else randf_range(0.8, 5) if l.lit else randf_range(0.2, 0.9)
				l.on.visible = l.lit
				l.off.visible = not l.lit
				l.light.light_energy = LIT if l.lit else 0.0

# --- Coming in ---

# The next zombie doesn't have to come out of a grave: dust trickles, and then a zombie falls through the ceiling, or comes in by a window.
func warn(near_to: Vector3) -> void:
	var good := covered.keys().filter(func(c: Vector2i) -> bool:
		var d: float = (arena.cell_center(c.x, c.y) - near_to * Vector3(1, 0, 1)).length()
		return plan[c] in ".S" and d > 5 and d < 13)
	if good:
		loose = good.pick_random()
		loosens = WARNS

# Where the next zombie comes in, or null if the way in is a grave after all.
func way_in(near_to: Vector3) -> Variant:
	if loose != Vector2i.MAX and loosens <= 0:
		var at := loose
		loose = Vector2i.MAX
		if at in covered:
			return {how = "roof", cell = at, at = to_global(arena.cell_center(at.x, at.y) + Vector3.UP * (Arena.WALL_H - 0.6)), speed = Vector3(randfn(0, 0.6), -4, randfn(0, 0.6))}
	elif randf() < 0.3:
		var good := panes.filter(func(p: Dictionary) -> bool:
			var d: float = to_global(p.at).distance_to(near_to)
			var c: Vector2i = arena.cell_of(to_global(p.at - p.out * 1.6))
			return d > 6 and d < 24 and arena.map.get(c, " ") in ".S")
		if good:
			var p: Dictionary = good.pick_random()
			return {how = "window", pane = p, at = to_global(p.at + p.out * 0.5) + Vector3.DOWN * 0.7, speed = -p.out * randf_range(5.5, 8) + Vector3.UP * 2.5}
	return null

func let_in(e: Node3D, how: Dictionary) -> void:
	if how.how == "roof":
		drop(how.cell, Vector3.DOWN)
	else:
		break_pane(how.pane.i, -how.pane.out)
	e.ground = global_position.y
	e.rising = 0.0
	e.position = how.at + Vector3.DOWN * 0.9
	e.velocity = how.speed
	if not arena.is_ours(e): # the player the zombie hunts only hears where the zombie is, so the zombie has to be inside already
		if how.how == "window":
			e.position = to_global(how.pane.at - how.pane.out * 1.3)
			e.position.y = e.ground
	else:
		e.limp()
		e.shove(how.speed)
	arena.play("intruder", how.at, e.throat)

# --- For friends ---

# A friend broke something: what, which door or pane, and which way the break went.
func hear(what: String, which: Vector2i, way: Vector3) -> void:
	match what:
		"pane":
			if which.x >= 0 and which.x < panes.size():
				break_pane(which.x, way, false)
		"panel": drop(which, way, false)
		"ball":
			if disco:
				disco.hear(which, way)
		"door":
			if which in veils:
				tears_veil(which, way)
			elif which in doors:
				break_door(which, way, false)
		"leaf":
			if which in doors and doors[which].hangs >= 0:
				tears_off(doors[which], way)
		"sags":
			if which in doors:
				sags(which, way, false)
		"saint":
			if which in saints:
				break_saint(which, way, false)
		"open", "push":
			if which in doors and absf(way.dot(doors[which].along)) > 0.5:
				open_door(which, way, 4.0, false, 0.8 * float(what == "push"))

# What's broken or open, for a friend who joins later.
func broken() -> Array:
	return [range(panes.size()).filter(func(i: int) -> bool: return panes[i].broken), Floors.covered(arena.tower_seed, number).keys().filter(func(c: Vector2i) -> bool: return c not in covered), doors.keys().filter(func(c: Vector2i) -> bool: return doors[c].broken) + veils.keys().filter(func(c: Vector2i) -> bool: return veils[c].torn),
		doors.keys().filter(func(c: Vector2i) -> bool: return doors[c].goal > 0 and not doors[c].broken), doors.keys().filter(func(c: Vector2i) -> bool: return doors[c].goal < 0 and not doors[c].broken), disco.fallen() if disco else [], saints.keys().filter(func(c: Vector2i) -> bool: return saints[c].broken)]

func catch_up(all: Array) -> void:
	for i: Variant in all[0]:
		if i is int:
			hear("pane", Vector2i(i, 0), Vector3.UP)
	for c: Variant in all[1]:
		if c is Vector2i:
			hear("panel", c, Vector3.UP)
	for c: Variant in all[2]:
		if c is Vector2i:
			hear("door", c, Vector3.UP)
	for k in 2:
		for c: Variant in all[3 + k]:
			if c is Vector2i and c in doors:
				hear("open", c, doors[c].along * (1 - k * 2))
	for c: Variant in all[5]:
		if c is Vector2i and disco:
			disco.is_gone(c)
	for c: Variant in all[6]:
		if c is Vector2i and c in saints:
			break_saint(c, Vector3.ZERO, false)

# A floor that is built again as the player left the floor (memory.gd): all the breaking happened long ago, so there's no noise and nothing flies.
func as_left(all: Array) -> void:
	for i: int in all[0]:
		if i < panes.size():
			open_pane(panes[i])
	for c: Vector2i in all[1]:
		if c not in covered:
			continue
		covered.erase(c)
		shapes[c].disabled = true
		leaks(c)
		if disco:
			disco.is_gone(c, true)
		for lamp: Dictionary in lamps:
			if lamp.cell == c:
				lamp.mood = "dead"
				lamp.on.hide()
				lamp.off.hide()
				lamp.light.light_energy = 0
				(get_or_add_panels(lamp.light.get_parent(), c) as Array).map(func(b: Array) -> void:
					if b.size() > 3:
						b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)))
	for c: Vector2i in all[5] if disco else []:
		disco.is_gone(c)
	for c: Vector2i in all[6] if all.size() > 6 else []:
		if c in saints:
			saints[c].broken = true # before the glass is there (dress in builder.gd)
			lets_through(saints[c])
			puts_teeth(c)
	for k in 3:
		for c: Vector2i in all[2 + k]:
			if c in veils: # before the cloth hangs there (dress in builder.gd)
				veils[c].torn = true
			if c not in doors:
				continue
			var d: Dictionary = doors[c]
			d.shut = false
			d.shape.disabled = true
			d.broken = k == 0
			d.goal = [0.0, 1.75, -1.75][k]
			d.angle = d.goal
			for i in 2:
				d.leaves[i].visible = k > 0
			poses(d)
			d.hangs = left_hanging(c) if k == 0 else -1
			if d.hangs >= 0:
				d.merge({goal = 1.2, angle = 1.2, tilt = HANGS, turns = 0.0, leans = 0.0, rests = true, room = []}, true) # the walls are bare still, and say later how much room there is
				d.leaves[d.hangs].transform = leaf_at(d.hangs, d.angle, d.tilt, DOOR.y - 0.35)
				d.leaves[d.hangs].mesh = torn_leaves[look.name]
				d.leaves[d.hangs].show()
			for bit: Mesh in broken_leaves[look.name] if k == 0 else []: # half of the door still lies there
				var m := Arena.shown(bit, Arena.coat)
				m.basis = Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.RIGHT, PI / 2)
				m.position = Vector3(randf_range(-1, 1), bit.get_aabb().size.z / 2 + 0.02, randf_range(0.6, 1.8)) - m.basis * bit.get_aabb().get_center()
				d.node.add_child(m)

# --- Every step ---

func shock(at: Vector3, reach: float) -> void:
	for p in panes:
		if not p.broken and to_global(p.at).distance_to(at) < reach + p.wide * 0.6:
			break_pane(p.i, (to_global(p.at) - at).normalized())
	if at.y > global_position.y + Arena.WALL_H - reach * 0.75:
		open_roof(at, reach * 0.35)
	for c: Vector2i in saints:
		var pane: Vector3 = to_global(arena.cell_center(c.x, c.y) + Vector3.UP * 2.0)
		if not saints[c].broken and pane.distance_to(at) < reach + 0.5:
			break_saint(c, (pane - at).normalized())
	for c: Vector2i in veils:
		if (to_global(arena.cell_center(c.x, c.y)) + Vector3.UP * 1.5).distance_to(at) < reach:
			tears_veil(c, (to_global(arena.cell_center(c.x, c.y)) - at).normalized(), true)
	for c: Vector2i in doors:
		var d: Dictionary = doors[c]
		if not d.broken and (d.node.global_position + Vector3.UP * 1.3).distance_to(at) < reach * 0.9:
			break_door(c, d.node.global_position - at)
		elif d.hangs >= 0:
			var far: float = (d.node.global_position + Vector3.UP * 1.3).distance_to(at)
			if far < reach * 0.9:
				if arena.coop and not arena.quiet: # an explosion breaks things on one machine only
					arena.coop.net.tell("shell", [number, "leaf", c, (d.node.global_position - at).normalized()])
				arena.only_here(tears_off.bind(d, d.node.global_position - at))
			elif far < reach * 3:
				d.turns += 5.0 * signf((d.node.global_position - at).dot(d.along)) * (1 - far / reach / 3)
				d.rests = false

func _physics_process(delta: float) -> void:
	if saints and arena.shell == self:
		glows_near(arena.player.camera.global_position)
	if arena.shell != self:
		return
	for d in arena.get_tree().get_nodes_in_group("drones"): # up through the ceiling, and down again
		if absf(d.position.y - top()) < 1.6 and absf(d.velocity.y) > 4 and is_covered(d.position):
			open_roof(d.position, 0.4, Vector3.UP * signf(d.velocity.y))
	for at: Vector2i in doors:
		if not doors[at].broken:
			work_door(at, doors[at], delta)
		elif doors[at].hangs >= 0:
			dangles(doors[at], delta)
	if loose != Vector2i.MAX and loosens > 0:
		loosens -= delta
		if Engine.get_physics_frames() % 5 == 0:
			var from := to_global(arena.cell_center(loose.x, loose.y) + Vector3(randf_range(-0.8, 0.8), Arena.WALL_H - 0.1, randf_range(-0.8, 0.8)))
			var b = arena.burst(from, Color(look.stone).lightened(0.2), 7, 0.05)
			b.direction = Vector3.DOWN
			b.spread = 12
			b.slowest = 0.2
			b.fastest = 1.5
			b.life = 1.0
			if randf() < 0.3:
				arena.play("plaster", from, 1.43, -6)

func _process(delta: float) -> void:
	burn(delta)
	carry(delta)
