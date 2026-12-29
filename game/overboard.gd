extends RefCounted
# The iron coffin goes over the edge of the tower (the user, 2026-12-29), wherever a person could: the coffin walks off where the parapet is gone, jumps over the
# parapet, dashes through the parapet, or is pushed by a big blow, a KABOOM, a crowd or a floor that leans. How the way down goes (`how`):
#   teeters  one foot is over the edge. The coffin tips slowly, and walking back in saves the player
#   shaft    down a hole inside the tower. The coffin lands on the walkway or on the floor below
#   falls    past the tower with the player inside, and into the street (`lies`). That is the end of the run
#   kicks    with a zipline hook F kicks the door open, the player is out in the air, and the rest is the hook's (hook.gd)
#   empty    the coffin without a player: down into the street with a far thud and a fire
# While the coffin falls, the player's own place waits at the edge like in edge.gd, so paths, shops, light and friends work as ever. Only the player's eyes fall.

const Arena := preload("res://game/arena.gd")
const Facade := preload("res://game/facade.gd")
const Wreck := preload("res://game/wreck.gd")
const FLAT := Vector3(1, 0, 1)
const NEAR := 0.95 # metres from the middle of the coffin to where the floor ends, when the coffin meets the edge
const SIDE := 0.8 # the gap has to be so wide to both sides
const TEETERS := 0.95 # seconds until the coffin has tipped too far
const BACK := 2.6 # and how much faster the coffin stands up again when the player walks back in
const TIPS := 0.36 # radians
const REELS := 0.3 # of the teetering is over already when a blow has pushed the coffin
const MEANT := 0.5 # how much the player has to look out over the parapet for a dash to carry the coffin out: the cosine of 60 degrees
const REACH := 1.9 # metres from the edge, within which a KABOOM or a big explosion takes the coffin over
const SHOVED := 0.85 # seconds a blow goes on pushing
const CROWD := 4 # so many enemies behind the coffin push the coffin towards an open edge
const HOPS := 0.37 # and as far up a dash goes, over the kerb of a shaft
const CLEARS := 1.15 # metres the coffin has to be up, to get over a railing
const LASTS := [3.9, 4.8] # seconds to the street: from the first floors, and from far up
const LONGER := 0.9 # more, with a hook: the coffin scrapes down the wall first
const GETS_FASTER := [2.0, 2.3] # how the fall gets faster, without a hook and with a hook
const WALL := 1.05 # metres from the wall to the middle of the coffin when the coffin scrapes along the wall
const KICKS := {from = 0.55, bends = 0.14, opens = 0.4, room = 75.0} # seconds until the player can kick, until the door bends and until the door is gone, and metres to the street that a player needs for two chances with the hook
const OUT := Vector3(0, -7, 3.2) # how fast the player leaves the coffin: down, and away from the wall
const LIES := {white = 0.05, black = 0.3, shuts = 2.5, over = 3.0} # seconds after the coffin has hit the street
const EYES := 0.62 # metres over the street, for a player in a coffin that lies there
const DEEP := 14.0 # metres down a shaft until the player's eyes shut
const COSTS := 40 # health for a fall down a shaft with no floor to land on

var m: Node3D # the coffin (mech.gd)
var me: CharacterBody3D
var arena: Node3D
var how := ""
var t := 0.0
var edge := {} # what `find` in edge.gd says about the edge
var off := Vector3.FORWARD # away from the tower
var tips := 0.0 # how far the coffin has tipped, 0-1
var stood := 0.0 # how high the floor was under the coffin's last step
var shove := Vector3.ZERO # a blow pushes the coffin that way
var shove_for := 0.0
var press := Vector3.ZERO # and how fast a crowd does
var level: Node3D
var middle := Vector3.ZERO # of a hole that the coffin falls into
# The fall
var start := Vector3.ZERO # the coffin's feet
var goal := Vector3.ZERO # and where the feet meet the street
var high := 0.0
var secs := 0.0
var hooked := false # whether the player had a hook when the fall began
var flung := false # thrown clear of the wall, by a dash, a jump or a blast
var at := Vector3.ZERO
var at_was := Vector3.ZERO
var turn := Quaternion.IDENTITY # how far the coffin has turned over
var turn_was := Quaternion.IDENTITY
var spins := Vector3.ZERO # radians a second: over the edge, round, and to the side
var turned := Vector3.ZERO # and radians
var scraped := 0 # how often the coffin has hit the wall
var kicked := 0.0
var wall: Facade
var walled := false # beside the crane's floor there is no wall
var front := 1.5 # metres from the start to the wall that flies past
var wind: Node
var rasp: Node
var beeps := 0.0
var loose: Array[Dictionary] = [] # what flies around in the cabin
var glow: OmniLight3D

func _init(coffin: Node3D) -> void:
	m = coffin

# Whether the player falls with the coffin, or lies in the street in what is left of the coffin.
func falls() -> bool:
	return how in ["falls", "kicks", "lies"]

func place() -> Vector3:
	return me.position if me.suit == m else m.position

# How fast the player wants to walk, by the keys.
func wish() -> Vector3:
	if arena.over or me.suit != m:
		return Vector3.ZERO
	var keys := Input.get_vector("left", "right", "forward", "back")
	return me.basis * Vector3(keys.x, 0, keys.y)

# --- The edge ---

# The edge that the coffin would go over that way, or nothing. Two looks at the map come first, because this is asked in every step.
func ahead(way: Vector3, near := NEAR) -> Dictionary:
	var flat := (way * FLAT).normalized()
	var here := place()
	if flat == Vector3.ZERO or not Arena.Floors.WAYS.any(func(to: Vector2i) -> bool:
			return flat.dot(Vector3(to.x, 0, to.y)) > 0.5 and arena.map.get(cell(here + Vector3(to.x, 0, to.y) * near), " ") == " "):
		return {}
	return me.edge.find(Vector3(here.x, stood + 0.05, here.z), flat, near)

func cell(where: Vector3) -> Vector2i:
	return Vector2i(floori(where.x / Arena.CELL), floori(where.z / Arena.CELL))

# Whether nothing stands there that would hold the coffin: no parapet, no kerb and no railing, on the coffin's whole width.
func is_open(e: Dictionary) -> bool:
	if e.high > 0.1:
		return false
	var along: Vector3 = Vector3.UP.cross(e.off)
	for k: float in [-SIDE, 0.0, SIDE]:
		for tall: float in [0.2, 0.9]:
			var from: Vector3 = e.foot + along * k - e.off * 0.35 + Vector3.UP * tall
			if arena.ray(from, from + e.off * 1.1, Arena.SOLID | Arena.RAILS):
				return false
	return true

# The invisible wall around the floor (`FENCE`) keeps the coffin in, but for the moments in which the coffin goes over.
func fence(on: bool) -> void:
	if me.suit == m:
		me.collision_mask = me.MEETS if on else me.MEETS & ~Arena.FENCE

# In every step at the levers, before the coffin moves. flat: how fast the coffin is about to go. Returns how fast the coffin really goes.
func watch(flat: Vector3, delta: float) -> Vector3:
	var stands: bool = me.is_on_floor()
	if stands and how == "":
		stood = me.position.y
	shove_for -= delta
	if how == "teeters":
		return teeter(flat, delta)
	if how == "shaft":
		return sinks(flat, delta)
	if Engine.get_physics_frames() % 6 == 0:
		press = crowd()
	if press and flat.dot(press) < press.length_squared() and wish().dot(press) >= 0:
		flat += press.normalized() * 0.5
	if flat.length() < 0.25:
		return flat
	var e := ahead(flat, NEAR + (0.0 if stands else 0.4))
	if not e or flat.dot(e.off) < 0.25:
		return flat
	var open := is_open(e)
	if not stands: # on the jets
		if flat.dot(e.off) > 1.6 and me.position.y - stood > (0.1 if open else maxf(e.high, CLEARS) + 0.05):
			goes(e, flat)
	elif open:
		teeters(e, REELS if shove_for > 0 else 0.0)
	return flat

# How fast enemies that lean on the coffin from behind push the coffin towards an open edge: a little faster with each enemy, and never against a player who walks back in.
func crowd() -> Vector3:
	for to: Vector2i in Arena.Floors.WAYS:
		var out := Vector3(to.x, 0, to.y)
		if arena.map.get(cell(me.position + out * 1.7), " ") != " ":
			continue
		var many := 0
		for e: Node3D in arena.near(me.position, 1.9):
			many += int(e.health > 0 and not e.parts and e.rising <= 0 and (me.position - e.position).normalized().dot(out) > 0.3)
		if many >= CROWD:
			var there := ahead(out, 1.7)
			return out * minf(many * 0.12, 1.0) if there and is_open(there) else Vector3.ZERO
	return Vector3.ZERO

# A blow has hit the coffin. big: hard enough to break the parapet. flies: and hard enough to throw the coffin clear of the tower. True if the coffin goes over the edge.
func shoved(way: Vector3, big := false, flies := false) -> bool:
	if how or me.suit != m and m.mood != "open" or me.suit == m and not m.worn() or arena.over:
		return false
	shove = (way * FLAT).normalized() * (5.0 if big else 2.5)
	shove_for = SHOVED
	var e := ahead(way, REACH if big else NEAR)
	if not e:
		return false
	var open := is_open(e)
	if not open and not (big and breaks(e)):
		return false
	if flies or me.suit != m:
		goes(e, shove * 1.4)
	else:
		teeters(e, REELS)
	return true

# Four tons go through the parapet. Friends hear of the gap. False where no parapet stands that could break.
func breaks(e: Dictionary) -> bool:
	if e.high < Arena.PARAPET_H - 0.15:
		return false
	var there: Vector3 = e.foot + e.off * Arena.PARAPET_W / 2
	if e.pane >= 0:
		arena.shell.break_pane(e.pane, e.off)
	if not Wreck.gap(arena, there, 2.9):
		return false
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("gap", [arena.wave, there, 2.9])
	arena.play_for_all("iron_wall", there)
	arena.play("gravel", there)
	me.shake = maxf(me.shake, 1.4)
	return true

# The dash has come to the edge of the tower (`run_down` in mech.gd). The coffin breaks the parapet. A player who looks out there flies on with the coffin, and a player
# who dashes sideways or backwards in a fight stops with one foot over the edge. True if the dash is over.
func dashes(way: Vector3) -> bool:
	var e := ahead(way, NEAR + 0.35)
	if not e or way.dot(e.off) < 0.6:
		return false
	var rail: bool = e.high > 0.1 and e.high < Arena.PARAPET_H - 0.15 or e.high <= 0.1 and not is_open(e)
	if not rail and e.high > 0.1 and not breaks(e):
		return false
	if (-me.basis.z).dot(e.off) > MEANT:
		if rail: # over the kerb on the jets. Walkways hang so low that there is hardly more room
			me.position.y = stood + HOPS
			me.body.at.y -= HOPS
		goes(e, way * 7.5)
	elif rail:
		return false
	else:
		teeters(e, REELS)
	return true

# For the console: the nearest edge, with the parapet torn out, and the coffin right before that edge. False if there is no edge.
func to_edge() -> bool:
	var there: Array = me.edge.nearest()
	if how or not m.worn() or not there:
		return false
	var e: Dictionary = there[1]
	breaks(e)
	stood = e.foot.y
	me.position = e.foot - e.off * 1.6 + Vector3.UP * 0.03
	me.velocity = Vector3.ZERO
	me.rotation.y = atan2(-e.off.x, -e.off.z)
	return true

# --- One foot over the edge ---

func teeters(e: Dictionary, from: float) -> void:
	how = "teeters"
	edge = e
	off = e.off
	tips = from
	t = 0.0
	m.ramming = 0.0
	fence(false)
	arena.play_for_all("groan_steel", e.foot + Vector3.UP, 1.25, 4)
	arena.play("heel_check", null, 0.7, 5)
	me.shake = maxf(me.shake, 0.7)
	me.edge.crumbs(e.foot, 40, off, 2.4)

func teeter(flat: Vector3, delta: float) -> Vector3:
	t += delta
	var far: float = (edge.foot - me.position).dot(off)
	var pull := wish().dot(off)
	var before := tips
	if pull < -0.25:
		tips -= delta * BACK / TEETERS
	else:
		tips += delta * (1.0 + 0.4 * float(pull > 0.25) + 0.5 * float(shove_for > 0)) / TEETERS
	if tips >= 1:
		goes(edge, off * 2.4)
		return Vector3.ZERO
	if tips <= 0 and far > SIDE + 0.02 or not me.is_on_floor() and flat.dot(off) < 0:
		steadies()
		return flat
	for at_tips: float in [0.35, 0.7]:
		if before < at_tips and tips >= at_tips:
			arena.play("groan_steel", null, 1.1 - at_tips * 0.4, 3)
			arena.play("alarm", null, 1.2, -2)
			me.neck.speed += Vector3(randfn(0, 0.5), 0, randfn(0, 0.5))
	if Engine.get_physics_frames() % 5 == 0: # what stood under the foot goes down into the street
		me.edge.crumbs(edge.foot + Vector3.UP.cross(off) * randf_range(-0.6, 0.6), 9, off, 1.6)
		var grit = arena.burst(edge.foot + Vector3.UP * 0.05, Color("ffb050"), 4, 0.03)
		grit.shine = 2.5
	me.shake = maxf(me.shake, 0.2 + 0.35 * maxf(tips, 0))
	var wants := lerpf(SIDE + 0.06, 0.1, smoothstep(0, 1, maxf(tips, 0)))
	return off * clampf((far - wants) * 9, -3.4, 2.6) + (flat - off * flat.dot(off)) * 0.3

# Both feet are back on the floor.
func steadies() -> void:
	how = ""
	tips = 0.0
	fence(true)
	arena.play("foot_piston", null, 0.8, 4)
	me.body.speed.y -= 0.8

# The player gets out, or is thrown out, before the coffin has gone over.
func lets_off() -> void:
	if how in ["teeters", "shaft"]:
		how = ""
		me.collision_mask = me.MEETS

# How the coffin leans while the coffin teeters, for the trunk and for the player's head. turn_of: which way the coffin looks.
func leans(turn_of: Basis) -> Vector3:
	if how != "teeters":
		return Vector3.ZERO
	var out := turn_of.inverse() * off
	return Vector3(out.z, 0, -out.x) * (TIPS * smoothstep(0, 1, tips) + sin(t * 13) * 0.02)

func leans_out() -> Vector3:
	return me.basis.inverse() * off * (sin(TIPS * smoothstep(0, 1, tips)) * 1.9) if how == "teeters" else Vector3.ZERO

# --- Over ---

# by: how fast the coffin goes over. From here on nothing holds the coffin.
func goes(e: Dictionary, by: Vector3) -> void:
	var tipped := tips if how == "teeters" else 0.0
	edge = e.merged({pane = -1}, true) # the window is broken already
	off = e.off
	level = arena.level
	t = 0.0
	tips = 0.0
	scraped = 0
	start = place()
	flung = by.length() > 5 or start.y - stood > 0.5
	if me.suit == m:
		m.let_go(false)
		m.ramming = 0.0
	if me.edge.in_shaft(cell(e.foot + off * 0.5)):
		falls_down_shaft(by)
		return
	at = start
	at_was = start
	turned = Vector3(TIPS * tipped, 0, 0)
	turn = turn_now()
	turn_was = turn
	var side: float = [-1.0, 1.0].pick_random()
	spins = Vector3(1.0 if flung else 0.7, side * 0.35, 0)
	var below: Vector3 = arena.lean.out_of(start)
	below.y = arena.City.STREET
	hooked = me.suit == m and me.hook.has
	walled = not me.last.adrift() and not me.last.is_well(e.foot + off * 0.5) # down the well of a derrick the shaft has walls
	if walled:
		wall = Facade.new(arena, start, e.foot, off, Vector3.UP.cross(off), true, me.last.fallen)
		arena.game.add_child(wall)
		front = wall.front
	goal = arena.lean.seen(below) + off * (front + 5.0)
	high = maxf(start.y - goal.y, 20.0)
	secs = lerpf(LASTS[0], LASTS[1], clampf((high - 120) / 150, 0, 1)) + LONGER * float(hooked)
	arena.play_for_all("groan_steel", start + Vector3.UP, 0.8, 6)
	arena.play_for_all("hull_slide", start, 0.8, 4)
	me.edge.crumbs(e.foot, 60, off, 3.4)
	if me.suit != m:
		how = "empty"
		m.turn_to("fall")
		m.body.collision_layer = 0
		return
	how = "falls"
	m.turn_to("falls")
	me.position = Vector3(e.foot.x, stood + 0.02, e.foot.z) - off * 0.5
	me.collision_layer = 0
	me.collision_mask = 0
	me.velocity = Vector3.ZERO
	wind = arena.sounds.play_on("fall_wind")
	arena.play("drop_breath")
	arena.play("cab_shake", null, 0.8, 4)
	me.shake = 1.6
	m.cab.speed += Vector3(0, 1.6, 0.8)
	put_loose_things()
	glow = OmniLight3D.new()
	glow.light_color = Color("ffa050")
	glow.light_energy = 0.0
	glow.omni_range = 14.0
	arena.game.add_child(glow)

# Down a hole inside the tower the coffin simply falls, and the player keeps the levers.
func falls_down_shaft(by: Vector3) -> void:
	how = "shaft"
	fence(false)
	if me.suit != m: # an empty coffin is gone, and is heard far below
		how = "empty"
		m.turn_to("fall")
		m.body.collision_layer = 0
		at = start
		goal = start + off * 1.6 + Vector3.DOWN * DEEP * 2
		high = DEEP * 2
		secs = 1.7
		return
	middle = middle_of_hole(cell(edge.foot + off * 0.5)) # a narrow hole takes the coffin only in the middle
	me.velocity = off * maxf(by.dot(off), 2.6) + Vector3.UP * me.velocity.y
	arena.play("shaft_draft")
	arena.play("groan_steel", null, 0.9, 4)
	if arena.wave > 1 and not arena.coop and not arena.crane and not arena.ray(edge.foot + off * 1.2, edge.foot + off * 1.2 + Vector3.DOWN * (Arena.Rig.HIGH * 2 + 1), Arena.SOLID):
		me.last.prepare() # no walkway in between: the floor below gets built meanwhile

func middle_of_hole(from: Vector2i) -> Vector3:
	var hole: Array[Vector2i] = [from]
	var sum := Vector3.ZERO
	for c: Vector2i in hole: # grows meanwhile
		sum += arena.cell_center(c.x, c.y)
		for to: Vector2i in Arena.Floors.WAYS:
			if hole.size() < 40 and c + to not in hole and arena.map.get(c + to, " ") == " ":
				hole.append(c + to)
	return sum / hole.size()

func sinks(flat: Vector3, delta: float) -> Vector3:
	t += delta
	if me.is_on_floor() and (stood - me.position.y > 1 or t > 1.5): # on a walkway, or stuck in a hole that is too small
		how = ""
		fence(true)
		return flat
	var deep := stood - me.position.y
	if deep > Arena.FLOOR_H * 0.6 and arena.wave > 1 and not arena.coop and not arena.crane and not arena.collapse:
		var speed := me.velocity.y
		how = ""
		me.last.drops_in(me.position, off)
		me.edge.lands = false # the coffin takes the landing, and not the player's knee
		fence(true)
		me.velocity = Vector3.DOWN * maxf(-speed, 9.0)
		m.in_air = 0.5
		m.fell = me.velocity.y
		return Vector3.ZERO
	me.fall.lids = 1 - smoothstep(DEEP * 0.6, DEEP, deep)
	if deep > DEEP:
		crashes(me.position + Vector3.DOWN * 6)
		wakes(me.health if me.god else me.health - COSTS)
		return Vector3.ZERO
	if edge.high > 0.1 and (edge.foot - me.position).dot(off) > -Arena.PARAPET_W - SIDE and t < 0.6: # over the kerb, where walkways leave hardly any room
		me.collision_mask = 0
		me.position.y = maxf(me.position.y, stood + HOPS)
		return off * 6.0
	fence(false)
	return ((middle - me.position) * FLAT * 5).limit_length(3.0) if deep < 2 else flat.move_toward(Vector3.ZERO, 12 * delta)

# --- The fall ---

# How far down the coffin is at that second.
func deep_at(when: float) -> float:
	return high * pow(clampf(when / secs, 0, 1), GETS_FASTER[int(hooked)])

# The moments at which the coffin hits the wall.
func hits_wall_at(k: int) -> float:
	return [2.3, 3.2, 4.1][k] if flung else [1.45, 2.3, 3.1][k]

func scrapes() -> bool:
	return walled and high > 60

# How far out the coffin is: away from the edge, back to the wall, and off the wall again after each hit.
func out_at(when: float) -> float:
	var first := hits_wall_at(0)
	var most := front + (4.0 if flung else 2.2)
	if when < first or not scrapes():
		var u := clampf(when / (first * 0.62), 0, 1)
		var out := most * (1 - (1 - u) ** 2 if flung else smoothstep(0, 1, u))
		return out if not scrapes() else lerpf(out, front + WALL, clampf((when / first - 0.62) / 0.38, 0, 1) ** 2)
	for k in 2:
		var next := hits_wall_at(k + 1)
		if when < next:
			return front + WALL + 1.5 * sin((when - hits_wall_at(k)) / (next - hits_wall_at(k)) * PI)
	return front + WALL + 4 * (1 - exp(-(when - hits_wall_at(2)) * 1.5))

func turn_now() -> Quaternion:
	return (Basis(Vector3.UP, turned.y) * Basis(off, turned.z) * Basis(Vector3.UP.cross(off).normalized(), turned.x)).get_rotation_quaternion()

func moves(delta: float) -> void:
	t += delta
	at_was = at
	turn_was = turn
	var deep := deep_at(t)
	var skew := goal - start - Vector3.DOWN * high - off * (goal - start).dot(off) # on a floor that leans down isn't straight down
	at = start + off * out_at(t) + Vector3.DOWN * deep + skew * deep / high
	spins.x = move_toward(spins.x, 1.75, delta * 1.6)
	turned += spins * delta
	turn = turn_now()
	if scraped < 3 and scrapes() and t >= hits_wall_at(scraped) and deep < Facade.STOREYS * Arena.FLOOR_H:
		scraped += 1
		scratches()

# The hull hits the wall that flies past, with sparks and stones, and turns another way.
func scratches() -> void:
	var there := at + Vector3.UP * 1.2 - off * (WALL - 0.05)
	spins += Vector3(randf_range(-1.2, 0.2), randf_range(-0.7, 0.7), randf_range(-0.9, 0.9))
	for k in 3:
		var sparks = arena.burst(there + Vector3.UP * k * 0.7, Color("ffc060"), 34, 0.05)
		sparks.direction = off + Vector3.UP * 0.8
		sparks.spread = 60
		sparks.fastest = 14
		sparks.shine = 3
		sparks.life = 0.8
	me.edge.crumbs(there, 40, off, 5.0)
	arena.play("iron_wall", there, 0.86 + scraped * 0.05, 5)
	arena.play("hull_grind", there, 1.2, 4)
	arena.play("gravel", there)
	if me.suit != m:
		return
	me.shake = 1.9
	m.jars(off, 1.8)
	m.cab.speed += Vector3(randfn(0, 1.5), randfn(0, 1.5), 1.5)
	if m.cracked < 4:
		m.crack()
	m.pane.crack(Vector2(randf_range(-0.4, 0.4), randf_range(-0.2, 0.24)), 0.5)
	for l: Dictionary in loose:
		l.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 0.5))

# In place of `drive` in mech.gd, for as long as the player is in there.
func drive(delta: float) -> void:
	if arena.level != level or arena.collapse: # the player was taken along to another floor, or the whole tower comes down
		stops()
		return
	me.velocity = Vector3.ZERO
	me.edge.left_at = Vector3.ZERO
	me.safe = maxf(me.safe, 0.5)
	me.fall.step(delta)
	if how == "lies":
		lies(delta)
	else:
		moves(delta)
		cockpit(delta)
		if how == "kicks":
			kicks(delta)
		elif can_kick() and Input.is_action_just_pressed("use"):
			how = "kicks"
			kicked = 0.0
			arena.play("shoulder_charge", null, 0.9)
		if falls() and t >= secs:
			strikes()
	if me.suit != m:
		return
	m.place_was = at_was
	m.position = at
	me.body.step(Vector3.ZERO, delta)
	me.neck.step(Vector3.ZERO, delta)
	m.held_was = m.held.duplicate()
	m.cab_was = m.cab_now
	m.lean_was = m.lean.at
	m.move_arms(delta)
	m.move_cabin(delta)
	poses(1.0)
	m.shows()

# Wind in the slits, a lamp that screams red, and everything in the cabin weighs nothing.
func cockpit(delta: float) -> void:
	var fast := clampf(t / secs, 0, 1)
	var much: float = arena.hud.movement.value
	if is_instance_valid(wind):
		wind.pitch_scale = 0.6 + 0.75 * fast
		wind.volume_db = Arena.Sfx.LEVELS.fall_wind - 11 * (1 - smoothstep(0, 0.7, fast))
	me.shake = maxf(me.shake, 0.35 + 0.65 * fast * fast)
	m.cab.speed += Vector3(randfn(0, 0.12), randfn(0, 0.12) + 0.05, randfn(0, 0.08)) * (0.5 + fast)
	m.gun_push.speed += Vector3(randfn(0, 0.3), 0.28, randfn(0, 0.2)) # the arms float up
	m.ram_push.speed += Vector3(randfn(0, 0.25), 0.24, randfn(0, 0.2))
	m.swing_speed += Vector2(randfn(0, 1.4), 1.6) * much
	beeps -= delta
	if beeps <= 0:
		beeps = lerpf(0.42, 0.16, fast)
		arena.play("alarm", null, 1.1 + 0.35 * fast, -3)
	if randf() < delta * 5:
		var spark = arena.burst(me.camera.global_transform * Vector3(randf_range(-0.4, 0.4), randf_range(-0.24, 0.24), -0.42), Color("ffd070"), 6, 0.006)
		spark.fastest = 1.4
		spark.life = 0.3
	if is_instance_valid(glow): # the street
		glow.position = at + off * 1.5 + Vector3.UP
		glow.light_energy = 2.6 * smoothstep(0.35, 1.0, fast)

# --- Out through the door, with the hook ---

func can_kick() -> bool:
	return how == "falls" and me.hook.has and not arena.over and t > KICKS.from and high - deep_at(t + KICKS.opens) > KICKS.room

func says() -> String:
	if how == "teeters":
		var back := me.basis.inverse() * -off
		return "[%s] Back from the edge" % (("W" if back.z < 0 else "S") if absf(back.z) > absf(back.x) else "D" if back.x > 0 else "A")
	return "[F] Kick the door open" if can_kick() else ""

# Two kicks: the door bends, and then the door is gone.
func kicks(delta: float) -> void:
	var before := kicked
	kicked += delta
	if before < KICKS.bends and kicked >= KICKS.bends:
		arena.play("hull_hit", null, 0.8, 4)
		arena.play("lid_blow", null, 0.8, 5)
		m.cab.speed.z -= 2.2
		m.cab_turn.speed.x += 2.0
		me.shake = 1.5
		m.pane.crack(Vector2(0.06, -0.1), 1.0)
	if kicked >= KICKS.opens:
		comes_out()

func comes_out() -> void:
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var sees := -eyes.basis.z
	var turned_to: float = m.facing
	how = "empty"
	m.turn_to("fall")
	hushes()
	m.get_off()
	clears()
	arena.gib_body(m.copy_of("lid"), m.look.lid.global_transform, m.look.lid.get_aabb(), sees * 11 + off * 4 + Vector3.DOWN * 5, Arena.coat)
	m.look.lid.hide()
	m.facing = turned_to
	var sparks = arena.burst(eyes.origin + sees * 0.8, Color("ffd070"), 50, 0.04)
	sparks.fastest = 12
	sparks.shine = 3
	arena.play_for_all("ejector", eyes.origin, 1.15)
	arena.play("hatch_shut", null, 1.3, 6)
	arena.play("escape_air")
	if absf(sees.y) < 0.98:
		me.rotation.y = atan2(-sees.x, -sees.z)
	me.camera.rotation.x = clampf(asin(clampf(sees.y, -1, 1)), -1.45, 1.45)
	me.last.cast_off = true # no window and no ledge: only the hook (last.gd)
	me.last.wall = wall
	wall = null
	me.hook.spare = maxf(edge.foot.y - eyes.origin.y, 0) # the rope is long enough, however late the player came out
	me.edge.comes_out(edge, eyes.origin + sees * 0.5 + off * 0.3, off * OUT.z + Vector3.UP * OUT.y)
	me.shake = 1.6

# --- The street ---

# What the coffin does to the street, for everybody who hears and sees that from the tower.
func crashes(where: Vector3) -> void:
	var street: Node3D = arena.city.street
	var near := 0.45 if me.suit == m else 1.0 # right before the glass big pieces hide everything
	for k in 5:
		var fire = arena.burst(where + Vector3(randfn(0, 1.6), 1 + k, randfn(0, 1.6)), Color(["ff7a20", "ffb040", "ff4a12"][k % 3]), 22, [2.6, 1.4, 0.7][k % 3] * near)
		fire.shine = 3.0
		fire.direction = Vector3.UP
		fire.spread = 75
		fire.slowest = 4
		fire.fastest = 22
		fire.life = 1.8
		fire.shrinks = true
	for k in 4: # dust runs out along the street, and smoke stays
		var dust = arena.burst(where + Vector3.UP * (0.4 + 2 * (k % 2)), Color("6a6156").darkened(randf() * 0.4), 26, 1.7 + k)
		dust.direction = Vector3.UP * 0.4
		dust.spread = 88
		dust.slowest = 6
		dust.fastest = 26
		dust.damping = 9
		dust.life = 3.2
		dust.shine = 0
	for k in 9: # and the wreck burns on for a while
		arena.get_tree().create_timer(0.7 + k * 0.6, false).timeout.connect(arena.burst.bind(where + Vector3(randfn(0, 1), randf_range(0.5, 2), randfn(0, 1)), Color("ff8a30"), 16, 1.1))
	if not street:
		return
	for s: Dictionary in street.spots:
		if not s.hidden and s.at.origin.distance_to(arena.lean.out_of(where)) < 9:
			street.hits(s, false)
	if me.suit == m:
		return
	for sound: Array in [["street_column", 0.8, 4.0], ["slab_slam", 0.5, 10.0], ["iron_land", 0.55, 10.0], ["car_caves", 0.8, 6.0]]:
		street.heard(sound[0], where, sound[1], sound[2])
		if arena.coop:
			arena.coop.net.tell("heard", [sound[0], street.from_below(where), sound[1], sound[2] - 7])

# Four tons and the player meet the street.
func strikes() -> void:
	how = "lies"
	t = 0.0
	at = goal
	at_was = goal
	hushes()
	crashes(goal)
	if is_instance_valid(wall):
		wall.queue_free()
	for sound: Array in [["iron_land", 0.55, 8.0], ["slab_slam", 0.6, 9.0], ["core_burst", 0.7, 3.0], ["street_column", 0.7, 5.0], ["car_caves", 0.75, 5.0], ["rumble", 0.6, 5.0], ["pane_split", 0.7, 4.0]]:
		arena.play(sound[0], null, sound[1], sound[2])
	me.shake = 3.2
	me.body.speed += Vector3(0.5, -4.0, -1.5)
	me.neck.speed += Vector3(-3.0, 1.0, 2.4)
	m.cab.speed += Vector3(1.0, -4.0, 2.0)
	var white := Arena.mesh_box(Vector3(3, 3, 0.01), Arena.glow(Color.WHITE, 3.0), Vector3(0, 0, -0.2))
	white.name = "white"
	m.cabin.add_child(white)
	for name: String in m.look: # what was around the player lies all over the street. Friends see the parts fly apart (mate.gd)
		m.look[name].hide()
	crushed()

# The cabin is only half as high now, and nothing in the cabin is straight.
func crushed() -> void:
	for n: Node3D in m.cabin.get_children():
		if n.name == "white" or n == m.lamp:
			continue
		n.position = n.position * Vector3(1, 0.74, 1) + Vector3(0, 0.0, 0.03)
		n.rotation += Vector3(randf_range(-0.12, 0.12), randf_range(-0.05, 0.05), 0.09)
		n.scale *= Vector3(1.04, 0.74, 1)
	for k in 5:
		m.pane.crack(Vector2(randf_range(-0.45, 0.45), randf_range(-0.2, 0.2)), 1.0)
	m.splash(70)
	m.runs_down(16)
	for k in 2: # the glass comes in
		var glass = arena.burst(me.camera.global_transform * Vector3(randf_range(-0.2, 0.2), 0.05, -0.44), Color("dcebea"), 40, 0.012)
		glass.direction = me.camera.global_basis.z
		glass.spread = 70
		glass.fastest = 3
		glass.life = 1.6
	m.flame.hide()

# White, black, then the street lies on one side and everything is quiet. Metal rings and settles, blood runs down the glass, and the player's eyes shut.
func lies(delta: float) -> void:
	if arena.over:
		return
	var before := t
	t += delta
	for sound: Array in [[0.32, "gravel", 0.7, 2.0], [0.7, "groan_steel", 0.7, 2.0], [1.05, "glass_elbow", 0.8, 0.0], [1.35, "settling", 0.8, 2.0], [1.75, "groan_steel", 1.1, -2.0], [2.1, "clank" if "clank" in Arena.Sfx.all else "clack", 0.6, 2.0]]:
		if before < sound[0] and t >= sound[0]:
			arena.play(sound[1], null, sound[2], sound[3])
			me.shake = maxf(me.shake, 0.4)
			m.cab.speed += Vector3(0.1, -0.5, 0)
	if t >= LIES.white and m.cabin.has_node("white"):
		m.cabin.get_node("white").free()
	me.fall.lids = 0.0 if t > LIES.white and t < LIES.black else smoothstep(LIES.black, LIES.black + 0.35, t) * (1 - smoothstep(LIES.shuts, LIES.over - 0.15, t)) if t >= LIES.black else 1.0
	if is_instance_valid(glow): # what burns outside
		glow.position = goal + Vector3.UP * 1.2 + looks_along() * 2.5
		glow.light_energy = randf_range(1.6, 3.0)
	if Engine.get_physics_frames() % 4 == 0:
		var ember = arena.burst(goal + looks_along() * randf_range(2, 5) + looks_along().cross(Vector3.UP) * randfn(0, 1.5) + Vector3.UP * 0.2, Color("ff8a30"), 5, 0.16)
		ember.shine = 2.5
		ember.direction = Vector3.UP
		ember.life = 0.9
	if t < LIES.over:
		return
	if me.god or me.edge.friends():
		wakes(me.health if me.god else 0)
		return
	me.health = 0
	me.last.buried = true # from here the eyes open in the grave (grave.gd)
	arena.game_over()

func looks_along() -> Vector3:
	return (off * 0.75 + Vector3.UP.cross(off) * 0.65).normalized()

# --- And after ---

# The player comes to by the stairs, without the coffin: with god mode, after a fall down a shaft that leads nowhere, and with friends, who can still help.
func wakes(left: int) -> void:
	gives_up_coffin()
	me.edge.wakes(left)

# The fall is over at once, and the player stands at the edge. For another floor, the way down, the console and the tests.
func stops() -> void:
	if falls() or how == "shaft":
		gives_up_coffin()
	elif how == "teeters":
		steadies()

func gives_up_coffin() -> void:
	if me.suit == m:
		m.get_off()
	clears()
	how = "gone"
	m.queue_free()

func hushes() -> void:
	arena.hush(wind)
	wind = null

# Nothing of the fall stays with the player.
func clears() -> void:
	hushes()
	me.collision_layer = Arena.PLAYER
	me.collision_mask = me.MEETS
	me.velocity = Vector3.ZERO
	me.fall.lids = 1.0
	for part: Variant in [wall, glow]:
		if is_instance_valid(part) and not (how == "empty" and part == wall):
			part.queue_free()
	glow = null
	for l: Dictionary in loose:
		l.node.queue_free()
	loose.clear()

# The coffin falls on without a player, 60 times a second.
func tumbles(delta: float) -> void:
	if arena.level != level:
		m.queue_free()
		return
	moves(delta)
	m.place_was = at_was
	m.position = at
	if t < secs:
		return
	if goal.y < start.y - DEEP * 3:
		crashes(goal)
	else:
		arena.play_for_all("iron_land", at, 0.8)
	how = "gone"
	m.queue_free()

# --- How that looks ---

# What flies around in the cabin once nothing weighs anything.
func put_loose_things() -> void:
	for k in 11:
		var size: Vector3 = Vector3(0.007, 0.007, 0.024) if k < 6 else [Vector3(0.03, 0.04, 0.012), Vector3(0.018, 0.05, 0.018), Vector3(0.045, 0.003, 0.03), Vector3(0.012, 0.012, 0.06), Vector3(0.024, 0.02, 0.024)][k - 6]
		var n := Arena.mesh_box(size, Arena.matte(Color(["c89a3c", "c89a3c", "b98a30", "c89a3c", "d2a648", "b98a30", "3a2a1c", "5c6a58", "d8cba6", "7d8488", "8a1712"][k])), Vector3(randf_range(-0.36, 0.36), -0.2, randf_range(-0.4, -0.3)))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.cabin.add_child(n)
		loose.append({node = n, speed = Vector3(randfn(0, 0.25), randf_range(0.15, 0.6), randfn(0, 0.08)), spin = Vector3(randfn(0, 5), randfn(0, 5), randfn(0, 5))})

func fly_about(delta: float) -> void:
	for l: Dictionary in loose:
		var n: Node3D = l.node
		if how == "lies": # and in the street everything drops
			l.speed.y -= 4.0 * delta
			l.spin *= 1 - minf(delta * 4, 1)
		n.position += l.speed * delta
		n.rotation += l.spin * delta
		for i in 3:
			var ends: Array = [[-0.4, 0.4], [-0.22, 0.24], [-0.42, -0.26]][i]
			if n.position[i] < ends[0] and l.speed[i] < 0 or n.position[i] > ends[1] and l.speed[i] > 0:
				l.speed[i] *= -0.7 if how != "lies" else -0.2
				l.spin = Vector3(randfn(0, 6), randfn(0, 6), randfn(0, 6)) if how != "lies" else Vector3.ZERO

# How far the coffin has turned over. In the last second and a half the player looks at the street that comes closer.
func rolled(between: float) -> Quaternion:
	var now := turn_was.slerp(turn, between)
	if me.suit != m:
		return now
	var sees: Vector3 = me.basis * (Basis(Vector3.RIGHT, me.camera.rotation.x) * Vector3.FORWARD)
	if how == "lies":
		var there := Basis.looking_at(looks_along() + Vector3.UP * 0.14) * Basis(Vector3.BACK, 1.12)
		return (there * (me.basis * Basis(Vector3.RIGHT, me.camera.rotation.x)).inverse()).get_rotation_quaternion()
	var down := (Vector3.DOWN + off * 0.22 + Vector3.UP.cross(off) * 0.12).normalized()
	return now.slerp(Quaternion(sees, down), smoothstep(secs - 1.9, secs - 0.7, t + (between - 1) / 60.0) * float(how == "falls"))

# As much of that as the player wants to see (the slider for the view).
func seen(between: float) -> Basis:
	return Basis(Quaternion.IDENTITY.slerp(rolled(between), arena.hud.movement.value if how != "lies" else 1.0))

# The player's eyes fall and turn over with the coffin, while the player's own place waits at the edge.
func poses(between: float) -> void:
	var much: float = arena.hud.movement.value
	var by := seen(between)
	var hip: Vector3 = at_was.lerp(at, between) + Vector3.UP * m.HIP
	var eyes: Vector3 = hip + by * (me.basis * (m.EYES + me.body.at * much)) if how != "lies" else goal + Vector3.UP * EYES + me.body.at * 0.3 * much
	me.head.transform = Transform3D(me.basis.inverse() * by * me.basis * Basis.from_euler(me.neck.at * much), me.basis.inverse() * (eyes - me.position))

# The coffin's parts, for every frame. What the player sees of the arms turns with the player's eyes.
func shows_coffin(between: float) -> void:
	var feet := at_was.lerp(at, between)
	var hip: Vector3 = feet + Vector3.UP * m.HIP
	var inside: bool = me.suit == m
	if inside:
		m.facing = me.rotation.y
	var way := Basis(Vector3.UP, m.facing)
	m.pose(feet, between, Transform3D(me.basis * Basis(Vector3.RIGHT, me.camera.rotation.x), hip + me.basis * m.EYES) if inside else Transform3D(way * Basis(Vector3.RIGHT, -0.85), hip + way * m.EYES))
	var real := Basis(rolled(between))
	var by := seen(between) if inside else real
	for name: String in m.look:
		var b := by if name in ["gun", "barrels", "ram", "fist", "jaw_up", "jaw_low"] else real
		m.look[name].global_transform = Transform3D(b, hip - b * hip) * m.look[name].global_transform

# In every frame inside, after the cabin and the hands: the gauges spin, the lamp screams, and the boot goes for the door.
func shows_cabin(delta: float) -> void:
	fly_about(delta)
	var dies := how == "lies"
	for i in 2:
		m.needles[i].rotation.z = t * (11.0 - 4 * i) + sin(t * 23) * 0.5 if not dies else 2.1 + randfn(0, 0.02)
	var red := fmod(t, 0.24) < 0.13
	m.lamp.light_color = Color("ff1a10") if red or dies else Color("ffae5a")
	m.light_up((1.0 if red else 0.45) if not dies else 0.5 if randf() < 0.75 - t * 0.25 else 0.06)
	m.lamp.light_energy = (1.1 if red else 0.3) if not dies else 0.9 * maxf(1 - t / LIES.shuts, 0) * float(randf() < 0.8)
	m.look.eye.visible = false
	if how != "kicks":
		return
	var u := sin(clampf(kicked / KICKS.bends, 0, 1) * PI / 2) - 0.7 * smoothstep(KICKS.bends, KICKS.bends + 0.1, kicked) + 0.9 * smoothstep(KICKS.opens - 0.1, KICKS.opens, kicked)
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var sole := Vector3(0.1, lerpf(-0.42, -0.09, u), lerpf(-0.28, -0.44, u))
	var leg: Array = me.limbs.legs[0]
	for k in 3:
		leg[k].visible = true
	leg[2].global_transform = eyes * Transform3D(Basis(Vector3.RIGHT, 1.2), sole)
	var knee := Vector3(0.14, -0.4, -0.12)
	for bone: Array in [[leg[1], sole + Vector3(0, -0.04, 0.06), knee], [leg[0], knee, Vector3(0.14, -0.62, 0.2)]]:
		var middle: Vector3 = (bone[1] + bone[2]) / 2
		bone[0].global_transform = eyes * Transform3D(Basis.looking_at(bone[2] - bone[1], Vector3.RIGHT) * Basis(Vector3.RIGHT, PI / 2), middle)
