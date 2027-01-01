extends Node3D
# The worm (issue 84, number 9): as thick as a tunnel, and in the skin the plates and the bones of all the floors that the worm has eaten. On one floor in six the worm comes
# two to four times, each time somewhere else: the floor trembles in a line, the worm bursts out of the floor or in over the parapet, races through the fight, eats enemies,
# crates and walls, and dives into the floor. The tunnels stay (tunnel.gd). A player who stands in the way is swallowed (gullet.gd). Enough damage to the soft skin, and the worm bursts.
#   ""     the worm is somewhere below, and `left` says how often the worm still comes
#   signs  dust and cracks run along the way that the worm is about to take
#   goes   the worm is on the way
#   dying  the worm has burst
# The player who leads finds a way and says when. The way is worked out from three places (`route`), so every machine shows the same worm without another word.
# No floor ever waits for the worm: the worm isn't an enemy, nobody counts the worm, and every pass ends by the clock.

const Arena := preload("res://game/arena.gd")
const Look := preload("res://game/worm_look.gd")
const Tunnel := preload("res://game/tunnel.gd")
const Gullet := preload("res://game/gullet.gd")
const Wreck := preload("res://game/wreck.gd")
const Holes := preload("res://game/holes.gd")
const FLAT := Vector3(1, 0, 1)
const FROM := 9 # the first floor that may have a worm,
const EVERY := 6 # and one of so many floors has a worm
const SIGNS := 3.2 # seconds of warning
const FAST := 11.0 # metres a second
const RESTS := [9.0, 15.0] # seconds from one pass to the next
const MOUTHS := 4 # holes in the floor, at most
const EATS := 2.0 # metres around the mouth
const HEALTH := 2300 # on floor 1, and more with the enemies (toughness), but at most four times as much, because guns stop getting better
const PLATE := 0.12 # share of a shot that goes through a plate
const LIES := 9.0 # seconds that a dead worm lies there
const GRIP := 2.6 # seconds that an iron coffin holds the worm in one pass
const STOMACH := 5 # enemies who come out of the worm again

var arena: Node3D
var left := 0
var made := {} # floor: [how often the worm has come there, and the health that the worm has left]. For when the player comes back
var asked := false # by the console: now, on any floor
var mood := ""
var t := 0.0
var clock := 0.0
var waits := 0.0
var health := 0
var full := 1
var way: Look.Way
var body: Look
var s := 0.0 # how far along the way the mouth is,
var starts := 0.0 # from here
var ends := 0.0 # to here
var from := Vector3.ZERO # where the worm comes out, on the floor
var by := Vector3.ZERO # through here
var to := Vector3.ZERO # and dives in again
var outside := false # over the parapet, and not out of the floor
var over := Vector3.ZERO # which way is out there
var meal: Array[Array] = [] # walls and crates on the way, in order: [how far along the way, which cell, how far from the middle of the way]
var junk: Array[Array] = [] # the same for whatever stands or lies on the floor. Apart from the meal, because rubble lies elsewhere on every machine
var arches: Array[Array] = [] # and where the worm goes through a wall: [how far, where, which way]
var eaten := 0
var purse := 0 # what the eaten enemies would have paid
var shaken := 0.0 # where the ceiling came down last
var cracked := 0 # how many steps of the line on the floor are there
var spares := 0.0 # seconds in which the worm does nothing to the player, who has just come out of the worm
var gripped := 0.0 # seconds that the iron coffin still holds the worm
var grips := false # and whether the coffin does now
var held := 0.0 # seconds that a friend's iron coffin holds the worm, at most
var parted := 0.0 # when the halves of a dead worm came apart
var hides: Array[StaticBody3D] = [] # what shots meet
var gullet: Gullet # a player on the way through a tunnel, or in the throat of the worm
var dealt := 0 # damage that friends don't know about yet
var heavy := false # the player is in the iron coffin
var climb := Vector3.INF # where a tunnel goes up to the next floor,
var climb_of: Node3D # which next floor that is,
var column: Node3D # and what the player sees of the tunnel
var looked_up := 0
var inside := {} # which players hang in the mouth of a tunnel
var search := {} # for the next way (`seeks`)

func _init() -> void:
	name = "worm"

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

func ground() -> float:
	return arena.floor_y(maxi(arena.wave, 1))

# --- Which floors, and when ---

# Which floor of each six has the worm, the same for all friends. Never with another big thing: a boss, a crane, a rig, a slab that hangs over the floor (slab.gd) or a job.
static func is_due(tower: int, n: int) -> bool:
	if n < FROM:
		return false
	var first := (n - FROM) / EVERY * EVERY + FROM
	var rng := Arena.seeded(hash("%d/%d/worm" % [tower, first]))
	var turn := rng.randi() % EVERY
	for k in EVERY * 2: # first the floors under a floor that a tunnel can lead up to
		var one := first + (turn + k) % EVERY
		if may_have(tower, one) and (k >= EVERY or may_lead_to(tower, one + 1)):
			return one == n
	return false

# Whether a tunnel may lead up to that floor.
static func may_lead_to(tower: int, n: int) -> bool:
	return n % Arena.BOSS_EVERY != 0 and Arena.Floors.shell(tower, n) != "rig" and not Arena.Floors.hoisted(tower, n) and not Arena.Floors.slabbed(tower, n)

static func may_have(tower: int, n: int) -> bool:
	return may_lead_to(tower, n) and Arena.Goals.of(tower, n) == "" and not Arena.Floors.falls(tower, n) and Arena.Floors.plan_of(tower, n) not in ["railway", "bowels", "rift", "shaft"] and Arena.Floors.twist_of(n) not in ["blackout", "crowd"]

# A floor begins (`given` in arena.gd).
func begin() -> void:
	stops()
	left = 0
	if not is_due(arena.tower_seed, arena.wave) or arena.goal or arena.rig or arena.crane or arena.slab or arena.boss_due or arena.is_dark() or arena.to_spawn <= 0:
		return
	var before: Array = made.get(arena.wave, [0, 0])
	left = 2 + hash([arena.tower_seed, arena.wave, "passes"]) % 3 - before[0]
	awakes(before[1])

func awakes(hurt: int) -> void:
	full = int(HEALTH * minf(Arena.Enemy.toughness(maxi(arena.wave, 1)), 4.0))
	if arena.coop:
		full = arena.coop.more(full)
	health = hurt if hurt > 0 else full
	waits = 6.0
	Look.prepare()

# The player is on another floor, or everything begins anew.
func stops() -> void:
	if gullet:
		gullet.let_go()
	mood = ""
	meal.clear()
	arches.clear()
	search.clear()
	eaten = 0
	purse = 0
	dealt = 0
	asked = false
	if body:
		body.queue_free()
		body = null
	Arena.rid_all(hides)
	looks_anew()
	inside.clear()
	if arena.is_inside_tree() and arena.level and arena.level.has_meta("mouths"):
		Tunnel.deepens(arena)
	if arena.is_inside_tree():
		lets_in()

# A player on foot may step into a hole. The iron coffin has rules of the coffin alone at an edge (overboard.gd), and on the way down through the tower no hole takes the player.
func lets_in() -> void:
	heavy = arena.player.suit != null
	for fence: Node in arena.get_tree().get_nodes_in_group("worm_fences"):
		if heavy or arena.collapse:
			arena.player.remove_collision_exception_with(fence)
		else:
			arena.player.add_collision_exception_with(fence)

# Whether the worm has the turn (stage.gd).
func comes() -> bool:
	return mood in ["signs", "goes"] or mood == "dying" and t < 4.0

# Whether the worm may come now: in the middle of a tide that is all here, or in a lull.
func wants() -> bool:
	if left <= 0 or mood or not leads() or arena.next or arena.over or arena.collapse or not arena.stage.free_for("worm") or not Look.ready():
		return false
	var me: Node3D = arena.player
	if me.edge.how or me.flight.how or me.down or me.fall.helpless() or me.last.how or gullet:
		return false
	if asked:
		return true
	var rush: Node3D = arena.rush
	if waits > 0 or arena.timer > rush.STOPPED:
		return false
	return rush.mood == "tide" and rush.left_in <= 0 and arena.alive >= 4 or rush.mood == "lull" and rush.t > 1.5 or rush.mood == "end" and arena.alive >= 3

func _physics_process(delta: float) -> void:
	clock += delta
	spares -= delta
	if heavy != (arena.player.suit != null):
		lets_in()
	if gullet and not gullet.step(delta):
		gullet = null
	if mood == "":
		waits -= delta
		if left > 0 and wants():
			seeks()
	elif mood == "dying":
		dies(delta)
	else:
		moves(delta)
	if arena.next:
		leads_up()
	if gullet or not arena.level:
		return
	if arena.level.has_meta("mouths") and Gullet.falls_in(self):
		gullet = Gullet.new(self, "slides")
	elif is_instance_valid(column) and Gullet.goes_up(self):
		gullet = Gullet.new(self, "climbs")

# --- The way up, once the floor is cleared ---

# On a floor that the worm has been on, and on the floor above, one tunnel goes on to the next floor. Not into a rig, a crane's floor or a boss.
# The player who leads looks for a place, a little in each step.
func leads_up() -> void:
	if arena.next == climb_of:
		return
	if climb_of: # the player has chosen the other floor, and the hole flew off with the first one
		looks_anew()
	if not (made.has(arena.wave) or made.has(arena.wave - 1)) or arena.is_dark() or not arena.is_up():
		return
	if arena.rig or not may_lead_to(arena.tower_seed, arena.wave + 1) or arena.upper.get("rig"):
		climb_of = arena.next
		return
	if climb == Vector3.INF and leads():
		var all: int = arena.area.get_area()
		for k in 14 if looked_up < all else 0: # every place once
			looked_up += 1
			var c: Vector2i = arena.area.position + Vector2i(looked_up * 379 % all % arena.area.size.x, looked_up * 379 % all / arena.area.size.x)
			if Tunnel.may_climb(arena, c):
				climb = Vector3(c.x, 0, c.y) * Arena.CELL
				if arena.coop:
					arena.coop.net.tell("worm", ["up", arena.wave, climb])
				break
	if climb == Vector3.INF:
		if looked_up >= arena.area.get_area(): # there is no room
			climb_of = arena.next
		return
	climb_of = arena.next
	var door := Tunnel.door_of(arena, climb)
	if door == INF: # something has come to stand there
		return
	column = Tunnel.column(arena, climb, door)
	arena.only_here(func() -> void:
		Wreck.dust(arena, climb + Vector3.UP * (ground() + 4.0), 2.4)
		Wreck.dust(arena, climb + Vector3.UP * (ground() + 0.5), 2.0))
	sounds("floor_rips", climb, 0.7, 6)
	arena.player.rattle(0.9)

func looks_anew() -> void:
	Arena.rid(column)
	column = null
	climb = Vector3.INF
	climb_of = null
	looked_up = 0

# What the player can do with a tunnel close by (signs.gd).
func prompt() -> String:
	var here: Vector3 = arena.player.position * FLAT
	if mood or gullet or absf(arena.player.position.y - ground()) > 1.0:
		return ""
	if is_instance_valid(column) and here.distance_to(climb) < 4.5:
		return "Go in, and climb up to the next floor"
	return "Jump in, and slide down to the floor below" if arena.wave > 1 and not arena.collapse and Tunnel.mouths(arena).any(func(m: Vector3) -> bool: return m.distance_to(here) < 3.8) else ""

# The hole in the floor over the player (up_there in arena.gd).
func opens(at: Vector3) -> void:
	Tunnel.mouth(arena, at)

# --- A way for the worm ---

# A little in each step: places for the holes, and ways between the places, through where the player is.
func seeks() -> void:
	if search.is_empty():
		search = {steps = 0, looked = 0, from = randi() % 9999, doors = [] as Array[Vector3], best = [], good = -INF, near = {}}
		for m: Vector3 in Tunnel.mouths(arena):
			search.doors.append(m)
		for stand: Node3D in arena.get_tree().get_nodes_in_group("shops") + arena.get_tree().get_nodes_in_group("pickups"):
			for k in 9:
				search.near[arena.cell_of(stand.global_position) + Vector2i(k % 3 - 1, k / 3 - 1)] = true
	search.steps += 1
	var room: Rect2i = arena.area
	var new: int = MOUTHS - Tunnel.mouths(arena).size()
	var all := room.get_area()
	for k in 20 if new > 0 and search.looked < all else 0: # every place once, in an order that jumps about
		search.looked += 1
		var i: int = (search.looked * 379 + search.from) % all
		var c := room.position + Vector2i(i % room.size.x, i / room.size.x)
		if Tunnel.may_open(arena, c) and not search.near.has(c):
			search.doors.append(Vector3(c.x, 0, c.y) * Arena.CELL)
	for k in 6:
		tries(new)
	if search.steps < 70 and (search.steps < 36 or not search.best):
		return
	var best: Array = search.best
	search = {}
	asked = false
	if not best: # nowhere to go: perhaps later, when more walls are gone
		waits = 12.0
		left -= 1
		return
	if arena.coop:
		arena.coop.net.tell("worm", ["comes", arena.wave] + best)
	goes.callv(best)

func tries(new: int) -> void:
	if search.doors.size() < 1:
		return
	var b: Vector3 = search.doors.pick_random()
	var a: Vector3 = search.doors.pick_random()
	var out := Vector3.ZERO
	if randf() < 0.45 or a == b: # over the parapet
		var c: Vector2i = arena.area.position + Vector2i(randi() % arena.area.size.x, randi() % arena.area.size.y)
		var to_side: Vector2i = arena.Floors.WAYS.pick_random()
		while arena.map.get(c, " ") != " " and arena.area.has_point(c): # to the edge on that side
			c += to_side
		c -= to_side
		out = Vector3(to_side.x, 0, to_side.y)
		a = arena.cell_center(c.x, c.y) + out * Arena.CELL / 2
		if arena.map.get(c, " ") not in ".#c" or Tunnel.mouths(arena).any(func(m: Vector3) -> bool: return m.distance_to(a) < 4):
			return
	elif [a, b].filter(func(d: Vector3) -> bool: return d not in Tunnel.mouths(arena)).size() > new:
		return
	var wide: float = 1.5 + search.steps * 0.2 # through where the player is, or at least near there
	var here: Vector3 = arena.player.position * FLAT + Vector3(randf_range(-wide, wide), 0, randf_range(-wide, wide))
	if search.steps > 30 and randf() < 0.7: # or anywhere
		here = (Vector3(arena.area.position.x, 0, arena.area.position.y) + Vector3(randf() * arena.area.size.x, 0, randf() * arena.area.size.y)) * Arena.CELL
	var walls := 0
	var was := false
	var first := (here - a).normalized()
	var second := (b - here).normalized()
	if a.distance_to(here) < 6 or b.distance_to(here) < 5 or first.dot(second) < 0.0 or out and first.dot(out) > -0.6:
		return
	for part: Array in [[a, here, first], [here, b, second]]:
		var far: float = part[0].distance_to(part[1])
		var beside: Vector3 = part[2].cross(Vector3.UP) * 1.25
		for i in ceili(far):
			var p: Vector3 = part[0] + part[2] * float(i)
			var edge := minf(p.distance_to(a), p.distance_to(b)) < 2.6 # the hole there has been looked at
			for spot: Vector3 in [p, p + beside, p - beside]:
				var c: Vector2i = Holes.cell_at(spot)
				var what: String = arena.map.get(c, " ")
				if edge and (what == " " or not out):
					continue
				if what not in ".#cDS" or search.near.has(c) or what == "#" and not arena.holes.may_fall(c):
					return
			var stone: bool = arena.map.get(Holes.cell_at(p), " ") == "#"
			walls += int(stone and not was)
			was = stone
	var long := a.distance_to(here) + b.distance_to(here)
	if long > 38:
		return
	var good := minf(walls, 3) * 4.0 - maxf(long - 24, 0) * 0.5 + randf() * 5 - here.distance_to(arena.player.position * FLAT) * 0.8 - 9.0 * float(a.distance_to(from) < 4 and out == over) - 5.0 * float(b.distance_to(to) < 4) + 3.0 * float(out != Vector3.ZERO and over == Vector3.ZERO)
	if good > search.good:
		search.good = good
		search.best = [a, here, b, out]

# The places the worm goes through, from far below up to the floor and down again.
func route(a: Vector3, by: Vector3, b: Vector3, out: Vector3) -> PackedVector3Array:
	var g := Vector3.UP * ground()
	var up := Vector3.UP
	var high := 2.05 if arena.shell else 3.0
	var first := (by - a).normalized()
	var last := (b - by).normalized()
	var all := PackedVector3Array()
	if out:
		for p: Array in [[4.4, -34.0], [4.4, -12.0], [4.2, -3.5], [3.0, 0.6], [0.9, 2.4]]:
			all.append(a + g + out * p[0] + up * p[1])
		all.append(a + g + first * 3.0 + up * 2.0)
	else:
		for p: Array in [[0.0, -34.0], [0.0, -10.0], [0.0, -2.4], [0.5, 0.9], [2.6, high], [5.0, minf(high, 2.0)]]:
			all.append(a + g + first * p[0] + up * p[1])
	all.append(by + g + up * 1.62)
	for p: Array in [[4.6, 1.8], [2.4, 2.05], [0.5, 0.8], [0.0, -2.4], [0.0, -10.0], [0.0, -34.0]]:
		all.append(b + g - last * p[0] + up * p[1])
	return all

# Everything for one pass, on every machine.
func goes(a: Vector3, past: Vector3, b: Vector3, out: Vector3) -> void:
	way = Look.Way.new(route(a, past, b, out))
	from = a
	by = past
	to = b
	over = out
	outside = out != Vector3.ZERO
	starts = maxf(way.reaches(ground() - 3.5) - 1.0, 0)
	ends = way.reaches(ground() - 3.0, true) + 1.0
	mood = "signs"
	t = 0.0
	s = starts
	cracked = 0
	shaken = 0.0
	gripped = GRIP
	grips = false
	held = 0.0
	meal.clear()
	junk.clear()
	arches.clear()
	left -= 1
	made[arena.wave] = [made.get(arena.wave, [0])[0] + 1, health]
	if not body:
		body = Look.new()
		arena.game.add_child(body)
	body.hide()
	var seen := {}
	var litter: Dictionary = arena.level.get_meta("litter", {})
	var was := false
	var at := starts
	while at < ends:
		var here := way.at(at)
		if here.origin.y > ground() - 0.6:
			var c := Holes.cell_at(here.origin)
			for k in 25:
				var next := c + Vector2i(k % 5 - 2, k / 5 - 2)
				var far: float = ((arena.cell_center(next.x, next.y) - here.origin) * FLAT).length()
				if arena.holes.kind(next) in ["#", "c", "D"]:
					if far < 2.6 and (next not in seen or far < seen[next][2]):
						seen[next] = [at if next not in seen else seen[next][0], next, far]
				elif next in litter and far < 2.0 and not junk.any(func(m: Array) -> bool: return m[1] == next):
					junk.append([at, next])
			var stone: bool = arena.map.get(c, " ") == "#"
			if stone and not was:
				arches.append([at, (here.origin + here.basis * Vector3.FORWARD * 0.9) * FLAT, -here.basis.z * FLAT])
			was = stone
		at += 0.5
	meal.assign(seen.values())
	meal.sort_custom(func(m: Array, n: Array) -> bool: return m[0] < n[0])
	for m: Vector3 in [b] if outside else [a, b]:
		Tunnel.digs(arena, m)
	arena.rush.listen_to(a + Vector3.UP * ground(), 2.6)
	if made[arena.wave][0] == 1:
		arena.hud.announce("THE FLOOR TREMBLES\nSomething eats through the tower")

func sounds(what: String, at: Vector3, pitch := 1.0, louder := 0.0) -> void:
	arena.only_here(func() -> void: arena.sounds.play(what, at * FLAT + Vector3.UP * (ground() + 1.0), pitch * randf_range(0.93, 1.07), louder, null, "worm"))

# --- On the way ---

func moves(delta: float) -> void:
	if not arena.holes.is_ready(): # a friend who has just come: first the walls that the worm has eaten so far, or the worm finds walls where the others have none
		return
	t += delta
	grows_hides()
	if mood == "signs":
		signs()
		if t >= SIGNS:
			mood = "goes"
			body.show()
			breaks_out()
		return
	if arena.coop and dealt and Engine.get_physics_frames() % 12 == 0:
		arena.coop.net.tell("worm", ["hurt", arena.wave, dealt])
		dealt = 0
	if health <= 0 and leads() and is_out():
		if arena.coop:
			arena.coop.net.tell("worm", ["dies", arena.wave, s])
		bursts(s)
		return
	var holds := gripped > 0 and holds_worm(delta) # the iron coffin stands in the way
	if holds != grips and arena.coop:
		arena.coop.net.tell("worm", ["held", arena.wave, s, holds])
	grips = holds
	held -= delta
	if holds or held > 0:
		body.place(way, s, clock, 0.25)
		return
	s += FAST * delta
	eats()
	if Engine.get_physics_frames() % 3 == 0:
		shoves()
	meets_player()
	carries_hides()
	body.place(way, s, clock)
	if s - Look.LONG > ends: # and the worm is gone, until the next time
		ends_pass()

func ends_pass() -> void:
	arena.hush(body.get_node_or_null("motor_worm_maw"))
	mood = ""
	waits = randf_range(RESTS[0], RESTS[1])
	made[arena.wave] = [made.get(arena.wave, [1])[0], maxi(health, 1)]
	body.hide()
	for b in hides:
		b.collision_layer = 0
	if left <= 0 and not gullet:
		sounds("worm_dive", to, 0.57, -5)

# Whether enough of the worm is over the floor for a death that everybody sees.
func is_out() -> bool:
	return s > starts + 14 and s < ends + 14

# A ball for each metre and a half of the worm, for the shots. One in each step while the signs run.
func grows_hides() -> void:
	if hides.size() > 16:
		return
	var b := StaticBody3D.new()
	b.collision_layer = 0
	b.set_meta("worm", self)
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	shape.shape.radius = Look.WIDE + 0.08
	b.add_child(shape)
	arena.game.add_child(b)
	hides.append(b)

# The line on the floor: cracks, dust that jumps up, dust from the ceiling, and the floor trembles under the player's boots.
func signs() -> void:
	var u := t / (SIGNS * 0.85)
	var under := way.at(lerpf(starts, ends, minf(u, 1))).origin * FLAT + Vector3.UP * (ground() - 2)
	arena.sounds.engine(body, "worm_bore", 0.68 + 0.4 * u, -7 * (1 - u), under)
	var step := starts + 4.0 + cracked * 1.3
	while step < ends - 3.0 and step < lerpf(starts, ends, u):
		cracked += 1
		var at: Vector3 = way.at(step).origin * FLAT + Vector3.UP * ground()
		if arena.map.get(Holes.cell_at(at), " ") != " ":
			arena.only_here(func() -> void:
				Wreck.cracks(arena, at + Vector3.UP * 0.02, 1.1, 3)
				var up: Arena.Bits.Burst = arena.burst(at + Vector3.UP * 0.1, Color("6a645a"), 14, 0.16)
				up.direction = Vector3.UP
				up.spread = 60
				up.fastest = 4.5
				up.life = 0.8
				if arena.shell:
					var down: Arena.Bits.Burst = arena.burst(at + Vector3.UP * (Arena.WALL_H - 0.1), Color("8a8278"), 18, 0.12)
					down.direction = Vector3.DOWN
					down.spread = 50
					down.fastest = 2.0
					down.life = 1.3)
			if cracked % 4 == 0:
				sounds("tooth_crack", at, 0.8)
		step += 1.3
	var far: float = (arena.player.position - from - Vector3.UP * ground()).length()
	arena.player.rattle((0.25 + 0.5 * t / SIGNS) * clampf(1.5 - far / 26, 0.35, 1.0))

# The first moment over the floor.
func breaks_out() -> void:
	var at := from + Vector3.UP * ground()
	arena.untold(func() -> void:
		if outside:
			Wreck.gap(arena, at, 3.6)
		else:
			Tunnel.mouth(arena, from))
	arena.only_here(func() -> void:
		Wreck.dust(arena, at + Vector3.UP * 0.5, 2.6)
		arena.dig(at, 4.0))
	arena.hush(body.get_node_or_null("motor_worm_bore"))
	sounds("worm_entry", from, 1.13 if outside else 0.92)
	arena.player.rattle(2.0 * clampf(1.6 - arena.player.position.distance_to(at) / 20, 0.4, 1.0))
# What shots meet goes along with the body.
func carries_hides() -> void:
	for i in hides.size():
		var at := way.at(s - 0.2 - i * 1.5).origin
		var out := at.y > ground() - 1.8 and at.y < ground() + 12
		hides[i].collision_layer = Arena.ENEMY if out else 0
		if out:
			hides[i].global_position = at

# Whatever is before the mouth: walls and crates, enemies, loose limbs.
func eats() -> void:
	var here := way.at(s)
	var ahead: Vector3 = -here.basis.z * FLAT
	var many := 0
	var was_quiet: bool = arena.quiet
	arena.quiet = true # every machine does the same
	while meal and meal[0][0] < s + 1.4 and many < 1 + int(meal[0][0] < s - 0.5):
		var m: Array = meal.pop_front()
		many += 1
		if arena.holes.kind(m[1]) == "c":
			arena.smash(m[1], ahead + Vector3.UP * 0.3)
		elif arena.holes.kind(m[1]) == "D":
			arena.holes.falls_too(m[1], ahead)
		elif arena.holes.kind(m[1]) == "#": # the wall may have come down meanwhile
			gnaws(m[1], m[2], ahead)
	if junk and junk[0][0] < s + 1.0: # a dead tree, bones
		arena.clings.tramples(junk.pop_front()[1], ahead)
	if arena.shell and here.origin.y > ground() + 1.3 and s > shaken + 2.8: # the ceiling comes down behind the mouth, with the lamps
		shaken = s
		arena.shell.open_roof(here.origin * FLAT + Vector3.UP * (ground() + Arena.WALL_H), 0.25)
	while arches and arches[0][0] < s - 1.0:
		var g: Array = arches.pop_front()
		Tunnel.arch(arena, g[1], atan2(g[2].x, g[2].z))
		sounds("tooth_crack", g[1], 0.72, 5)
	arena.quiet = was_quiet
	if s < ends + 1.5 and s > ends - 2.0 and to not in Tunnel.mouths(arena) and here.origin.y < ground() + 1.4:
		Tunnel.mouth(arena, to)
		sounds("worm_dive", to)
		arena.only_here(func() -> void: Wreck.dust(arena, to + Vector3.UP * (ground() + 0.3), 2.2))
	if here.origin.y < ground() - 1.2:
		arena.hush(body.get_node_or_null("motor_worm_maw"))
		return
	arena.sounds.engine(body, "worm_maw", 1.13 - 0.31 * smoothstep(starts, ends, s), -20.0 if gullet else 0.0, here.origin)
	if Engine.get_physics_frames() % 4 == 0: # dust and blood trail behind the mouth
		arena.only_here(func() -> void:
			var dust: Arena.Bits.Burst = arena.burst(here.origin * FLAT + Vector3.UP * (ground() + 0.2), Color("5c554b"), 9, 0.3)
			dust.smoke = true
			dust.rough = true
			dust.life = 1.6
			dust.slowest = 0.8
			dust.fastest = 4.0
			dust.damping = 2.5)
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and ((e.position - here.origin - ahead * 0.7) * FLAT).length() < EATS and absf(e.position.y - ground()) < 3.0:
			swallows(e, here.origin, ahead)
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		if g.global_position.distance_squared_to(here.origin) < EATS * EATS:
			if g.has_meta("warhead"): # down the throat
				g.queue_free()
				arena.explode(here.origin, 6.0)
				hurts(full)
			elif not g.has_meta("stray") and not g.has_meta("worth"):
				g.remove_from_group("gibs")
				g.queue_free()

# An enemy goes down the throat, also a brute. Giants, bosses and enemies who carry something are only thrown aside.
func swallows(e: Arena.Enemy, mouth: Vector3, ahead: Vector3) -> void:
	if e.health <= 0 or e.is_queued_for_deletion() or arena.player.holds.keeps(e):
		return
	if e.boss or e.giant or e.brings:
		arena.hurl(e, (ahead + ahead.cross(Vector3.UP) * (1 if randf() < 0.5 else -1)).normalized(), 24, 60)
		return
	var big: bool = e.kind == "brute"
	for k in 4 if big else 1:
		arena.spray(e.position + Vector3.UP * (1.1 + k * 0.4), (-ahead + Vector3.UP * 0.6).rotated(Vector3.UP, (k + 1) / 2 * (0.7 if k & 1 else -0.7)), 3.0 if big else 2.2)
	sounds("worm_gulp", mouth, 0.68 if big else 1.0, 4 if big else 0)
	eaten += 1
	purse += arena.per_head(e.points)
	e.points = 0 # the worm has the money now
	e.sliced = true
	arena.slay(e)
	Arena.rid(e)

# The worm's sides throw everybody over who stands too near.
func shoves() -> void:
	var all: Array = arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Arena.Enemy) -> bool: return arena.is_ours(e) and e.health > 0 and e.rising <= 0 and not e.giant and not e.clinging)
	for i in range(1, Look.RINGS, 3):
		var at: Vector3 = body.parts[i].origin
		if at.y < ground() - 0.8 or at.y > ground() + 3.5:
			continue
		for e: Arena.Enemy in all:
			var off: Vector3 = (e.position - at) * FLAT
			if off.length_squared() < 4.6 and not e.parts:
				arena.hurl(e, (off.normalized() + Vector3.UP * 0.35 - body.parts[i].basis.z * 0.5).normalized(), 12, 25)

# The player before the mouth is swallowed, and the player beside the worm is thrown aside.
func meets_player() -> void:
	var me: Node3D = arena.player
	if gullet or spares > 0 or arena.over or me.edge.how or me.flight.how or me.last.how:
		return
	var here := way.at(s)
	var ahead: Vector3 = -here.basis.z
	var off: Vector3 = me.position + Vector3.UP - here.origin
	if here.origin.y > ground() - 1.5 and (off * FLAT).length() < 1.75 and absf(off.y) < 2.6 and off.dot(ahead) > -0.6 and not me.suit:
		gullet = Gullet.new(self, "swallowed")
		if arena.coop:
			arena.coop.net.tell("noise", ["worm_gulp", 0.8, 3.0])
		return
	for i in range(0, Look.RINGS, 2):
		var at: Vector3 = body.parts[i].origin
		var side: Vector3 = (me.position - at) * FLAT
		var near := side.length()
		if near > 2.15 or at.y < ground() - 1.0 or absf(me.position.y + 1 - at.y) > 2.6:
			continue
		var out := side / near if near > 0.05 else body.parts[i].basis.x
		if (not me.suit or me.safe <= 0) and me.edge.shoved(out): # over the parapet
			sounds("worm_flank", at, 0.76, 3)
			return
		me.move_and_collide(out * minf(2.15 - near, 0.3)) # never into a wall
		me.velocity += out * 5.0 - body.parts[i].basis.z * 2.5
		me.rattle(1.2)
		if me.safe <= 0:
			me.hurt(18, at)
			me.safe = maxf(me.safe, 0.7)
			sounds("worm_flank", at, 0.76, 3)
		return

# The iron coffin holds the worm by the mouth, for a moment, and the mouth is soft.
func holds_worm(delta: float) -> bool:
	var me: Node3D = arena.player
	var here := way.at(s)
	var off: Vector3 = (me.position + Vector3.UP * 1.4 - here.origin)
	if not me.suit or off.length() > 3.0 or off.dot(-here.basis.z) < 0.2:
		return false
	gripped -= delta
	me.velocity = -here.basis.z * FLAT * 1.5
	me.rattle(0.9)
	if Engine.get_physics_frames() % 20 == 0:
		me.suit.hit(10, here.origin)
		sounds("tooth_crack", here.origin, 0.9, 4)
		arena.spray(here.origin, -here.basis.z + Vector3.UP * 0.4, 1.0)
	if gripped <= 0:
		me.suit.rocked(-here.basis.z * -1)
	return true

# The worm goes through a wall. Most of the wall over the hole stays up, if walls beside hold the blocks.
func gnaws(cell: Vector2i, far: float, ahead: Vector3) -> void:
	var spots: Array[Vector3] = []
	var middle: Vector3 = arena.cell_center(cell.x, cell.y)
	for k in range(-10, 11):
		var p := way.at(s + 1.0 + k * 0.4).origin
		if ((p - middle) * FLAT).length() < 3.4 and p.y > ground() - 0.5:
			spots.append(p)
	if spots:
		arena.holes.pierces(cell, spots, ahead, far < 1.05 and arena.holes.may_fall(cell))
		var chips: Arena.Bits.Burst = arena.burst(middle + Vector3.UP * (ground() + 1.6), Color("6a645a"), 40, 0.16)
		chips.direction = ahead
		chips.spread = 70
		chips.fastest = 9.0
		sounds("tooth_crack", middle, 1.05, 2)

# --- What hurts the worm ---

# A shot meets the worm (shots.gd and everything else that shoots). Returns whether the shot has met the worm at all.
func shot(what: Variant, at: Vector3, damage: float, dir: Vector3) -> bool:
	if is_instance_valid(what) and what is Node and what.has_meta("giant"): # flesh that is no enemy, too (colossus_hand.gd)
		what.get_meta("giant").shot(what, at, damage, dir)
		return true
	if is_instance_valid(what) and what is Node and what.has_meta("job") and arena.job: # a part of the floor's objective (job.gd)
		arena.job.shot(what, at, damage, dir)
		return true
	if arena.bowels and arena.bowels.shot(what, at, damage, dir): # flesh as well
		return true
	if not is_instance_valid(what) or not what is Node or not what.has_meta("worm"):
		return false
	if what.has_meta("throat"):
		if gullet:
			gullet.cuts(at, damage)
		return true
	if mood != "goes" or not body:
		return true
	var here := way.at(s)
	var mouth: bool = at.distance_to(here.origin) < 1.9 and dir.dot(here.basis.z) > 0.3
	var soft: bool = mouth or body.is_soft(at)
	if soft:
		arena.spray(at, -dir + Vector3.UP * 0.3, clampf(0.8 + damage / 200.0, 0.8, 2.4))
		body.flash = 1.0
		sounds("worm_flank", at, 1.15)
	else:
		arena.burst(at, Color("ffc060"), 7)
		sounds("worm_plate", at)
	arena.hud.hit_marker(mouth)
	hurts(int(damage * (2.0 if mouth else 1.0 if soft else PLATE)))
	return true

func blasted(at: Vector3, reach: float, damage: int) -> void:
	if is_instance_valid(arena.city.colossus.hand):
		arena.city.colossus.hand.shock(at, reach, damage)
	if mood == "goes" and damage >= 20 and range(0, Look.RINGS, 3).any(func(i: int) -> bool: return body.parts[i].origin.distance_to(at) < reach + Look.WIDE):
		body.flash = 1.0
		hurts(damage)

# A blow by hand, or the blade of the scythe: on the side of the worm that is within reach, or from inside.
func beaten(reach: float, damage: float) -> bool:
	if gullet:
		return gullet.hit()
	var me: Node3D = arena.player
	var eye: Vector3 = me.camera.global_position
	var ahead: Vector3 = -me.camera.global_basis.z
	if (mood != "goes" or not body or not hides) and not is_instance_valid(arena.city.colossus.hand):
		return false
	var hit: Dictionary = arena.ray(eye, eye + ahead * reach, Arena.ENEMY)
	return hit and shot(hit.collider, hit.position, damage, ahead)

func hurts(much: int) -> void:
	health -= much
	if arena.coop and not arena.quiet:
		dealt += much

# --- The end of the worm ---

# at: how far along the way the mouth is.
func bursts(at: float) -> void:
	if mood == "dying" or not way or not body:
		return
	s = at
	mood = "dying"
	t = 0.0
	parted = 0.0
	left = 0
	health = 0
	made[arena.wave] = [9, 1]
	body.show()
	body.place(way, s, clock, 0.5)
	for b in hides:
		b.collision_layer = 0
	var best := 6
	for i in range(6, Look.RINGS - 8): # the middle of what is over the floor
		if absf(body.parts[i].origin.y - ground() - 1.6) < 1.2 and absf(i - 22.0) < absf(best - 22.0):
			best = i
	body.splits = best
	arena.hush(body.get_node_or_null("motor_worm_maw"))
	arena.hush(body.get_node_or_null("motor_worm_bore"))
	sounds("worm_rears", body.parts[best].origin)

# First the worm rears and thrashes, then the worm comes apart in the middle, and both halves go on thrashing, slower and slower, until only skin is left.
func dies(delta: float) -> void:
	var was := t
	t += delta
	var middle: Vector3 = body.parts[body.splits].origin
	if t < 1.1:
		body.place(way, s + 1.5 * sin(t * 1.4), clock * 1.6, minf(t * 1.4, 1.0))
		arena.player.rattle(0.8)
		return
	if was < 1.1:
		parted = clock
		spills(middle)
	var u := t - 1.1
	var along: Vector3 = -body.parts[body.splits].basis.z * FLAT
	var throw := 2.4 * (1 - exp(-u * 3.0))
	var flat := smoothstep(LIES * 0.5, LIES, u)
	body.place(way, s, parted + 1.6 * (u - 0.4 * u * u / LIES), maxf(1.0 - u / (LIES * 0.55), 0.0), [along * throw + Vector3.DOWN * flat * 1.5, along * -throw + Vector3.DOWN * flat * 1.5])
	if u > LIES:
		mood = ""
		body.queue_free()
		body = null

# Everything that was in the worm comes out: blood for the whole floor, lumps of flesh, bullets, the money of the eaten, and some of the eaten get up again.
func spills(at: Vector3) -> void:
	sounds("worm_split", at)
	arena.player.shake = 2.0
	if gullet and gullet.how == "swallowed": # the player was in there
		gullet.spat(at * FLAT, "OUT OF THE WORM")
	arena.only_here(func() -> void:
		for k in 9:
			var out := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 9)
			arena.spray(at + out * 0.6, out + Vector3.UP * randf_range(0.3, 1.2), 3.0, "sheet")
		var red: Arena.Bits.Burst = arena.burst(at, Arena.BLOOD, 260, 0.2)
		red.direction = Vector3.UP
		red.spread = 85
		red.slowest = 4.0
		red.fastest = 15.0
		red.life = 1.6
		for k in 14:
			var size := Vector3(1.0, 0.7, 0.8) * randf_range(0.5, 1.3)
			var m := MeshInstance3D.new()
			m.mesh = Look.lump()
			var spot := at + Vector3(randf_range(-1, 1), randf_range(-0.8, 1.2), randf_range(-1, 1))
			arena.gib_body(m, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * 6).scaled(size), spot), AABB(-Vector3(0.45, 0.32, 0.36), Vector3(0.9, 0.64, 0.72)), (spot - at) * randf_range(3, 7) + Vector3.UP * randf_range(3, 9)))
	var rain := Arena.RedRain.new()
	rain.arena = arena
	rain.from = at
	arena.game.add_child(rain)
	if arena.quiet or not leads():
		return
	arena.carriers.lays("heap", Transform3D(Basis(), at * FLAT + Vector3.UP * (ground() + 1.0)), Vector3.UP * 3)
	arena.carriers.lays("axe", Transform3D(Basis(), at * FLAT + Vector3.UP * (ground() + 1.6)), Vector3(randf_range(-2, 2), 6, randf_range(-2, 2))) # one of the eaten had an axe
	arena.earn(500 + purse, true)
	var free: Array = Arena.Floors.WAYS.map(func(w: Vector2i) -> Vector3: return at + Vector3(w.x, 0, w.y) * 1.6).filter(func(p: Vector3) -> bool: return arena.map.get(arena.cell_of(p), " ") in ".S")
	for k in mini(eaten, STOMACH) if free and not arena.next else 0:
		var e: Arena.Enemy = arena.make_enemy("walker")
		e.position = free[k % free.size()] * FLAT + Vector3.UP * ground()
		arena.game.add_child(e)
		Arena.Wounds.start_legless(e)
		arena.alive += 1
		if arena.coop:
			arena.coop.born(e, arena.coop.next_prey(), arena.to_spawn)

# --- Friends ---

# A player hangs in the mouth of a tunnel, or is out again. When all players who stand are in a tunnel, the player who leads sends everybody down.
func steps_in(is_in: bool) -> void:
	inside[arena.coop.net.me] = is_in
	arena.coop.net.tell("worm", ["in", arena.wave, is_in])
	all_in()

func all_in() -> void:
	var here: Array = arena.coop.net.here.keys()
	if not leads() or not here.all(func(id: int) -> bool: return inside.get(id, false)) or arena.is_dark() or arena.next:
		return
	if not arena.memory.note(arena.wave - 1): # nobody knows any more what the floor below looks like
		return
	var note: PackedByteArray = arena.memory.notes[arena.wave - 1]
	arena.coop.net.tell("worm", ["down", arena.wave, note, gullet.from])
	all_down(note, gullet.from)

# at: the hole of the player who leads. The hole in the floor below is near that hole, for all friends the same.
func all_down(note: PackedByteArray, at: Vector3) -> void:
	if gullet and gullet.waits:
		gullet.under = at
		arena.memory.notes[arena.wave - 1] = note
		arena.player.last.site = null
		gullet.lets_slide()

func hear(who: int, v: Array) -> void:
	if v.size() < 3 or not v[0] is String or not v[1] is int or v[1] != arena.wave or arena.next and v[0] == "comes":
		return
	var fits: Callable = Arena.Coop.fits
	var was_quiet: bool = arena.quiet
	arena.quiet = true
	match v[0]:
		"in":
			if fits.call(v.slice(2), [TYPE_BOOL]):
				inside[who] = v[2]
				all_in.call_deferred()
		"down":
			if fits.call(v.slice(2), [TYPE_PACKED_BYTE_ARRAY, TYPE_VECTOR3]) and v[2].size() < 30000:
				all_down.call_deferred(v[2], v[3])
		"up":
			if fits.call(v.slice(2), [TYPE_VECTOR3]):
				if climb_of != arena.next: # the friends chose the other floor a moment ago
					looks_anew()
				climb = v[2].snappedf(Arena.CELL) * FLAT
		"comes":
			if fits.call(v.slice(2), [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3]) and v[2].distance_to(v[3]) > 3 and v[3].distance_to(v[4]) > 3 and mood != "dying":
				if not full or full == 1:
					awakes(0)
				goes(v[2], v[3], v[4], v[5])
		"held": # by a friend's iron coffin
			if fits.call(v.slice(2), [TYPE_FLOAT, TYPE_BOOL]) and mood == "goes":
				s = clampf(v[2], starts, ends + Look.LONG)
				held = GRIP if v[3] else 0.0
		"hurt":
			if fits.call(v.slice(2), [TYPE_INT]):
				health -= clampi(v[2], 0, full)
				if body:
					body.flash = 1.0
		"dies":
			if fits.call(v.slice(2), [TYPE_FLOAT]) and mood in ["signs", "goes"]:
				bursts(clampf(v[2], starts, ends + 20))
	arena.quiet = was_quiet

# For a friend who joins in the middle: how often the worm still comes, the health, where a column leads up, and the pass that goes on now: the way, and how far the
# worm is (below zero: seconds of the signs that are left), where the ceiling came down last, and which walls are still to be eaten. The holes are in the
# list of everything that is broken.
func state() -> Array:
	return [left, health, climb if climb.is_finite() else Vector3.ZERO, [from, by, to, over, s if mood == "goes" else t - SIGNS, shaken, meal, arches] if mood in ["signs", "goes"] else []]

func hear_state(v: Variant) -> void:
	if not v is Array or not Arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_ARRAY]):
		return
	if v[2] != Vector3.ZERO:
		climb = v[2].snappedf(Arena.CELL) * FLAT
		made[arena.wave] = made.get(arena.wave, [1, 1])
	if v[0] > 0 or v[3]:
		awakes(v[1])
	var fits: Callable = Arena.Coop.fits
	if fits.call(v[3], [TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_FLOAT, TYPE_ARRAY, TYPE_ARRAY]) and v[3][0].distance_to(v[3][1]) > 3 and v[3][1].distance_to(v[3][2]) > 3 and mood == "":
		goes(v[3][0], v[3][1], v[3][2], v[3][3])
		t = clampf(SIGNS + v[3][4], 0, SIGNS)
		if v[3][4] > 0: # the worm is out already
			mood = "goes"
			s = clampf(v[3][4], starts, ends + Look.LONG)
			body.show()
		shaken = v[3][5]
		junk.assign(junk.filter(func(m: Array) -> bool: return m[0] > s))
		meal.assign(v[3][6].filter(func(m: Variant) -> bool: return m is Array and fits.call(m, [TYPE_FLOAT, TYPE_VECTOR2I, TYPE_FLOAT])).slice(0, 300))
		arches.assign(v[3][7].filter(func(g: Variant) -> bool: return g is Array and fits.call(g, [TYPE_FLOAT, TYPE_VECTOR3, TYPE_VECTOR3])).slice(0, 9))
	left = clampi(v[0], 0, 4)

# --- The console ---

# The next floor of this tower with a worm.
func next_one() -> int:
	for n in range(maxi(arena.wave, 1) + 1, maxi(arena.wave, 1) + 40):
		if is_due(arena.tower_seed, n):
			return n
	return FROM

# The worm comes now, on whatever floor.
func calls() -> String:
	if arena.wave < 2 or arena.next or arena.crane or arena.slab or arena.rig or mood:
		return "Not here, and not now"
	if full == 1 or left <= 0:
		awakes(0)
	left = maxi(left, 3)
	asked = true
	return "Listen"
