extends Node3D
# THE FALLEN SKYSCRAPER (issue 84, number 10), a job on one floor of a run: the tower next door cracks, goes dark, leans over and gets stuck against the edge of
# the player's floor. The slam tears the parapet out, and behind the gap lies a storey of broken offices that slants up and away: a real place, `LONG` metres deep,
# and behind the wreckage at the end of the real place thousands of enemies that are only a picture (throng.gd). Real enemies climb out of the mass and run down onto the floor.
# The player holds the bridge for `HOLDS` seconds, or goes in and shoots three burning gas pipes. Then the bridge groans for `FLEES` seconds,
# tears off and falls into the street with everybody on the bridge. What all of that looks like is in bridge_look.gd.
# Seconds (`t`): 0 the first crack, 6 the tower breaks and leans, 11 the slam, 13.6 the first enemies.
# `shares` of the job (goals.gd) is everything friends have to know: how far the fall is, how long the bridge has held, how much of each pipe is gone, how far the end is.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/bridge_look.gd")
const Wreck := preload("res://game/wreck.gd")
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.DOWN] # where a tower stands that may fall (city.gd)
const FROM := 8 # the floors where the tower may fall: the first open floor in between, nearly always 8 or 9 (`turn_of` in floors.gd)
const TO := 29
const CELLS := 4 # so wide is the gap
const LEAN := deg_to_rad(11.0) # how far the tower leans in the end, and so how steep the bridge is
const LONG := 26.0 # metres that everybody can walk into the bridge
const HALF := 4.0 # and half of the width
const WAITS := 7.0 # seconds of an ordinary floor before the first crack
const BREAKS := 6.0
const SLAMS := 11.0
const COMES := 2.6 # seconds from the slam to the first enemy
const HOLDS := 90.0
const FLEES := 7.0
const FALL := 0 # what each share is
const HOLD := 1
const PIPE := 2 # the first of three
const PIPES := 3
const FLEE := 5
const HITS := [0.04, 0.34] # the share of a pipe that one hit takes, at least and at most
const TOUGH := 520.0 # damage that a pipe takes
const EVERY := 21.0 # seconds from one rush of the crowd to the next,
const RUSHES := 8.0 # and how long a rush lasts
const GAPS := [0.4, 0.3, 0.23, 0.18] # seconds from one enemy to the next in the first rush, the second, the third and the last
const CALM := 0.7 # and between the rushes. With 0.9 and 0.4 a bot with a rifle held the bridge without a scratch, on two towers (2026-12-29)
const WALLS := [[6.0, -4.0, 0.6], [13.0, -0.8, 4.0], [19.5, -4.0, 1.0]] # walls across the bridge: how deep in, and from where to where. Beside each wall is the way through, and behind each wall a pipe
const ON := "=" # a cell of the bridge on the map: neither floor nor nothing

var goal: Node3D # goals.gd
var arena: Node3D
var site := {} # {way, cell, at}: which side, the first cell of the gap, and the middle of the gap on the edge, as the floor sees the gap
var out := Vector3.LEFT # away from the floor
var across := Vector3.BACK
var place := Node3D.new() # the offices: x across, y up from the slanted floor, z into the bridge
var body: StaticBody3D # and whatever is solid there
var look: Look
var clock := 0.0
var t := -1.0 # seconds since the first crack
var flees := -1.0 # seconds since the bridge began to give
var torn := -1.0 # and since the bridge tore off
var gate: StaticBody3D # the invisible fence across the gap, once the bridge is gone
var mass: StaticBody3D # where shots into the crowd end
var clears := false # the floor is over, and only waits until the tower is down

# --- Which floor, and where ---

static var fits := {} # [tower, floor]: whether the floor has a side for the bridge. Drawing a map takes long

# Once in a run: the first open floor in between with a straight side towards one of the two towers.
static func is_due(tower: int, n: int) -> bool:
	if n < FROM or n > TO or not may_be(tower, n):
		return false
	for k in range(FROM, n):
		if k not in Floors.picked and may_be(tower, k) and has_side(tower, k):
			return false
	return has_side(tower, n)

static func may_be(tower: int, n: int) -> bool:
	return n % Arena.BOSS_EVERY != 0 and Floors.turn_of(tower, n)[0] == "open" and not Floors.hoisted(tower, n) and not Floors.slabbed(tower, n) and not Floors.falls(tower, n) and Floors.usual_plan(tower, n) != "railway"

static func has_side(tower: int, n: int) -> bool:
	if [tower, n] not in fits:
		fits[[tower, n]] = not find(Floors.generate(tower, n)).is_empty()
	return fits[[tower, n]]

# The floor of this tower with the bridge, or 0. For the console.
static func floor_of(tower: int) -> int:
	for n in range(FROM, TO + 1):
		if n not in Floors.picked and is_due(tower, n):
			return n
	return 0

# The outermost side of the floor, or the tower would come down on another part of the floor. Four cells in a row, as near to the middle of the tower as possible.
# Only the map counts: a friend who joins floors later knows only the map (`was_here`), and what is for sale keeps out of the way (`add_shops` in builder.gd).
static func find(plan: Dictionary) -> Dictionary:
	var best := {}
	var least := INF
	for way in SIDES:
		var along := Vector2i(absi(way.y), absi(way.x))
		var rim := -999
		for c: Vector2i in plan:
			if plan[c] != " ":
				rim = maxi(rim, c.x * way.x + c.y * way.y)
		for c: Vector2i in plan:
			if c.x * way.x + c.y * way.y != rim:
				continue
			var cost := absf((c.x * along.x + c.y * along.y + CELLS / 2.0) - (Arena.COLS if along.x else Arena.ROWS) / 2.0) + (0.0 if way == SIDES[0] else 5.0) # the moon shines on the first of the two
			for i in CELLS:
				for deep in 3:
					var at := c + along * i - way * deep
					var what: String = plan.get(at, " ")
					cost += INF if what not in (".c" if deep == 0 else ".cS#") or Floors.near_stairs(at) else {"." : 0.0, "#": 14.0}.get(what, 4.0)
			if cost < least:
				least = cost
				best = {way = way, cell = c, at = Vector3(c.x + (CELLS / 2.0 if along.x else float(way.x > 0)), 0, c.y + (CELLS / 2.0 if along.y else float(way.y > 0))) * Arena.CELL}
	return best

func setup(from: Node3D, plan: Dictionary, taken: Dictionary) -> void:
	goal = from
	arena = goal.arena
	name = "bridge"
	site = find(plan)
	out = Vector3(site.way.x, 0, site.way.y)
	across = Vector3(absi(site.way.y), 0, absi(site.way.x))
	for c in cells(-3, 0):
		taken[c] = Vector2i.ZERO # nothing else goes there
	var into := out * cos(LEAN) + Vector3.UP * sin(LEAN)
	var up := Vector3.UP * cos(LEAN) - out * sin(LEAN)
	place.transform = Transform3D(Basis(up.cross(into), up, into), site.at)
	place.hide()
	add_child(place)
	look = Look.new()
	look.bridge = self
	add_child(look)

# The cells in front of the gap (less than 0) or on the bridge, so many cells deep.
func cells(from: int, to: int) -> Array[Vector2i]:
	return cells_of(site, from, to)

static func cells_of(gap: Dictionary, from: int, to: int) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	var along := Vector2i(absi(gap.way.y), absi(gap.way.x))
	for deep in range(from, to):
		for i in CELLS:
			all.append(gap.cell + along * i + gap.way * (deep + 1))
	return all

# --- The clock ---

func leads() -> bool:
	return goal.leads()

# Whether everybody can walk into the bridge.
func is_open() -> bool:
	return t >= SLAMS and torn < 0

# Whether the bridge has the turn (stage.gd).
func is_busy() -> bool:
	return t >= 0 and torn < 5

func _physics_process(delta: float) -> void:
	if arena.goal != goal or arena.over:
		return
	if t < 0:
		if arena.wave != goal.number or arena.next:
			return
		clock += delta
		look.prepare()
		if goal.shares[FALL] > 0: # a friend has seen the first crack, or the player was here before and fell down a floor
			begins()
			t = goal.shares[FALL] * SLAMS
			if t >= SLAMS:
				recalls()
		elif leads() and not goal.done and clock > WAITS and arena.timer < arena.rush.STOPPED and arena.stage.free_for("bridge") and (arena.alive <= 6 or clock > 40) and not arena.is_awed():
			begins()
		return
	var before := t
	t += delta
	if t < SLAMS:
		if not goal.done:
			goal.shares[FALL] = clampf(t / SLAMS, 0.001, 0.999)
		if t > BREAKS - 1:
			arena.timer = maxf(arena.timer, 0.6) # nobody comes, everybody looks
	elif before < SLAMS:
		slams()
	if is_open():
		plays(delta)
	if clears and is_open():
		tears()
	if torn >= 0:
		torn += delta
		if torn >= 5.5 and torn - delta < 5.5:
			arena.play("tower_below", arena.player.camera.global_position + out * 6 + Vector3.DOWN * 5)
		if clears and is_down():
			clears = false
			arena.floor_cleared()
	look.step(delta, before)

# Whether nothing of the tower is left where the next floor comes down (`floor_cleared` in arena.gd).
func is_down() -> bool:
	return t < 0 or torn > 5

func begins() -> void:
	t = 0.0
	goal.shares[FALL] = maxf(goal.shares[FALL], 0.001)
	if is_instance_valid(arena.mast): # an old crane may stand where the tower falls
		arena.mast.goes = true
	look.begins()

# For a friend who comes later in the run: of the tower only the stump is left.
static func was_here(of: Node3D, n: int) -> void:
	for k in range(FROM, mini(n, TO + 1)):
		if k not in Floors.picked and is_due(of.tower_seed, k):
			var way: Vector2i = find(Floors.generate(of.tower_seed, k)).way
			Look.stands(of.city, of.city.tops[of.city.beside[way]], true, Arena.floor_y(k) - Look.CUT * cos(LEAN))

# In the middle of the job: the tower lies there already.
func recalls() -> void:
	t = SLAMS + COMES
	look.lies()
	opens(false)
	if goal.shares[FLEE] > 0:
		gives()

# --- The slam ---

func slams() -> void:
	goal.shares[FALL] = 1.0
	opens(true)
	look.slams()
	var me: CharacterBody3D = arena.player
	var ground: float = global_position.y
	arena.play("office_slam", me.camera.global_position + out * 6)
	arena.play("under_footings")
	me.rattle(2.2)
	me.neck.speed += Vector3(-2.6, randf_range(-0.8, 0.8), 1.4) * arena.hud.movement.value
	if me.edge.hangs() and me.edge.off.dot(out) > 0.9 and absf((me.edge.eyes - middle()).dot(across)) < Look.WIDE / 2: # right where the tower comes down: the slam throws the player back up onto the floor
		me.edge.let_go()
		me.hurt(20, me.position + out)
		me.velocity += Vector3.UP * 3 - out * 6
		me.edge.yours()
	arena.rush.dip = 1.0
	arena.city.bolt.dip()
	if me.is_on_floor() and me.edge.how == "" and not me.down and not me.suit: # the floor jumps
		var near := 1 - clampf(absf((me.position - middle()).dot(out)) / 16, 0, 1)
		me.velocity += Vector3.UP * (2.4 + 2.0 * near) - out * 7.0 * near * float(absf((me.position - middle()).dot(across)) < HALF + 3)
		me.edge.yours()
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and e.rising <= 0 and e.position.y < ground + 2:
			arena.later.append([e.get_instance_id(), "launch", [-out, randf_range(2.5, 6)]] if randf() < 0.6 else [e.get_instance_id(), "stagger", [-out, 6.0]])
	arena.hud.announce("HOLD THE BRIDGE\nor shoot the three gas pipes inside", true)

# The parapet and the fence are gone across the gap, and whatever stood there. flies: the player sees all of that happen.
func opens(flies: bool) -> void:
	var wide := CELLS * Arena.CELL
	var from: Vector3 = arena.level.position + site.at
	Wreck.gap(arena, from + out * 0.3, wide, flies)
	var axis := 0 if across.x else 2
	for root: Node3D in [arena.level, Wreck.patches(arena)]:
		var fence: Node = root.get_node_or_null("solid%d" % Arena.FENCE)
		for shape: CollisionShape3D in fence.get_children() if fence else []:
			var size: Vector3 = shape.shape.size
			var off: Vector3 = site.at - shape.position
			if shape.disabled or absf(off[2 - axis]) > 0.7 or absf(off[axis]) > size[axis] / 2 or size[axis] < wide - 0.1:
				continue
			shape.disabled = true
			for side: int in [-1, 1]:
				var ends := [off[axis] + side * wide / 2, side * size[axis] / 2]
				if absf(ends[1] - ends[0]) > 0.05 and (ends[1] - ends[0]) * side > 0:
					var part := size
					part[axis] = absf(ends[1] - ends[0])
					var at := shape.position
					at[axis] += (ends[0] + ends[1]) / 2
					arena.box(Wreck.patches(arena), at, part, null, Arena.FENCE)
			break
	for c in cells(-3, 0):
		if arena.map.get(c) == "c":
			arena.only_here(arena.breaks.break_crate.bind(c, -out))
		arena.spawns = arena.spawns.filter(func(s: Vector3) -> bool: return arena.cell_of(s) != c)
	for c in cells(0, int(LONG / Arena.CELL)):
		arena.map[c] = ON
	body.collision_layer = Arena.WORLD
	arena.rare.clear() # who is on wings doesn't come out of an office
	place.show()

func middle() -> Vector3:
	return to_global(site.at)

# --- The fight ---

func plays(delta: float) -> void:
	var s: Array[float] = goal.shares
	if flees < 0:
		if leads():
			s[HOLD] = minf(s[HOLD] + delta / HOLDS, 1)
		if arena.timer < arena.rush.STOPPED:
			arena.timer = maxf(arena.timer, 0.3) if t < SLAMS + COMES else minf(arena.timer, GAPS[mini(int((t - SLAMS - COMES) / EVERY), GAPS.size() - 1)] if rushing() else CALM)
		if leads() and (s[HOLD] >= 1 or pipes() == PIPES) or not leads() and s[FLEE] > 0:
			gives()
		if leads() and rushing() and s[HOLD] > 0.2 and fmod(t - SLAMS - COMES, EVERY) < delta: # and with every rush but the first a brute
			arena.rare.assign(["brute"])
			if not arena.carriers.came: # what the floor has for the player comes over the bridge too
				arena.carriers.asked = arena.carriers.brings(arena.wave)
				arena.carriers.came = true
	else:
		arena.timer = maxf(arena.timer, 0.6)
		var before := flees
		flees += delta
		s[FLEE] = clampf(flees / FLEES, 0.001, 0.98)
		var left := ceili(FLEES - flees)
		if left != ceili(FLEES - before) and left > 0:
			arena.play("office_lock", deep_in(6.0), 0.74 + 0.08 * left, 4 - left)
			arena.player.rattle(1.0)
		if flees >= FLEES:
			tears()
			return
	hears()
	keeps_out(delta)
	var me: CharacterBody3D = arena.player
	if me.edge.how == "" and not (me.suit and me.suit.over.falls()) and is_on_bridge(me.position) and seen(me.position).y < -1.5: # through a hole in the floor, in the iron coffin too
		drops(me)
	if arena.city.kaboom.sweeping():
		if flees < 0:
			gives()
		flees = maxf(flees, FLEES - 0.5)

# The mass is never still, and roars when the crowd rushes.
func hears() -> void:
	var into := t - SLAMS - 0.8
	if into < 0:
		return
	var wave := minf(into / EVERY, 4)
	var swell := smoothstep(RUSHES + 1, RUSHES - 1, fmod(into, EVERY))
	arena.sounds.engine(self, "office_mass", 0.81 + 0.04 * wave + 0.09 * swell, -5 + wave + 6 * swell, deep_in(LONG * 0.84, 0, 1.5))
	if fmod(into, EVERY) < 1.0 / 60:
		arena.play("office_wave", deep_in(LONG * 0.6), 0.9 + 0.05 * wave, wave)
		arena.player.rattle(0.6)
	elif fmod(into, 2.9) < 1.0 / 60:
		arena.play("office_stamp", deep_in(randf_range(8, 20)), randf_range(0.77, 1.16), wave)

func pipes() -> int:
	return goal.shares.slice(PIPE, PIPE + PIPES).filter(func(v: float) -> bool: return v >= 1).size()

# The crowd comes in rushes.
func rushing() -> bool:
	return fmod(maxf(t - SLAMS - COMES, 0), EVERY) < RUSHES

# How many real enemies may be about.
func many() -> int:
	return mini(6 + arena.wave / 4 + 8 * int(rushing()) + (3 if arena.coop else 0), Arena.CROWD - 2) if is_open() else 0

func deep_in(z: float, x := 0.0, high := 0.0) -> Vector3:
	return place.global_transform * Vector3(x, high, z)

# Where that place is on the bridge: x across, y over the slanted floor, z how deep in.
func seen(at: Vector3) -> Vector3:
	return place.global_transform.affine_inverse() * at

func holds(at: Vector3, front := 0.0) -> bool:
	if not is_open():
		return false
	var p := seen(at)
	return p.z > front and p.z < LONG + 2 and absf(p.x) < HALF + 0.5 and p.y > -3 and p.y < 5

# For the way of everybody who walks (`path` in arena.gd): a walker on the bridge is in the gap, as far as the map knows.
func mouth(at: Vector3) -> Vector3:
	return middle() - out + across * clampf((at - middle()).dot(across), -HALF + 0.5, HALF - 0.5) if holds(at) else at

# Around the walls across the bridge: which way, or null if nothing is in between.
func leads_past(e: Node3D) -> Variant:
	if not is_open():
		return null
	var from := seen(e.position)
	var to := seen(arena.player.position)
	if from.z < -1.5 or from.z > LONG + 1 or absf(from.x) > HALF + 0.5 or from.y > 4 or from.y < -2:
		return null
	var down := to.z < from.z
	for k in range(WALLS.size() - 1, -1, -1) if down else range(WALLS.size()):
		var w: Array = WALLS[k]
		if (w[0] < from.z + 0.3 and w[0] > to.z) if down else (w[0] > from.z - 0.3 and w[0] < to.z):
			var gap: float = (w[2] + HALF) / 2 if w[1] <= -HALF else (w[1] - HALF) / 2
			var past := 0.8 if absf(from.x - gap) < 1.1 else -0.9
			var way := place.global_basis * Vector3(gap - from.x, 0, w[0] - from.z + (-past if down else past))
			return (way * Vector3(1, 0, 1)).normalized()
	return null

# Out of the mass: where the next enemy climbs over the wreckage at the end.
func way_in() -> Dictionary:
	var at := deep_in(LONG - 1.8, randf_range(-2.6, 2.6), 1.0)
	return {at = at, how = {how = "bridge", at = at}}

func lets_out(e: Node3D, at: Vector3) -> void:
	e.position = at
	e.ground = arena.floor_y(arena.wave)
	e.rising = 0.0
	e.storms = e.kind not in Arena.Enemy.ROBED
	e.pacing = 1.45
	e.zest = 1.3
	e.pacing_left = INF
	e.rotation.y = atan2(out.x, out.z)
	e.velocity = -out * 3.5

# Nobody gets through the mass: a hundred hands hold on to the player, and push.
func keeps_out(_delta: float) -> void:
	var me: CharacterBody3D = arena.player
	if me.down or me.edge.how or not holds(me.position, LONG - 3.6):
		return
	if fmod(t, 0.7) < _delta:
		me.velocity -= out * 7 + Vector3.DOWN * 1.5
		me.edge.yours()
		me.hurt(12, deep_in(LONG, 0, 1.2))
		arena.play("office_stamp", me.position + out + Vector3.UP, randf_range(0.8, 1.1), 3)

# --- The pipes ---

# A shot or a blow of the player has met something.
func shot(what: Object, at: Vector3, damage: float) -> void:
	if is_instance_valid(what) and what.has_meta("pipe"):
		strain(what.get_meta("pipe"), clampf(damage / TOUGH, HITS[0], HITS[1]), at)

# A shot into the mass: blood, and one body goes down.
func bleeds(at: Vector3, dir: Vector3) -> void:
	arena.spray(at, (-dir + Vector3.UP * 0.5).normalized(), 1.7)
	arena.play("office_hit", at, randf_range(0.85, 1.1))
	var p := seen(at)
	look.throng.blast(p + Vector3.BACK * randf_range(0, 2), 0.7)

func shock(at: Vector3, reach: float, share := 1.0) -> void:
	if not is_open():
		return
	for k in PIPES:
		var pipe := look.pipe_at(k)
		if pipe.distance_to(at) < reach + 0.6:
			strain(k, 0.5 * share, pipe)
	look.throng.blast(seen(at), reach)

func strain(k: int, share: float, at: Vector3) -> void:
	var i := PIPE + k
	if not is_open() or flees >= 0 or k not in range(PIPES) or goal.shares[i] >= 1:
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("pipe", [goal.number, k, share])
	goal.shares[i] = minf(goal.shares[i] + share, 1.0)
	look.sparks(k, at)
	if goal.shares[i] >= 1:
		bursts(k)

# The gas goes up, and every enemy beside the pipe goes along.
func bursts(k: int) -> void:
	var at := look.pipe_at(k)
	if not arena.quiet:
		arena.blast(at, 4.2, 260, true, "")
	arena.hud.announce("GAS PIPE %d OF %d" % [pipes(), PIPES] if pipes() < PIPES else "RUN! THE BRIDGE IS COMING DOWN", true)
	arena.play("pipe_flash", at)
	arena.player.rattle(1.4)

# --- The end ---

# The bridge groans. Everybody on the bridge has a few seconds.
func gives() -> void:
	if flees >= 0:
		return
	flees = goal.shares[FLEE] * FLEES # more than 0 on a friend's machine
	goal.shares[FLEE] = maxf(goal.shares[FLEE], 0.001)
	look.gives()
	arena.play("frame_bend", deep_in(5.0), 0.69, 4)
	arena.player.rattle(1.6)
	if goal.shares[HOLD] >= 1:
		arena.hud.announce("THE BRIDGE GIVES UNDER THE WEIGHT\nget off the bridge", true)

func tears() -> void:
	torn = 0.0
	flees = FLEES
	body.collision_layer = 0
	var whole := place.global_transform * AABB(Vector3(-HALF - 0.5, -0.5, 1), Vector3(HALF * 2 + 1, 5.5, LONG))
	arena.breaks.let_fall(whole, Vector3.ZERO, true, global_position.y - Arena.FLOOR_H) # the dead, blood and arrows, which would hang in the air
	for c in cells(0, int(LONG / Arena.CELL)):
		if arena.area.has_point(c): # every cell of the area is on the map (off_edge in ways.gd asks without looking first)
			arena.map[c] = " "
		else:
			arena.map.erase(c)
	gate = StaticBody3D.new()
	gate.collision_layer = Arena.FENCE
	gate.add_child(Arena.box_shape(across * CELLS * Arena.CELL + out.abs() * Arena.PARAPET_W + Vector3.UP * Arena.FLOOR_H, site.at + out * Arena.PARAPET_W / 2 + Vector3.UP * Arena.FLOOR_H / 2))
	add_child(gate)
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if is_on_bridge(e.position) and arena.is_ours(e):
			e.collision_mask &= ~Arena.FENCE
			e.unpaid = true
			if e.parts.is_empty() and not e.boss:
				e.goes_limp()
				e.shove(Vector3.DOWN * 3 + out * randf_range(0, 2))
	for coffin in arena.get_tree().get_nodes_in_group("drones"): # an iron coffin without the player
		if coffin is Arena.Player.Kit.Mech and coffin.mood == "open" and is_on_bridge(coffin.position):
			coffin.over.goes(rim(coffin.position), Vector3.DOWN * 2)
	look.tears()
	arena.hush(get_node_or_null("motor_office_mass"))
	arena.hush(get_node_or_null("motor_office_fire"))
	for pipe: Dictionary in look.pipes:
		arena.hush(pipe.node.get_node_or_null("motor_pipe_jet"))
	arena.play("office_drop", middle())
	arena.player.rattle(2.0)
	var me: CharacterBody3D = arena.player
	if is_on_bridge(me.position) and me.edge.how == "":
		drops(me)
	if leads():
		goal.finish()

func is_on_bridge(at: Vector3) -> bool:
	var p := seen(at)
	return p.z > 0.4 and p.z < LONG + 4 and absf(p.x) < HALF + 1 and p.y > -4 and p.y < 6

# The edge of the floor nearest to that place on the bridge, as `find` in edge.gd says what an edge is like.
func rim(at: Vector3) -> Dictionary:
	var foot := middle() + across * clampf((at - middle()).dot(across), -HALF + 0.6, HALF - 0.6)
	return {foot = foot, high = 0.0, deep = 0.0, pane = -1, off = out, side = site.way, no = 0, cell = arena.cell_of(foot - out)}

# The player falls with the bridge, out there where nothing is to hold on to. The rest is an ordinary fall (last.gd, and overboard.gd in the iron coffin), and the zipline hook helps.
func drops(me: CharacterBody3D) -> void:
	var e := rim(me.position)
	if me.suit:
		me.suit.over.goes(e, Vector3.DOWN * 2)
		return
	me.position.y = e.foot.y + 0.02
	if me.down: # a player on the back slides down onto the floor with the last jolt
		me.position = e.foot - out * 2.2 + Vector3.UP * 0.05
	elif me.edge.goes(e, "bridge"):
		me.edge.lets_go()
	else: # both hands are busy
		me.position = e.foot - out * 1.5

# --- What the player is told ---

func line() -> String:
	if t < 0:
		return ""
	if t < SLAMS:
		return "THE TOWER NEXT DOOR IS FALLING"
	if flees >= 0:
		return "GET OFF THE BRIDGE  %d" % maxi(ceili(FLEES - flees), 0)
	return "HOLD THE BRIDGE  %d     OR SHOOT THE GAS PIPES  %d OF %d" % [ceili((1 - goal.shares[HOLD]) * HOLDS), pipes(), PIPES]

func share() -> float:
	return goal.shares[FALL] if t < SLAMS else 1 - flees / FLEES if flees >= 0 else maxf(goal.shares[HOLD], (goal.shares[PIPE] + goal.shares[PIPE + 1] + goal.shares[PIPE + 2]) / PIPES)

func next_place() -> Variant:
	if t >= 0 and t < SLAMS - 1:
		return [middle() + out * 12 + Vector3.UP * 7, "THE TOWER", 3.0]
	if not is_open() or flees >= 0:
		return null
	var best: Variant = null
	for k in PIPES:
		if goal.shares[PIPE + k] < 1 and (best == null or look.pipe_at(k).distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [look.pipe_at(k) + Vector3.UP * 0.5, "GAS PIPE", 3.0]
	return best
