extends Node3D
# THE CRACK: once in a run a floor splits in two in the middle of the fight (idea 43 of issue 84). A crack runs across the floor, a strip two cells wide falls down the tower, and the two
# halves sway in the wind, sometimes near enough to jump and sometimes far. In the gap the player sees the storeys below, cut open. Enemies jump across, crawl along the pipes, or fall.
# When nobody is left the halves swing together, and slabs jam in the gap, so everybody gets to the stairs.
#
# In the game's own places nothing ever moves: the gap is always WIDE metres wide, so ways, walls, blood and friends stay in place. What sways is only drawn elsewhere, in every
# shader (rift.gdshaderinc), and always against the half on which the player stands. So whatever compares what the player sees with where things are has to ask here: shots (`bends`),
# lamps (`lights_go`) and the player's own jump (`leaps`).
#
# mood: whole, cracks (the warning), falls (the strip breaks away), sways, swings (the halves come together), jammed

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/rift_look.gd")
const WIDE := 4.0
const WARNS := 7.0 # seconds from the first sound until the strip falls
const RUNS := 3.4 # and until the crack has run from edge to edge
const FALLS := 1.7 # seconds until the last piece of the strip is on the way down
const SWAY := 2.3 # metres that the other half goes to each side,
const MIDDLE := 0.7 # around a gap that is so much wider than WIDE
const RIM := 0.8 # metres from each edge into the gap: whatever hangs there belongs to that edge and sways along whole. Only what is further out is drawn longer
const REACH := 0.42 # metres that a player still gets a boot on the other half
const SHORT := 1.5 # metres short, and the player's hand gets hold of the other rim
const ENEMY := {jumps = 4.7, runner = 5.6, brute = 3.4, waits = 14.0, dares = 0.12} # metres of gap an enemy jumps, seconds until an enemy jumps all the same, and how many misjudge the gap
const WHO := Arena.Enemy.PEOPLE + ["brute"] # everybody who walks
const SWINGS := 3.6 # seconds in which the halves come together

var arena: Node3D
var number := 0
var strip := Rect2i()
var x0 := 0.0 # where the gap begins, and where the other half begins
var x1 := 0.0
var from_z := 0.0
var to_z := 0.0
var mood := "whole"
var t := 0.0 # seconds since the crack began
var by := Vector3.ZERO # how far the half with the higher x has swayed
var ground: ShaderMaterial
var pieces: MultiMeshInstance3D # the strip, a copy for each cell
var cells: Array[Vector2i] = []
var falling := {} # which copy: [seconds, spin]
var body: StaticBody3D
var shapes := {} # cell: the shape under the player's boots
var fence: StaticBody3D # keeps everybody who walks out of the gap,
var spared := false # except a player who stood on the strip, until that player is out of the gap
var line: MultiMeshInstance3D # the crack
var shine: MultiMeshInstance3D # and the light that comes up through the crack
var below: Node3D # the storeys
var pipes: Array[float] = [] # where along z a pipe leads across
var mats: Array[Vector2] = [] # steel mesh that hangs down from the broken edge, on which enemies climb up: -1 or 1 for the half, and where along z
var lamps := [] # [lamp, where the lamp belongs]
var lit := Vector3.INF # how the halves stood when the lamps were last put in place
var hop := {} # the player's jump: {out, speed, up, t, short}
var began := -1.0 # seconds into `swings`
var start := Vector3.ZERO
var knocked := false
var asked := false # the floor is cleared, and waits

func setup(from: Node3D, floor_number: int, plan: Dictionary, b: Arena.Mason.Site) -> void:
	arena = from
	number = floor_number
	name = "rift"
	strip = Floors.rift(number)
	ground = b.ground
	x0 = strip.position.x * Arena.CELL
	x1 = strip.end.x * Arena.CELL
	body = StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	add_child(body)
	var boxes := []
	for at: Vector2i in plan:
		if strip.has_point(at) and plan[at] != " ":
			cells.append(at)
			var middle: Vector3 = arena.cell_center(at.x, at.y) + Vector3.DOWN * Arena.SLAB_H / 2
			boxes.append([Transform3D(Basis(), middle), Vector3(Arena.CELL, Arena.SLAB_H, Arena.CELL), ground])
			shapes[at] = Arena.box_shape(Vector3(Arena.CELL, Arena.SLAB_H, Arena.CELL), middle)
			body.add_child(shapes[at])
	from_z = cells.map(func(c: Vector2i) -> int: return c.y).min() * Arena.CELL
	to_z = (cells.map(func(c: Vector2i) -> int: return c.y).max() + 1) * Arena.CELL
	Arena.batch(self, boxes)
	pieces = get_child(-1)
	if b.tired(): await b.go
	below = Node3D.new()
	below.visible = false
	add_child(below)
	var dice := Arena.seeded(hash([arena.tower_seed, number, "rift"]))
	for k in 3:
		pipes.append(lerpf(from_z + 3, to_z - 3, (k + dice.randf_range(0.2, 0.8)) / 3))
	for side: float in [-1, 1]:
		var z := from_z + dice.randf_range(2.0, 3.0)
		while z < to_z - 2.0:
			var at := Vector2i(strip.position.x - 1 if side < 0 else strip.end.x, floori(z / Arena.CELL))
			if plan.get(at, " ") == "." and not Floors.kept_clear(at, number) and pipes.all(func(p: float) -> bool: return absf(p - z) > 1.3):
				mats.append(Vector2(side, z))
				z += dice.randf_range(2.6, 3.6)
			else:
				z += 0.5
	await Look.storeys(self, plan, dice, b)

func is_open() -> bool:
	return mood in ["falls", "sways", "swings"]

# Nothing is drawn elsewhere any more, on whatever floor the player is.
static func rests() -> void:
	RenderingServer.global_shader_parameter_set("rift", Vector4.ZERO)

func lip() -> Vector3:
	return Vector3(global_position.x + (x0 + x1) * 0.5, global_position.y, arena.player.position.z)

func _exit_tree() -> void:
	if is_instance_valid(arena) and arena.is_inside_tree():
		arena.hush(get_node_or_null("motor_chasm_air"))
	rests()

# --- How the halves stand ---

# 0 on the half with the lower x, 1 on the other half, and between over the gap.
func share(x: float) -> float:
	return clampf((x - x0 - RIM) / (WIDE - 2 * RIM), 0, 1)

# How wide the player sees the gap.
func gap() -> float:
	return WIDE + by.x

# Where the wind has the other half so many seconds after the crack began. The same on every machine.
func sways(secs: float) -> Vector3:
	var s := maxf(secs - WARNS, 0)
	var much := smoothstep(0.0, 7.0, s)
	var turn := float(hash([arena.tower_seed, number]) % 100) / 100 * TAU
	return Vector3(MIDDLE + SWAY * (0.72 * sin(s * TAU / 13.0 - PI / 2) + 0.28 * sin(s * TAU / 7.1 + turn)), 0.11 * sin(s * TAU / 9.0 + turn), 0.45 * sin(s * TAU / 17.0 + turn)) * much

func _process(_delta: float) -> void:
	if not is_here():
		return
	if not is_open():
		return
	var eyes: Vector3 = arena.player.camera.global_position
	RenderingServer.global_shader_parameter_set("rift", Vector4(x0 + RIM, 1 / (WIDE - 2 * RIM), share(eyes.x), 1.0))
	RenderingServer.global_shader_parameter_set("rift_by", Vector4(by.x, by.y, by.z, global_position.y))
	lights_go(share(eyes.x))

func is_here() -> bool:
	return arena.level == get_parent()

# The lamps of a half that sways go along, a little at a time: a lamp that moves draws all shadows anew.
func lights_go(mine: float) -> void:
	var now := Vector3(by.x, by.z, mine)
	if lit.is_finite() and lit.distance_to(now) < 0.05:
		return
	lit = now
	for l: Array in lamps:
		if is_instance_valid(l[0]):
			l[0].position = l[1] + by * (share(l[1].x) - mine)

# --- Where enemies climb up out of the gap ---

# As ways in for a tide (`gather` in rush.gd).
func ways_up() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for m in mats if mood == "sways" else []:
		all.append({how = "edge", at = global_position + Vector3((x0 if m.x < 0 else x1) + m.x * 0.65, 0, m.y), out = Vector3(-m.x, 0, 0)})
	return all

# Whether that is the broken edge. out: into the gap.
func is_lip(at: Vector3, out: Vector3) -> bool:
	var here := at.x - global_position.x + out.x * 0.65
	return is_open() and absf(out.x) > 0.5 and absf(here - (x0 if out.x > 0 else x1)) < 0.4

# --- When the crack comes ---

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# After the first tide, when there is still a fight to come, and no other big moment has the turn.
func wants() -> bool:
	return arena.timer < 100 and arena.wave == number and not arena.next and not arena.over and arena.rush.tide >= 1 and arena.to_spawn > 3 and arena.to_spawn < arena.usual(number) * 0.75 and arena.stage.now() == "" and not arena.player.down

func goes() -> void:
	if mood != "whole" or arena.next:
		return
	begins()
	if arena.coop:
		arena.coop.net.tell("rift", [number, "goes", 0.0])

func begins() -> void:
	mood = "cracks"
	t = 0.0
	line = Look.line(self, Arena.seeded(hash([arena.tower_seed, number, "line"])))
	add_child(line)
	shine = Look.line(self, Arena.seeded(hash([arena.tower_seed, number, "line"])), 0.4, Arena.glow(Color("ffb35a"), 2.6))
	add_child(shine)
	arena.play("bedrock", arena.player.position)
	arena.player.rattle(0.7)

# How far along z the crack has run by then, and later the edge of what has fallen.
func ahead(share_of: float) -> float:
	return lerpf(from_z, to_z, clampf(share_of, 0, 1))

func _physics_process(delta: float) -> void:
	if not is_here() or arena.over:
		arena.hush(get_node_or_null("motor_chasm_air"))
		return
	if mood == "whole":
		if leads() and Engine.get_physics_frames() % 30 == 0 and wants():
			goes()
		return
	if mood == "jammed":
		return
	var was := t
	t += delta
	match mood:
		"cracks": cracks(was)
		"falls": falls(delta)
		"sways":
			by = sways(t)
			groans(was)
		"swings": swings(delta)
	if mood in ["falls", "sways", "swings"] and not knocked:
		var edge := absf(arena.player.position.x - lip().x)
		arena.sounds.engine(self, "chasm_air", clampf(1.48 - gap() * 0.14, 0.52, 1.25), -minf(24, edge * 1.6), lip() + Vector3.DOWN)
	if hop:
		flies(delta)
	if spared and absf(arena.player.position.x - global_position.x - (x0 + x1) / 2) > WIDE / 2 + 0.45:
		meets()

# The invisible wall counts for the player again.
func meets() -> void:
	spared = false
	arena.player.remove_collision_exception_with(fence)

# The line runs across the floor with dust and splinters, and then the strip shakes, sinks and crumbles for some seconds. Time enough to get off.
func cracks(was: float) -> void:
	var copies := line.multimesh
	var shown := int(copies.instance_count * clampf(t / RUNS, 0, 1))
	if shown > copies.visible_instance_count:
		copies.visible_instance_count = shown
		shine.multimesh.visible_instance_count = shown
		var at := to_global(copies.get_instance_transform(shown - 1).origin)
		arena.only_here(func() -> void: arena.dig(at, 0.5))
		if t > 1.3 and int(was * 12) != int(t * 12):
			arena.play("ice_line", at, randf_range(0.8, 1.2))
	if was < RUNS and t >= RUNS:
		arena.play("get_clear", lip())
	arena.player.rattle(0.16 + 0.3 * smoothstep(RUNS, WARNS, t))
	if int(t * 2) != int(was * 2) and int(t * 2) - 3 in range(Look.NEIGHBOURS):
		Look.neighbour(self, int(t * 2) - 3)
	if int(t * 8) != int(was * 8) and t > RUNS:
		var at := Vector3(randf_range(x0, x1), 0.05, randf_range(from_z, to_z))
		arena.only_here(func() -> void: arena.dig(to_global(at), 0.8))
		for k in 4: # the pieces jump
			var i := randi() % cells.size()
			pieces.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(randfn(0, 0.012), 0, randfn(0, 0.012))), arena.cell_center(cells[i].x, cells[i].y) + Vector3.DOWN * (Arena.SLAB_H / 2 + randf() * 0.05)).scaled_local(Vector3(Arena.CELL, Arena.SLAB_H, Arena.CELL)))
	if t >= WARNS:
		opens()

func opens() -> void:
	mood = "falls"
	below.visible = true
	line.hide()
	shine.hide()
	lamps.assign(get_parent().find_children("*", "Light3D", true, false).map(func(l: Light3D) -> Array: return [l, l.position]))
	fence = Arena.hard(self, []) # grows with the gap (`goes_down`): a wall round a player who still stands on the strip pushes that player down through the floor
	fence.collision_layer = Arena.FENCE
	hollows(true)
	var rip = arena.play("tower_rip", lip())
	if rip:
		rip.create_tween().tween_property(rip, "global_position", lip() + Vector3.DOWN * 80, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	arena.hud.announce("THE TOWER SPLITS\nJump when the other half is near", true)

# The rest of the tower under the floor, with a gap from the floor to the street, or whole again.
func hollows(gone: bool) -> void:
	var left := Floors.generate(arena.tower_seed, number).duplicate()
	for at: Vector2i in left.keys() if gone else []:
		if at.x >= strip.position.x - 2 and at.x < strip.end.x + 2:
			left[at] = " "
	arena.city.raise_to(global_position.y, Arena.pieces(left, ".#cPSHD/", 99).map(func(r: Rect2i) -> Rect2: return Rect2(r.position * Arena.CELL, r.size * Arena.CELL)))

# Row by row the strip goes down, from the end at which the crack began.
func falls(delta: float) -> void:
	var gone_to := ahead((t - WARNS) / FALLS)
	arena.player.rattle(0.7)
	for i in cells.size():
		var at := cells[i]
		if i not in falling and (at.y + 0.5) * Arena.CELL <= gone_to:
			falling[i] = [0.0, Vector3(randfn(0, 0.7), randfn(0, 0.3), randfn(0, 0.7))]
			goes_down(at)
	drops(delta)
	if t > WARNS + FALLS + 0.2:
		mood = "sways"
		for shape in fence.get_children(): # one wall without seams
			shape.queue_free()
		fence.add_child(Arena.box_shape(Vector3(WIDE, Arena.FLOOR_H, to_z - from_z), Vector3((x0 + x1) / 2, Arena.FLOOR_H / 2, (from_z + to_z) / 2)))
		arena.clots.soon()
		arena.bounce.due = 0.0

func goes_down(at: Vector2i) -> void:
	var middle: Vector3 = arena.cell_center(at.x, at.y)
	shapes[at].set_deferred("disabled", true)
	arena.map[at] = " "
	arena.grid.set_point_solid(at)
	arena.clings.floor_goes(at)
	arena.only_here(func() -> void: arena.dig(to_global(middle), 1.6))
	if at.x == strip.position.x:
		arena.play("break_row", to_global(middle), randf_range(0.8, 1.15))
		for side: float in [from_z, to_z]: # the parapet over the end of the strip goes along
			if absf(middle.z - side) < Arena.CELL:
				arena.untold(func() -> void: Arena.Holes.Wreck.gap(arena, to_global(Vector3((x0 + x1) / 2, 0, side)), WIDE + 1))
	for e: Arena.Enemy in arena.near(to_global(middle), 1.7):
		if arena.is_ours(e) and Arena.cell_at(e.position) == at and e.rising <= 0 and not e.boss:
			e.unpaid = true
			e.goes_limp()
			e.shove(Vector3(randfn(0, 1), -3, randfn(0, 1)))
	for b: Node in get_tree().get_nodes_in_group("gibs") + get_tree().get_nodes_in_group("bodies").reduce(func(all: Array, e: Arena.Enemy) -> Array: return all + e.parts, []):
		if b is RigidBody3D and Arena.cell_at(b.position) == at:
			b.sleeping = false
	for b: Variant in arena.loose.things.values(): # chairs and sinks
		if is_instance_valid(b) and Arena.cell_at(b.global_position) == at:
			arena.loose.wakes(b)
	var me: CharacterBody3D = arena.player
	if Arena.cell_at(me.position) == at:
		spared = true
		me.add_collision_exception_with(fence)
		if absf(me.position.y - global_position.y) < 1.5 and not me.edge.how and not me.suit:
			catches()
	fence.add_child.call_deferred(Arena.box_shape(Vector3(Arena.CELL, Arena.FLOOR_H, Arena.CELL), middle + Vector3.UP * Arena.FLOOR_H / 2))

# The player's hand gets hold of the nearest rim.
func catches() -> void:
	var me: CharacterBody3D = arena.player
	me.flight.level = arena.level
	var r: Dictionary = me.flight.rim(4.5)
	if r:
		me.flight.take_edge(r)

# The pieces tumble down past the storeys.
func drops(delta: float) -> void:
	for i: int in falling.keys():
		var f: Array = falling[i]
		f[0] += delta
		var at: Vector3 = arena.cell_center(cells[i].x, cells[i].y) + Vector3.DOWN * (Arena.SLAB_H / 2 + 8.0 * f[0] * f[0])
		var size := Vector3(Arena.CELL, Arena.SLAB_H, Arena.CELL) * (1.0 if f[0] < 3.0 else 0.0)
		pieces.multimesh.set_instance_transform(i, Transform3D(Basis.from_euler(f[1] * f[0]), at).scaled_local(size))
		if f[0] > 3.0:
			falling.erase(i)

# Steel groans whenever the halves turn round, and near each other the edges knock.
func groans(was: float) -> void:
	if falling:
		drops(t - was)
	var before := sways(was - 0.1).x - sways(was - 0.2).x
	var now := sways(t).x - sways(t - 0.1).x
	if before * now >= 0:
		return
	var at := to_global(Vector3((x0 + x1) / 2, 0, arena.player.position.z - global_position.z))
	if (sways(was).x - sways(was - 0.1).x) * now <= 0:
		arena.play("close_in" if now < 0 else "walk_apart", at)
		if gap() < 2.7:
			arena.play("edge_grind", at)
	if gap() < 2.7: # so near that the broken edges grind
		arena.player.rattle(0.35)
		for k in 3:
			var there := to_global(Vector3(x0, 0, randf_range(from_z, to_z)))
			arena.only_here(func() -> void: arena.dig(there, 0.7))

# --- The end: the halves come together, and slabs jam in the gap ---

# The floor is cleared. True once everybody can get to the stairs (`floor_cleared` in arena.gd asks, and comes again).
func lets_go() -> bool:
	if mood in ["whole", "jammed"]:
		mood = "jammed" if mood == "whole" else mood # nobody is left who could fight on the halves
		return true
	asked = true
	if mood == "sways" and leads():
		comes_together()
		if arena.coop:
			arena.coop.net.tell("rift", [number, "swings", t])
	return false

func comes_together() -> void:
	if mood != "sways":
		return
	mood = "swings"
	began = 0.0
	start = by
	knocked = false
	arena.play("last_swing", lip())

func swings(delta: float) -> void:
	began += delta
	if falling:
		drops(delta)
	var u := clampf(began / SWINGS, 0, 1)
	by = start.lerp(Vector3(-2.6, 0, 0), smoothstep(0.0, 1.0, u * u)) if not knocked else Vector3(-2.6, 0, 0).lerp(Vector3.ZERO, smoothstep(0.0, 0.7, began - SWINGS))
	arena.player.rattle(0.15 + 0.35 * u)
	if u >= 1 and not knocked:
		knocked = true
		jams()
	if began > SWINGS + 0.8:
		by = Vector3.ZERO
		mood = "jammed"
		rests()
		lights_go(0.0)
		if asked and leads():
			arena.floor_cleared()

# The edges crash together, and what breaks off holds in the gap: from now on that is floor like any other.
func jams(loud := true) -> void:
	arena.hush(get_node_or_null("motor_chasm_air"))
	hollows(false)
	below.hide()
	pieces.hide()
	if line:
		line.hide()
		shine.hide()
	if fence:
		if spared:
			meets()
		fence.queue_free()
		fence = null
	Arena.batch(self, Look.jam(self, Arena.seeded(hash([arena.tower_seed, number, "jam"]))))
	for at in cells:
		shapes[at].set_deferred("disabled", false)
		arena.map[at] = "."
		arena.grid.set_point_solid(at, false)
	arena.bounce.due = 0.0
	if hop:
		lands()
	var me: CharacterBody3D = arena.player
	if me.edge.how in ["over", "hangs"] and absf(me.edge.foot.x - global_position.x - (x0 + x1) / 2) < WIDE: # nobody is crushed: the player is up on the slabs
		var up: Vector3 = me.edge.foot + me.edge.off * 0.6
		me.edge.ends()
		me.position = Vector3(up.x, global_position.y + 0.1, up.z)
	if not loud:
		return
	me.rattle(1.0)
	arena.play("wedged", lip())
	arena.only_here(func() -> void:
		for k in 9:
			arena.dig(to_global(Vector3((x0 + x1) / 2 + randfn(0, 1), 0, lerpf(from_z, to_z, (k + 0.5) / 9))), 2.2))

# A floor the player comes back to: the slabs have held.
func is_over() -> void:
	mood = "jammed"
	jams.call_deferred(false)

# --- The player jumps ---

# Space near the gap, on the way to the other half. True if the jump begins here: over, or so far that a hand gets hold of the other rim. Otherwise the player jumps as anywhere, and the
# near rim catches the player (edge.gd).
func leaps() -> bool:
	var me: CharacterBody3D = arena.player
	if mood not in ["sways", "swings"] or hop or absf(me.position.y - global_position.y) > 0.6:
		return false
	var here: float = me.position.x - global_position.x
	var out := 1.0 if here < (x0 + x1) / 2 else -1.0
	var room := (x0 - here) * out if out > 0 else here - x1
	var fast := me.velocity.x * out
	if room < -0.3 or room > 1.9 or fast < 1.8 or me.position.z < global_position.z + from_z or me.position.z > global_position.z + to_z:
		return false
	var lacks: float = room + gap() - fast * 2 * me.JUMP / me.GRAVITY - REACH
	if lacks > SHORT or not me.holds.take("leap", self):
		return false
	arena.hud.did("leaped")
	hop = {out = out, speed = fast, up = me.JUMP, t = 0.0, short = lacks > 0, z = me.velocity.z}
	me.collision_mask = me.MEETS & ~Arena.FENCE
	me.stamina -= 0.06 * float(me.sprinting)
	me.body.speed.y -= 1.1
	me.arms.speed.y -= 1.2
	arena.play("rift_push")
	return true

# Over the gap the player moves as fast as the player sees: the wider the gap looks, the slower in the game's own places.
func flies(delta: float) -> void:
	var me: CharacterBody3D = arena.player
	hop.t += delta
	hop.up -= me.GRAVITY * delta
	var here: float = me.position.x - global_position.x
	var over := here > x0 + RIM and here < x1 - RIM
	var low: float = me.position.y - global_position.y
	if hop.t > 0.25 and me.is_on_floor() and not over:
		lands()
		me.body.speed.y -= 1.6
		me.rattle(0.35)
		arena.play("rift_heel", me.position)
		return
	if low < -0.25 and (over or hop.short) and (absf(here - (x1 if hop.out > 0 else x0)) < 0.5 or low < -1.6):
		lands()
		catches()
		return
	if hop.t > 2.5:
		lands()
		return
	me.dragged = Vector3(hop.out * hop.speed * ((WIDE - 2 * RIM) / maxf(gap() - 2 * RIM, 0.3) if over else 1.0), hop.up, hop.z * 0.8)

func lands() -> void:
	var me: CharacterBody3D = arena.player
	me.dragged = Vector3.ZERO
	me.velocity = Vector3(hop.out * minf(hop.speed, 6) * 0.7, 0, hop.z * 0.5)
	me.collision_mask = me.MEETS
	hop = {}
	me.holds.end("leap")

# Something stronger wants the player in the middle of the jump (holds.gd).
func let_go() -> void:
	if hop:
		var here: float = arena.player.position.x - global_position.x
		lands()
		if here > x0 and here < x1:
			catches.call_deferred()

# --- What the player aims at ---

# A shot from the player's eyes: [from, which way, how far] for each part of the way. Behind the gap everything is drawn elsewhere, so the shot goes on where the player sees the shot.
func bends(from: Vector3, dir: Vector3, reach: float) -> Array:
	var here := from.x - global_position.x
	var out := signf(dir.x)
	if not is_open() or absf(dir.x) < 0.01 or by.length() < 0.02 or here > x0 + RIM and here < x1 - RIM or (here <= x0 + RIM) != (out > 0):
		return [[from, dir, reach]]
	var edge := x0 + RIM if out > 0 else x1 - RIM
	var first := (edge - here) * out / absf(dir.x)
	var then := first + (gap() - 2 * RIM) / absf(dir.x)
	if first >= reach or then < first:
		return [[from, dir, reach]]
	var a := from + dir * first
	var b := from + dir * then - by * out
	return [[from, dir, first], [a, (b - a).normalized(), a.distance_to(b)], [b, dir, maxf(reach - then, 0.1)]]

# --- Friends ---

# The leader says when the floor cracks and when the halves come together. All the rest is worked out from the clock, the same on every machine.
func hear(v: Array) -> void:
	if not Arena.Coop.fits(v, [TYPE_INT, TYPE_STRING, TYPE_FLOAT]) or v[0] != number or not is_here():
		return
	if v[1] == "goes" and mood == "whole":
		begins()
	elif v[1] == "swings" and mood in ["falls", "sways"]:
		mood = "sways"
		t = clampf(v[2], WARNS, 9999)
		comes_together()

func about() -> Array:
	return [mood, t, began]

# For a friend who comes in the middle.
func joins(v: Variant) -> void:
	if not v is Array or not Arena.Coop.fits(v, [TYPE_STRING, TYPE_FLOAT, TYPE_FLOAT]) or v[0] == mood or mood != "whole":
		return
	if v[0] == "jammed":
		is_over()
		return
	begins()
	t = clampf(v[1], 0, 9999)
	if v[0] in ["falls", "sways", "swings"]:
		t = maxf(t, WARNS)
		opens()
		falls(0.0)
		if v[0] == "swings":
			mood = "sways"
			comes_together()
			began = clampf(v[2], 0, SWINGS - 0.1)

# --- Enemies ---

# The way across for an enemy whose prey is on the other half, or null (`find_way` in enemy.gd). Nobody is ever stuck there: an enemy who has waited long enough jumps.
func finds(e: Arena.Enemy, target: Vector3) -> Leap:
	if not is_open() or e.rising > 0 or e.health <= 0 or e.kind not in WHO or not arena.is_ours(e) or arena.over:
		return null
	var here := e.position.x - global_position.x
	var there := target.x - global_position.x
	if here > x0 and here < x1 or (here < x0) == (there < (x0 + x1) / 2):
		return null
	return Leap.new(self, e, 1.0 if here < x0 else -1.0)

# An enemy runs up to the edge, waits until the other half is near, and jumps. Crawlers go along a pipe. The same four functions as in burrow.gd, because an enemy has one such errand.
class Leap extends RefCounted:
	const UP := 5.6 # metres a second, up
	var rift: Node3D
	var me: CharacterBody3D
	var out := 1.0
	var z := 0.0 # where the enemy jumps
	var crawls := false
	var inside := false # in the air, or on the pipe
	var waited := 0.0
	var t := 0.0
	var from := Vector3.ZERO
	var time := 0.8
	var short := false

	func _init(of: Node3D, e: CharacterBody3D, which: float) -> void:
		rift = of
		me = e
		out = which
		crawls = e.crawling
		var by_z: Array = rift.pipes.duplicate()
		by_z.sort_custom(func(a: float, b: float) -> bool: return absf(a + rift.global_position.z - me.position.z) < absf(b + rift.global_position.z - me.position.z))
		z = by_z[0] if crawls else clampf(me.position.z - rift.global_position.z + randf_range(-1.5, 1.5), rift.from_z + 1, rift.to_z - 1)

	func edge() -> Vector3:
		return rift.global_position + Vector3(rift.x0 - 0.5 if out > 0 else rift.x1 + 0.5, 0, z)

	# On the way to the edge: where to go, or null when there is no reason any more.
	func leads(delta: float) -> Variant:
		var prey: Vector3 = rift.arena.player.position
		if not rift.is_open() or (prey.x - rift.global_position.x - (rift.x0 + rift.x1) / 2) * out < 0 or me.crawling != crawls:
			ends()
			return null
		var to := (edge() - me.position) * Vector3(1, 0, 1)
		waited += delta
		if to.length() > 0.45 and waited < 10:
			return to.normalized()
		var wide: float = rift.gap()
		var most: float = rift.ENEMY.get(me.kind, rift.ENEMY.jumps)
		if not crawls and wide > most and waited < rift.ENEMY.waits:
			return Vector3.ZERO
		inside = true
		t = 0.0
		from = me.position
		time = 4.5 if crawls else 0.5 + 0.075 * wide
		short = not crawls and (wide > most or randf() < rift.ENEMY.dares)
		rift.arena.play("pipe_nails" if crawls else "other_side", me.position, me.throat)
		return Vector3.ZERO

	# In the air. True as long as the leap has the enemy.
	func step(delta: float) -> bool:
		if not inside:
			return false
		t += delta
		var u := t / time
		var far: float = rift.WIDE + 1.4
		me.velocity = Vector3.ZERO
		me.position = Vector3(from.x + out * far * u, from.y + (0.0 if crawls else UP * t - UP / time * t * t) - (0.12 if crawls and u > 0.1 and u < 0.9 else 0.0), from.z)
		me.rotation.y = lerp_angle(me.rotation.y, atan2(-out, 0.0), 0.3)
		me.gaze = 0.0
		me.unseen = 0.0
		me.shamble((2.4 if not crawls else 1.0) * delta)
		if crawls and int((t - delta) * 2) < int(t * 2):
			rift.arena.play("pipe_nails", me.position, randf_range(0.82, 1.17))
		if short and u > 0.62: # too far
			var cry = rift.arena.play("missed_side", me.position, me.throat)
			if cry:
				cry.create_tween().tween_property(cry, "global_position", me.position + Vector3.DOWN * 35, 1.5)
			ends()
			me.unpaid = true
			me.goes_limp()
			me.shove(Vector3(out * 2.5, -1.5, 0))
		elif u >= 1:
			ends()
			me.jolt += Vector3(0.35, 0, 0)
			rift.arena.play("rift_heel", me.position, me.throat, -4)
		return true

	func ends() -> void:
		if me.burrow == self:
			me.burrow = null
		inside = false
