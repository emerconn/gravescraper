extends Node3D
# Zombies that the player threw off the tower. Throwing a zombie off is the best way out of trouble, and from now on the throw is a loan: about half of the thrown zombies live, as long as
# the zombie has a head and an arm, and climb back up the outside, hand over hand, with every hole the player put in the zombie. The first thrown zombie, and
# some of the other thrown zombies, never get to the street: the zombie catches a ledge and hangs there by one hand, looking up. When the player leans over the edge
# (ledge.gd), the player sees the zombies down there: always on the player's side, because the zombies are after the player. A zombie that is hit lets go and
# takes along any zombie below. Two or three floors later, when a floor is nearly done and the player thinks the fight is over, the wind drops,
# nobody moves, and then there are hands on the parapet, first of all where the player can see the hands.
# Zombies that don't come back lie around the player's grave (strewn.gd).
# One thrown zombie is a dictionary, `climbing` has the zombies on the wall and `lying` the rest: the zombie's tag, kind, look, which pieces the zombie has lost
# (`gone`, as in coop.gd), the `holes`, who threw the zombie (`by`), and `body`, the zombie's node while the zombie hangs there. The node is made once
# and only moved while a player looks. When the zombie comes over the edge the same node goes live, so no zombie can be there twice.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Goals := preload("res://game/goals.gd")
const Bodies := preload("res://game/bodies.gd")
const Wounds := preload("res://game/wounds.gd")
const Deaths := preload("res://game/deaths.gd")
const LIVES := {walker = 52, runner = 52, spitter = 52, host = 52, brute = 30} # how many of a hundred. Nobody else ever comes back
const MOST := 24 # on the wall at once, and as many around your grave
const AFTER := 2 # floors from the first zombie who went over until the thrown zombies arrive. More, if the floor is a boss's or has a goal
const FEW := 3 # so many enemies are left when the floor goes quiet
const HUSH := 3.6 # seconds nothing moves
const PLANS := 0.25 # and so long before the end of the hush the places are worked out where the zombies come over: by where the player is and looks then
const SIGHTS := 3 # the floor stays quiet until the player can see so many places where the zombies could come from,
const PATIENT := 4.5 # but no longer than this, in seconds: any more, and nothing happens for too long
const ALL_IN := 1.3 # and then until the last hand is on the edge
const LAST := 2.4 # a brute gets there after all the other zombies, and the player hears the brute
const DARK := 2.6 # and so long the lamps stay out inside, so the player sees the zombies' eyes in the windows
const PEEKS := 0.9 # seconds the zombies hang there and look at the player
const DEEP := [4.2, 6.6, 9.6, 16.0, 26.0, 40.0] # how far below the edge the first zombie is, by how many floors are left
const TOP := [3.1, 2.1] # no higher than this, and in the hush
const STARTS := [12.0, 110.0] # seconds after the fall until a zombie sets off, and until the zombie has caught up with the rest
const CATCH := [3.7, 7.0] # so far down is the ledge that a zombie gets hold of on the way. The first zombie gets the nearest ledge, so the player sees the zombie
const HANGS := 3.0 # seconds the player looks at the zombie before the zombie starts to climb
const CREEPS := 0.38 # metres a second, while you look
const SCALES := 3.2 # and the usual zombies that climb over the edge, if the player is out there to see the climb
const LOW := 9.0 # from so far below the edge
const FAST := 1.3 # times as quick as before the fall. A runner would outrun the player at such a speed, so a runner only comes in rushes (be_moody in enemy.gd),
const WORN := 0.6 # and with so much of the old health: the fall was long
const TOUCH := 1.4 # metres: a falling zombie that passes a hanging zombie so closely takes the hanging zombie along
const DROP := 15.0 # m/s²
const SAYS := 2.4 # seconds after the first one ever that you're told
const STUCK := ["sign", "door", "light", "railing", "tyre", "hub"] # what the thrown zombies landed on
const GLARE := Color("ff0a02")


var arena: Node3D
var climbing: Array[Dictionary] = []
var lying: Array[Dictionary] = []
var first := 0 # the floor on which the first zombie on the wall went over
var phase := "" # hush, over
var t := 0.0 # seconds since that began
var coming: Array[Dictionary] = [] # zombies that arrive on this floor and aren't over the edge yet
var still := 0.0 # 1 when there's not a sound (sounds.gd)
var told := false # the player has been told who the zombies are
var back := 0.0 # seconds since a thrown zombie came over the edge, counted down
var edges: Array[Array] = [] # of this floor: [cell, which way is out, the middle of the edge]
var homes := {} # by the player who threw the zombies: where on the wall the zombies are. {cell, way, at, out, along, low, high, s}
var wall := StaticBody3D.new() # what the player's shots and falling zombies hit, only there when the wall matters
var lamp := OmniLight3D.new() # from the windows, on the zombies that hang there
var awake := 0.0 # seconds the zombies go on moving, because something fell past the edge
var seen := false # a player looks at the zombies
var crept := 0.0 # metres the zombies have come nearer because a player looks
var since := 0.0 # seconds on this floor
var left := 9 # floors until the zombies arrive
var next_scratch := 12.0
var next_home := 0.0
var hint := false # the player is at the edge, a zombie hangs there and the player has never seen a hanging zombie
var met := false # you have
var waited := 0.0 # seconds for the player to get to a place with a view of the zombies' arrival
var now := false # the player is there, or the wait has been long enough
var good := {} # by the player who threw the zombies: the places where the zombies could come over, best first
var taken: Array[Array] = [] # and the places the zombies have taken
var clock := 0.0

func _ready() -> void:
	wall.collision_layer = 0
	wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	add_child(wall)
	lamp.light_color = Color("ffb878")
	lamp.light_energy = 2.4
	lamp.omni_range = 12.0
	lamp.hide()
	add_child(lamp)

# --- Who goes over ---

func me() -> int:
	return arena.coop.net.me if arena.coop else 0

# A zombie has fallen past the edge, alive or not. Returns whether the zombie should go on falling, because a player may be looking.
func over(e: Node3D) -> bool:
	arena.bets.went_over(e)
	if arena.studio and arena.studio.live:
		arena.studio.live.went_over(e)
	var wall_there := has_wall(maxi(arena.wave, 1)) # or the zombie falls into the street like all other zombies
	var watched: bool = wall_there and arena.player.ledge.out_there() or homes.values().any(func(h: Dictionary) -> bool: return absf((e.position - h.at).dot(h.along) - h.s) < 5 and absf((e.position - h.at).dot(h.out)) < 5)
	if e.pieces.size() >= e.own and not e.boss and not e.giant and e.kind not in ["leech", "crow", "gargoyle", "floater"]:
		var lives: bool = e.health > 0 and survives(e)
		var r := record(e, lives, me())
		r.held = lives and wall_there and (climbing.is_empty() or hash([e.tag, 9]) % 100 < 40)
		note(r)
		if arena.coop and e.health > 0 and not arena.quiet:
			arena.coop.net.tell("owed", tell(lying[-1] if not lives else climbing[-1]))
		if watched and r.get("state") == "climbs" and r.held: # the player sees the zombie get hold of the ledge
			catches(r, e)
			return false
	return watched

# Whether the zombie hangs on a ledge now, and never gets to the street.
func caught(e: Node3D) -> bool:
	return climbing.any(func(r: Dictionary) -> bool: return r.tag == e.tag and r.held)

func survives(e: Node3D) -> bool:
	return climbing.size() < MOST and e.kind in LIVES and (e.gear == null or e.gear.what != "bomb") and not e.pieces[1].has("gone") and not e.is_lost(1) and not (e.armless(3) and e.armless(5)) and hash(e.tag) % 100 < LIVES[e.kind]

func record(e: Node3D, lives: bool, by: int) -> Dictionary:
	var holes := {}
	for i in e.own:
		var piece: Dictionary = e.pieces[i]
		if piece.has("cells") and not piece.has("gone") and not piece.has("gear"): # gear that the zombie carried is down there
			holes[i] = {}
			for key: String in ["cells", "cuts", "left", "box"]:
				if piece.has(key):
					holes[i][key] = piece[key]
	return {tag = e.tag, kind = e.kind, look = e.look, gone = arena.Coop.gone_of(e), holes = holes, by = by, wave = arena.wave, lives = lives, burnt = e.skin.albedo_color == Arena.CHAR,
		stuck = e.get_meta("stuck", ""), held = false}

func note(r: Dictionary, told_so := false) -> void:
	if (climbing + lying).any(func(o: Dictionary) -> bool: return o.tag == r.tag):
		return
	if not r.lives or climbing.size() >= MOST:
		r.lives = false
		lie_down(r)
		return
	if not r.has("held"):
		r.held = false
	if r.stuck == "" and not told_so and not r.held and hash([r.tag, 1]) % 100 < 65: # the zombie lay in the street
		r.stuck = STUCK[hash([r.tag, 2]) % STUCK.size()]
	r.merge({body = null, state = "climbs", when = since, watched = 0.0, down = CATCH[0] if climbing.is_empty() else lerpf(CATCH[0], CATCH[1], hash([r.tag, 10]) % 100 / 100.0), aside = 0.0, stride = hash(r.tag) % 60 / 10.0, sees = 0.0, speed = Vector3.ZERO, spin = Vector3.ZERO, spot = [], under = false, comes = 0.0})
	r.catch = r.down
	climbing.append(r)
	reckon()

# When the thrown zombies arrive depends on the first zombie that is still on the wall.
func reckon() -> void:
	var there := climbing.filter(func(r: Dictionary) -> bool: return r.state != "falls")
	if there:
		first = there.reduce(func(least: int, r: Dictionary) -> int: return mini(least, r.wave), 999)
	forecast()

# The zombie has caught a ledge and hangs there by one hand, until the player has had a good look. Then the zombie climbs.
func hanging(r: Dictionary) -> bool:
	return r.held and since - r.when < 45 and r.watched < HANGS and phase == ""

# The zombie came down, and now the zombie leaps at the wall.
func catches(r: Dictionary, e: Node3D) -> void:
	var from: Vector3 = e.parts[0].global_position if e.parts else e.position + Vector3.UP
	r.body = build(r, self)
	r.catch = maxf(Arena.floor_y(arena.wave) - from.y + 2.5, CATCH[0])
	r.down = r.catch
	r.flung = [from, clock]

# The first time ever: how the player learns that thrown zombies come back, and that the player can look.
func lesson() -> void:
	if arena.hud.learnt("held on") > 0 or DisplayServer.get_name() == "headless":
		return
	for r in climbing:
		if r.held and r.by == me() and hanging(r) and since - r.when > SAYS:
			arena.hud.teach("held on", "THAT ONE HELD ON\nWalk on into the edge, and look down", func() -> bool: return r in climbing and r.held and hanging(r), heard_below)
			return

func heard_below() -> void:
	sound("wall_load", arena.player.position + Vector3.DOWN * 7)
	sound("still_alive", arena.player.position + Vector3.DOWN * 6)

func lie_down(r: Dictionary) -> void:
	lying.append(r)
	if lying.size() > MOST:
		lying.pop_front()

# A thrown zombie as the player left the zombie: with the missing pieces, every hole, and what the zombie landed on. The zombie does nothing alone.
func build(r: Dictionary, under: Node3D) -> Node3D:
	var e: Node3D = arena.make_enemy(r.kind)
	e.look = r.look
	under.add_child(e)
	for group in e.get_groups(): # a dead necromancer by your grave would count as one
		e.remove_from_group(group)
	e.set_physics_process(false)
	e.collision_layer = 0
	e.hull.disabled = true
	e.rising = 0.0
	if e.brood: # that got out on the way down
		e.brood.queue_free()
		e.brood = null
	for i in range(1, e.own):
		if r.gone >> i & 1:
			e.vanish(e.pieces[i])
	for i: int in r.holes:
		if not e.pieces[i].has("gone"):
			e.pieces[i].merge(r.holes[i], true)
			Wounds.redraw(e, i)
	e.torn = false
	if r.burnt:
		e.skin.albedo_color = Arena.CHAR
		Deaths.burn_clothes(e)
	if r.stuck:
		wear(e, r.stuck)
	throws_shadow(e, false)
	return e

# Two dozen zombies on the wall, and nothing there for a shadow to fall on.
func throws_shadow(e: Node3D, does: bool) -> void:
	for i in e.own:
		if e.pieces[i].mesh:
			e.pieces[i].mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if does else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# For the console and the tests: so many zombies went over some floors ago, and what the player had shot off the zombies.
func owe(many: int, floors_ago := AFTER, lives := true) -> void:
	for k in many:
		var gone := 0
		for i: int in [[], [3, 8], [5, 10], [2, 7], [4, 9], [8], [10], [7], [2, 4, 7, 9], [4, 9, 5, 10], []][(k * 7 + arena.wave) % 11]:
			gone |= 1 << i
		var r := {tag = randi(), kind = ["walker", "runner", "walker", "spitter", "host", "walker", "runner"][k % 7] if k != 11 else "brute", look = randi() % Bodies.LOOKS, gone = gone, holes = {}, by = me(), wave = arena.wave - floors_ago, lives = lives, burnt = k % 9 == 8, stuck = ""}
		note(r)
		if lives and k % 2:
			r.body = build(r, self)
			for n in 3:
				var i: int = [0, 1, 0, 3, 5].pick_random()
				if not r.body.pieces[i].has("gone"):
					arena.Gore.carve(r.body.pieces[i], Vector3(randf_range(-0.2, 0.2), randf_range(-0.15, 0.2), -0.15), 0.12)
					r.body.pieces[i].erase("torn")
					arena.Gore.loose(r.body.pieces[i])
					Wounds.redraw(r.body, i)
			r.holes = record(r.body, true, me()).holes
			r.body.hide()
	for r in climbing:
		r.when = -999.0
	reckon()
	if arena.coop:
		for r in climbing + lying:
			if r.by == me():
				arena.coop.net.tell("owed", tell(r))

# --- What the street left in the thrown zombies ---

static func wear(e: Node3D, what: String) -> void:
	e.set_meta("stuck", what)
	var side := 1.0 if e.look % 2 else -1.0
	var on: MeshInstance3D = e.pieces[1 if what == "hub" else 0].mesh
	var thing := Bodies.prop("stuck_" + what, things()[what])
	thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(thing)
	match what:
		"sign": thing.transform = Transform3D(Basis.from_euler(Vector3(0.75, 0.25 * side, 0.3 * side)), Vector3(0.1 * side, 0.0, 0.0))
		"door": thing.transform = Transform3D(Basis.from_euler(Vector3(0.12, 0.35 * side, 0.2 * side)), Vector3(0.42 * side, -0.12, 0.02))
		"light": thing.transform = Transform3D(Basis.from_euler(Vector3(-0.25, 0.2, 0.5 * side)), Vector3(0.26 * side, 0.3, 0.12))
		"railing": thing.transform = Transform3D(Basis.from_euler(Vector3(1.25, 0.15, 0.2 * side)), Vector3(0, -0.02, 0))
		"tyre": thing.transform = Transform3D(Basis.from_euler(Vector3(0.18, 0.4, 0.16 * side)), Vector3(0, 0.02, 0))
		"hub": thing.transform = Transform3D(Basis.from_euler(Vector3(0.2, 0.5 * side, 0.9 * side)), Vector3(0.13 * side, 0.16, 0.02))

static func things() -> Dictionary:
	var red := Arena.glow(Color("ff3020"), 2.6)
	return {
		sign = [["7c8488", Vector3(0.055, 2.1, 0.055), Vector3(0, 0.25, 0)], ["b01818", Vector3(0.46, 0.3, 0.03), Vector3(0, 1.12, 0)], ["b01818", Vector3(0.3, 0.46, 0.028), Vector3(0, 1.12, 0)], ["e8e4d8", Vector3(0.36, 0.075, 0.045), Vector3(0, 1.12, 0)], ["5a5f62", Vector3(0.09, 0.1, 0.09), Vector3(0, -0.84, 0)]],
		door = [["d8a018", Vector3(0.07, 0.56, 1.0), Vector3(0, -0.1, 0)], ["191714", Vector3(0.08, 0.1, 1.0), Vector3(0.004, 0.06, 0)], ["b88510", Vector3(0.06, 0.05, 0.96), Vector3(0, 0.62, 0.04)], ["b88510", Vector3(0.06, 0.46, 0.05), Vector3(0, 0.4, 0.5)], ["b88510", Vector3(0.06, 0.5, 0.05), Vector3(0, 0.4, -0.36), Vector3(0.45, 0, 0)],
			["d8d4cc", Vector3(0.05, 0.04, 0.16), Vector3(0.05, 0.1, 0.32)], ["26221e", Vector3(0.05, 0.4, 0.8), Vector3(-0.03, -0.12, 0)], ["8a5a10", Vector3(0.075, 0.14, 0.34), Vector3(0, -0.42, -0.3)]],
		light = [["2e2a16", Vector3(0.26, 0.76, 0.2), Vector3(0, 0.12, 0)], ["c89a18", Vector3(0.3, 0.8, 0.12), Vector3(0, 0.12, 0.06)], [red, Vector3(0.15, 0.15, 0.05), Vector3(0, 0.37, -0.11)], ["3a2c08", Vector3(0.15, 0.15, 0.04), Vector3(0, 0.12, -0.11)], ["0c3018", Vector3(0.15, 0.15, 0.04), Vector3(0, -0.13, -0.11)], ["1c1c1c", Vector3(0.04, 0.5, 0.04), Vector3(0.05, 0.66, 0.05), Vector3(0.3, 0, 0.5)]],
		railing = [["1b1d20", Vector3(0.05, 1.5, 0.05), Vector3(-0.17, 0, 0)], ["1b1d20", Vector3(0.05, 1.5, 0.05), Vector3(0.05, 0.06, 0)], ["1b1d20", Vector3(0.05, 1.3, 0.05), Vector3(0.27, -0.06, 0)], ["1b1d20", Vector3(0.62, 0.05, 0.06), Vector3(0.05, -0.5, 0)], ["1b1d20", Vector3(0.6, 0.05, 0.06), Vector3(0.06, 0.52, 0)],
			["8a1410", Vector3(0.075, 0.2, 0.075), Vector3(-0.17, 0.78, 0)], ["8a1410", Vector3(0.075, 0.2, 0.075), Vector3(0.05, 0.84, 0)], ["34373a", Vector3(0.075, 0.12, 0.075), Vector3(0.27, 0.62, 0)]],
		tyre = range(10).map(func(k: int) -> Array: return ["161616" if k % 2 else "1e1e1d", Vector3(0.3, 0.2, 0.17), Vector3(sin(k * TAU / 10), 0, cos(k * TAU / 10)) * 0.44, Vector3(0, k * TAU / 10, 0)]),
		hub = [["aeb4b8", Vector3(0.36, 0.05, 0.22), Vector3.ZERO], ["aeb4b8", Vector3(0.22, 0.05, 0.36), Vector3.ZERO], ["9aa0a4", Vector3(0.31, 0.048, 0.31), Vector3.ZERO], ["5a6064", Vector3(0.12, 0.075, 0.12), Vector3.ZERO]],
	}

# --- Where the zombies are on the wall ---

# A new floor. The wall under a new floor is a different wall.
func begin() -> void:
	phase = ""
	coming.clear()
	homes.clear()
	edges.clear()
	since = 0.0
	crept = 0.0
	waited = 0.0
	good.clear()
	taken.clear()
	next_scratch = randf_range(14, 22)
	for r in climbing:
		r.when = -999.0
		r.spot = []
		r.under = false
		if r.state == "waits":
			r.state = "climbs"
			r.body.remove_from_group("hanging")
	reckon()

# Whether the thrown zombies come on this floor: an ordinary floor, long enough after the first zombie went over.
func due_on(n: int) -> bool:
	if n == Arena.Rest.FROM and arena.hud.learnt("heap") == 0: # that one belongs to what climbs out of the grave
		return false
	return not climbing.is_empty() and n >= first + AFTER and n % Arena.BOSS_EVERY != 0 and Goals.of(arena.tower_seed, n) == "" and has_wall(n)

# Whether there's a tower under the floor. A floor that hangs from a crane has nothing the zombies could climb.
func has_wall(n: int) -> bool:
	return Floors.plan_of(arena.tower_seed, n) not in ["crane", "lift"]

func forecast() -> void:
	left = 0
	while left < 6 and not due_on(maxi(arena.wave, 1) + left):
		left += 1

# Every place where you can look or climb over, worked out once a floor.
func survey() -> void:
	for at: Vector2i in arena.map:
		if arena.map[at] == " ":
			continue
		for way: Vector2i in Floors.WAYS:
			if open_air(at, way) and not (arena.rift and arena.rift.strip.has_point(at + way)):
				edges.append([at, way, arena.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) + Vector3.UP * Arena.floor_y(arena.wave)])

func open_air(at: Vector2i, way: Vector2i) -> bool:
	return arena.map.get(at, " ") != "T" and arena.map.get(at + way, " ") == " " and arena.map.get(at + way * 2, " ") == " " and not (arena.rig and Vector3i(at.x + way.x, -1, at.y + way.y) in arena.rig.rig.decks)

# The wall that everybody this player threw off climbs.
func settle(by: int, at: Vector2i, way: Vector2i, s := 0.0) -> void:
	wall.collision_layer = 0 # the wall may be a different wall now
	var side := Vector2i(absi(way.y), absi(way.x))
	var ends := [0, 0]
	for k in 2:
		var on := side * (k * 2 - 1)
		while ends[k] < 6 and arena.map.get(at + on * (ends[k] + 1), " ") != " " and arena.map.get(at + on * (ends[k] + 1) + way, " ") == " ":
			ends[k] += 1
	homes[by] = {cell = at, way = way, out = Vector3(way.x, 0, way.y), along = Vector3(side.x, 0, side.y), at = arena.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) + Vector3.UP * Arena.floor_y(arena.wave),
		low = -ends[0] * 2 - 0.45, high = ends[1] * 2 + 0.45, s = s}

func place_of(by: int) -> Vector3:
	return arena.coop.place_of(by) if arena.coop and by != me() else arena.player.position

# Under the player who threw the zombies, if no player can see how the zombies got there.
func follow() -> void:
	if edges.is_empty() and has_wall(maxi(arena.wave, 1)):
		survey()
	for by: int in climbing.map(func(r: Dictionary) -> int: return r.by):
		if homes.has(by) and arena.coop and by != me(): # the friend's machine says where the friend's zombies are
			continue
		var from := place_of(by)
		var best: Array = []
		for e in edges:
			if not best or e[2].distance_squared_to(from) < best[2].distance_squared_to(from):
				best = e
		if best and (not homes.has(by) or homes[by].cell != best[0] or homes[by].way != best[1]):
			settle(by, best[0], best[1])

# Where the k-th of n is, or wants to be: x along the wall, y how far below the floor.
func berth(r: Dictionary, k: int, n: int, h: Dictionary) -> Vector2:
	var row := 0 # two zombies in front, and more in every row behind, or the player would see only the first zombie
	var lanes := mini(2, n)
	while k >= lanes and row < 9:
		k -= lanes
		n -= lanes
		row += 1
		lanes = clampi(row + 2, 1, mini(5, maxi(n, 1)))
	var wide := minf([2.4, 2.1, 1.9, 1.7][mini(row, 3)], (h.high - h.low) / maxf(lanes - 1, 1))
	var x := (k - (lanes - 1) / 2.0) * wide + (hash([r.tag, 3]) % 100 / 100.0 - 0.5) * 0.5
	var depth: float = DEEP[mini(left, 5)]
	var nearest: float = DEEP[left - 1] * 1.15 if left > 0 else TOP[0]
	depth = maxf(lerpf(depth, nearest, 0.6 * (1 - exp(-since / 70))) - crept, nearest)
	if phase == "hush":
		depth = lerpf(depth, TOP[1], smoothstep(0, HUSH * 0.9, t))
	depth += row * 1.8 + row * row * 0.6 + (hash([r.tag, 4]) % 100 / 100.0 - 0.5) * 1.1 * float(row > 0)
	if r.held and r.wave == arena.wave and phase == "":
		return Vector2(clampf(h.s + x, h.low, h.high), minf(depth, r.catch) if not hanging(r) else r.catch)
	if r.spot and phase == "over": # up to where the zombie comes over
		return Vector2(clampf((r.spot[0] - h.at).dot(h.along), h.low, h.high), 0.25 if r.under else depth)
	if r.wave == arena.wave and since - r.when < STARTS[1]: # the zombie has only just landed
		depth = lerpf(Arena.floor_y(arena.wave) - arena.City.STREET - 2, depth + 8, smoothstep(STARTS[0], STARTS[1], since - r.when))
	return Vector2(clampf(h.s + x, h.low, h.high), depth)

func at_wall(h: Dictionary, x: float, down: float) -> Vector3:
	return h.at + h.along * x + Vector3.DOWN * down + h.out * (0.16 + 0.75 * smoothstep(2.9, 1.9, down)) # around the parapet, which sticks out

# --- Every step ---

func _physics_process(delta: float) -> void:
	since += delta
	still = move_toward(still, float(phase == "hush"), delta * (2.6 if phase == "hush" else 5.0))
	if back > 0:
		back -= delta
		if Engine.get_physics_frames() % 6 == 0:
			if not told:
				recognize()
			stare()
	if climbing.is_empty() and phase == "":
		if lamp.visible:
			sleep()
		return
	clock += delta
	if arena.next and phase:
		finish()
	if phase:
		t += delta
		if coming.is_empty():
			finish()
		elif phase == "hush":
			quiver(delta)
		else:
			if arena.shell and t - delta < HUSH + DARK and t >= HUSH + DARK:
				arena.shell.cut_power(false)
			face_to_face()
	if awake > 0 or seen or Engine.get_physics_frames() % 3 == 0:
		fall_past()
	var looks: bool = arena.player.ledge.out_there() and has_wall(maxi(arena.wave, 1))
	if looks and not seen:
		look_over()
	elif seen and not looks:
		tell_home()
	awake -= delta
	var fallers := climbing.any(func(r: Dictionary) -> bool: return r.state == "falls")
	if looks or awake > 0 or fallers or phase:
		move_all(delta, looks)
	elif lamp.visible or wall.collision_layer:
		sleep()
	seen = looks
	if not looks and not phase:
		next_home -= delta
		if next_home <= 0 and not fallers:
			next_home = 1.0
			follow()
			hint = not met and has_wall(maxi(arena.wave, 1)) and climbing.any(func(r: Dictionary) -> bool: return r.by == me() and berth(r, 0, 1, homes.get(me(), {s = 0.0, low = 0.0, high = 0.0, at = Vector3.ZERO, along = Vector3.ZERO})).y < 22) and not arena.player.ledge.find(arena.player.position, -arena.player.basis.z, 1.6).is_empty()
			lesson()
			var bare := climbing.filter(func(r: Dictionary) -> bool: return not r.body) # one at a time, long before anybody looks
			if bare:
				bare[0].body = build(bare[0], self)
				bare[0].body.hide()
		scratch(delta)
	if arena.city.kaboom.sweeping() and arena.city.kaboom.over_you:
		for r in climbing:
			if r.state != "falls":
				if r.body:
					arena.city.kaboom.kindle(r.body, 5.0)
				let_go(r, arena.city.kaboom.way * randf_range(8, 16) + Vector3.UP * 3, true)

# The player leans out: the zombies are under the player, wherever the player leans out.
func look_over() -> void:
	var edge: Dictionary = arena.player.ledge.where()
	var at: Vector2i = arena.cell_of(edge.at - edge.out * 0.5)
	var way := Vector2i(roundi(edge.out.x), roundi(edge.out.z))
	if arena.map.get(at, " ") != " " and arena.map.get(at + way, " ") == " " and (not homes.has(me()) or homes[me()].cell != at or homes[me()].way != way) and climbing.all(func(r: Dictionary) -> bool: return r.state == "climbs"):
		settle(me(), at, way)
	tell_home()
	for r in climbing:
		if not r.body:
			r.body = build(r, self)
		r.sees = -0.25 - hash([r.tag, 5]) % 100 / 80.0
	snap()

func tell_home() -> void:
	if arena.coop and homes.has(me()):
		arena.coop.net.tell("wall", [arena.wave, homes[me()].cell, homes[me()].way, homes[me()].s, arena.player.ledge.out_there()])

# Whether a player is out there over the edge, looking at the zombies.
func leans(by: int) -> bool:
	return arena.player.ledge.out_there(0.2) if by == me() else homes.has(by) and homes[by].get("leans", false)

# Puts all the zombies where the zombies would be by now.
func snap() -> void:
	each_group(func(h: Dictionary, all: Array) -> void:
		for k in all.size():
			if all[k].state == "climbs":
				var to := berth(all[k], k, all.size(), h)
				all[k].aside = to.x
				all[k].down = to.y
				if all[k].body:
					hang(all[k], h)
					all[k].body.reset_physics_interpolation())

func each_group(what: Callable) -> void:
	if homes.is_empty():
		follow()
	for by: int in homes:
		var all := climbing.filter(func(r: Dictionary) -> bool: return r.by == by)
		if all:
			what.call(homes[by], all)

func hang(r: Dictionary, h: Dictionary) -> void:
	r.body.transform = Transform3D(Basis(h.out.cross(Vector3.DOWN), h.out, Vector3.DOWN), at_wall(h, r.aside, r.down))

func move_all(delta: float, looks: bool) -> void:
	var p = arena.player
	if looks:
		var h: Dictionary = homes.get(me(), {})
		if left > 0 or phase == "":
			crept += CREEPS * delta
		if h: # and the zombies go along with the player
			var before: float = h.s
			h.s = move_toward(h.s, clampf((p.position - h.at).dot(h.along), h.low, h.high), delta * 1.5)
			if absf(h.s - before) > 0.001 and Engine.get_physics_frames() % 30 == 0:
				tell_home()
			lamp.position = at_wall(h, h.s, 6.5) + h.out * 2.2
	lamp.visible = looks
	set_wall()
	each_group(func(h: Dictionary, all: Array) -> void:
		for k in all.size():
			var r: Dictionary = all[k]
			if not r.body:
				if Engine.get_physics_frames() % 4 == 0: # one now and then
					r.body = build(r, self)
				else:
					continue
			r.body.show()
			if r.state == "climbs":
				climb(r, h, berth(r, k, all.size(), h), delta, looks))
	for r in climbing.duplicate():
		if r.state == "falls":
			fall(r, delta)
		elif r.state == "waits":
			wait(r, delta)

# The part of the wall with the zombies is only solid while a player or something falling is out there.
func set_wall() -> void:
	if homes.is_empty() or wall.collision_layer:
		return
	var h: Dictionary = homes.get(me(), homes.values()[0])
	var long: float = h.high - h.low + 1.4
	var top: float = -Arena.SLAB_H - 0.03
	wall.get_child(0).shape.size = Vector3(long, 160, 1) if absf(h.along.x) > 0.5 else Vector3(1, 160, long)
	wall.position = h.at + h.along * (h.high + h.low) / 2 - h.out * 0.5 + Vector3.UP * (top - 80)
	wall.force_update_transform() # or the wall is solid for a step in the old place, and pushes the player back from the edge
	wall.collision_layer = Arena.WORLD

func sleep() -> void:
	lamp.hide()
	wall.collision_layer = 0
	for r in climbing:
		if r.body:
			r.body.hide()
			r.body.collision_layer = 0
			r.body.hull.disabled = true

# Every machine works out alone what the zombies do on the wall, so friends aren't told about the sounds.
func sound(what: String, at: Vector3, pitch := 1.0, louder := 0.0, on: Node3D = null) -> void:
	arena.untold(arena.play.bind(what, at, pitch, louder, on))

# --- How the zombies climb ---

# Hand over hand, in heaves, flat against the wall. Then the zombies notice the player, one after another, and look up.
func climb(r: Dictionary, h: Dictionary, to: Vector2, delta: float, looks: bool) -> void:
	var e: Node3D = r.body
	if r.down > 60 and not looks:
		return
	var hurries: float = 1.0 + clampf((r.down - to.y) * 0.5, 0, 5) + 3.0 * float(phase == "hush")
	var lurches: float = 0.25 + 1.5 * sin(r.stride) ** 2
	var up := minf(maxf(r.down - to.y, 0), (CREEPS * 1.6 * hurries * lurches if not r.under or phase != "over" else 5.0) * delta) # the last stretch in one go
	r.down -= up
	r.aside = move_toward(r.aside, to.x, delta * (1.1 if not r.under else 3.5))
	var blind: bool = r.sees < 0.4
	r.sees = minf(r.sees + delta * 2.2, 1.0) if looks else 0.0
	if looks and r.sees > 0.7 and r.down < 25 and r.by == me():
		r.watched += delta
		met = true
	if blind and r.sees >= 0.4 and r.down < 26: # the zombie has noticed the player
		sound(arena.Sfx.Foley.CALLS.get(r.kind, "groan"), e.position, e.throat * randf_range(0.8, 0.95), 2)
	var was := e.position
	hang(r, h)
	if e.hull.disabled:
		e.clinging = true
		lie_flat(e)
	r.stride += up * TAU / 1.5 + delta * (0.5 if up < 0.001 else 0.0)
	if r.has("flung"): # the zombie only just got hold of the ledge
		var since_then: float = (clock - r.flung[1]) / 0.3
		if since_then < 1:
			e.position = r.flung[0].lerp(e.position, ease(since_then, 1.6))
		else:
			r.erase("flung")
			e.flinch = 1.0
			r.swings = 1.0
			sound("wall_load", e.position)
			arena.burst(e.position + h.out * 0.2, Color("7d766a"), 26, 0.09)
	if hanging(r) or r.get("swings", 0.0) > 0.01: # by one hand, and the whole body swings from there
		r.swings = maxf(r.get("swings", 0.0) - delta * 0.4, 0.22 if hanging(r) else 0.0)
		var grip: Vector3 = e.transform * Vector3(0.1, 0, -0.75)
		var swung := Basis(h.out, sin(clock * 2.6 + r.stride) * 0.85 * r.swings)
		e.transform = Transform3D(swung * e.basis, grip + swung * (e.position - grip))
	if was.distance_to(e.position) > 1: # another wall, or nobody looked for a while
		e.reset_physics_interpolation()
	var far: float = e.position.distance_to(arena.player.camera.global_position)
	var every := 2 if far < 7 else 4 if far < 18 else 8 # the zombies are slow, and each zombie is a lot of work
	if (Engine.get_physics_frames() + hash(r.tag)) % every:
		return
	pose(r, delta * every, far)
	if up > 0 and far < 16 and randf() < delta * 0.9:
		sound("wall_fingers", e.position, randf_range(0.83, 1.23), -2)

# The zombie's hull, as the zombie lies against the wall.
func lie_flat(e: Node3D) -> void:
	e.collision_layer = Arena.ENEMY
	e.collision_mask = 0
	e.hull.disabled = false
	e.hull.shape.radius = 0.44
	e.hull.shape.height = 1.9 * e.size
	e.hull.rotation = Vector3(PI / 2, 0, 0)
	e.hull.position = Vector3(0, 0.3, -0.05)

# A usual zombie that comes over the edge, on the way up to the edge: because the player is out there and would see the zombie start in thin air.
func starts_below(e: Node3D) -> void:
	e.below = LOW * randf_range(0.85, 1.2)
	e.set_meta("scales", {body = e, tag = e.get_instance_id(), stride = randf() * TAU, sees = 0.0, down = LOW, held = false})
	e.usual_eyes()
	lie_flat(e)
	scale_wall(e, 0.0)

func scale_wall(e: Node3D, delta: float) -> void:
	var r: Dictionary = e.get_meta("scales")
	var out: Vector3 = e.vaults
	var up: float = SCALES * (1 if arena.player.ledge.out_there() else 2.5) * (0.3 + 1.4 * sin(r.stride) ** 2) * delta
	e.below -= up
	r.stride += up * TAU / 1.5
	r.sees = minf(r.sees + delta, 1.0) if e.below < 6 else 0.0
	var down: float = maxf(e.below, 0) + 0.3 + Arena.PARAPET_H - e.lip
	e.transform = Transform3D(Basis(out.cross(Vector3.DOWN), out, Vector3.DOWN), e.lands_at + out * lerpf(e.hugs, e.juts + 0.06, smoothstep(2.9, 1.9, down)) + Vector3.DOWN * down)
	if Engine.get_physics_frames() % 2 == 0:
		pose(r, delta * 2, e.position.distance_to(arena.player.camera.global_position))
	if e.below <= 0: # there's the edge
		e.rising = e.RISE * 0.74
		up_over(e)
		e.collision_mask = Arena.SOLID | Arena.FENCE # as before the climb (lie_flat), or the enemy falls through the floor
		arena.play("rush_knuckles", e.lands_at + out * e.juts + Vector3.UP * e.lip, randf_range(0.78, 1.08))
		arena.burst(e.lands_at + out * (e.juts - 0.3) + Vector3.UP * e.lip, Color("6a665e"), 8, 0.05)

# From the wall to both hands on the edge: the zombie lunges.
func up_over(e: Node3D) -> void:
	e.blend_from = e.transform
	e.blends = e.BLENDS
	e.hull.shape.radius = 0.45
	e.hull.shape.height = 1.8 * e.size
	e.hull.position = Vector3(0, 0.9 * e.size, 0)
	e.hull.rotation = Vector3.ZERO

func pose(r: Dictionary, delta: float, far: float) -> void:
	var e: Node3D = r.body
	var quick := 1 - exp(-delta * 13)
	if hanging(r):
		dangle(r, quick, far)
		return
	var s: float = r.stride
	var sway := cos(s)
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(sway * 0.08, 0.27, 0.4), quick)
	e.turn(e.HIPS, -1.44, sway * 0.16, sway * 0.22, quick)
	e.turn(0, 0.2 + 0.16 * absf(sin(s)) + 0.12 * maxf(r.sees, 0), sway * 0.2, sway * 0.2, quick)
	for k in 2:
		var side := k * 2 - 1.0
		var step := fposmod(s / TAU + 0.5 * k, 1.0)
		var ahead: float
		var off := 0.0
		if step < 0.56: # the hand holds on to a ledge, and the rest of the zombie goes past
			ahead = lerpf(0.62, -0.18, step / 0.56)
		else:
			var u := (step - 0.56) / 0.44
			ahead = lerpf(-0.18, 0.62, smoothstep(0, 0.8, u))
			off = pow(sin(PI * u), 2) * 0.34
		var i := 3 + k * 2
		var shoulder: Vector3 = e.in_body(e.pieces[i].home) * e.pieces[i].node.position
		var hand := Vector3(shoulder.x + side * 0.1, 0.05 + off, shoulder.z - ahead)
		if r.sees > 0.6 and k == hash([r.tag, 6]) % 2 and sin(clock * 0.9 + hash(r.tag) % 7) > 0.35 and r.down < 14: # this hand reaches for the player
			hand = shoulder + Vector3(side * 0.1 + sin(clock * 5 + k) * 0.08, 0.3 + sin(clock * 7.1) * 0.08, -0.6)
		e.reach(i, hand, Vector3(side, 0.9, 0.4), quick)
		var push := fposmod(s / TAU + 0.5 * k + 0.5, 1.0) # each leg goes with the other arm
		var foot := lerpf(0.62, 1.0, push / 0.6) if push < 0.6 else lerpf(1.0, 0.62, smoothstep(0, 1, (push - 0.6) / 0.4))
		e.reach(2 + k * 2, Vector3(side * 0.36, 0.05 + 0.12 * float(push > 0.6), foot), Vector3(side, 0.8, -0.5), quick)
	look_up(r, quick, far)

# One hand on the ledge, the other hand up at the player, and nothing under the feet.
func dangle(r: Dictionary, quick: float, far: float) -> void:
	var e: Node3D = r.body
	var good_arm := 5 if e.armless(3) or not e.armless(5) and hash([r.tag, 6]) % 2 else 3
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.22, 0.42), quick)
	e.turn(e.HIPS, -1.5, sin(clock * 2.1) * 0.1, sin(clock * 2.6 + r.stride) * 0.2, quick)
	e.turn(0, 0.25, 0, 0.25 * (1 if good_arm == 5 else -1), quick)
	for k in 2:
		var side := k * 2 - 1.0
		var i := 3 + k * 2
		if i == good_arm:
			e.reach(i, Vector3(side * 0.12, 0.05, -0.8), Vector3(side, 0.9, 0.4), quick)
		else:
			var shoulder: Vector3 = e.in_body(e.pieces[i].home) * e.pieces[i].node.position
			e.reach(i, shoulder + Vector3(side * 0.12 + sin(clock * 4.1) * 0.12, 0.42 + sin(clock * 5.3) * 0.1, -0.42), Vector3(side, 0.4, 0.6), quick)
		var kicks := sin(clock * 6.3 + k * 2.4)
		e.reach(2 + k * 2, Vector3(side * 0.2, 0.16 + 0.2 * kicks, 1.05 - 0.12 * absf(kicks)), Vector3(side * 0.2, 1, -0.3), quick)
	look_up(r, quick, far)

# The zombie's face: at the wall, until the zombie notices the player.
func look_up(r: Dictionary, quick: float, far: float) -> void:
	var e: Node3D = r.body
	var s: float = r.stride
	var head: Node3D = e.pieces[1].node
	var twitch := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * (0.35 if randf() < 0.02 else 0.0)
	var to := Quaternion.from_euler(Vector3(-0.2, sin(s * 0.5) * 0.4, e.tilt))
	if r.sees > 0:
		var to_you: Vector3 = head.get_parent().global_transform.affine_inverse() * arena.player.camera.global_position - head.position
		var bent := Basis.looking_at(to_you, Vector3(0.1, 0.2, 1)) * Basis.from_euler(Vector3(0, 0, neck(r)) + twitch)
		to = to.slerp(bent.get_rotation_quaternion(), smoothstep(0, 1, r.sees))
	head.quaternion = head.quaternion.slerp(to, minf(quick * 1.3, 1))
	var big := smoothstep(0.2, 0.7, r.sees) * (0.95 + far / 12)
	for eye: Node3D in e.eyes:
		if e.clinging: # the usual zombies keep the usual eyes
			eye.material_override = Arena.glow(GLARE, 2.2)
		eye.scale = Vector3.ONE * maxf(big, 0.001)

# The fall broke the necks of some zombies, and the zombies came anyway.
func neck(r: Dictionary) -> float:
	var n: int = hash([r.tag, 7]) % 100
	return (1.25 if n < 40 else 0.35) * (1 if n % 2 else -1)

# --- How the zombies fall ---

# Something hit one that hangs on the wall (enemy.gd: clinging).
func hit(e: Node3D, amount: int, _head := false, push := Vector3.ZERO) -> void:
	for r in climbing:
		if is_same(r.body, e) and r.state != "falls":
			var way: Vector3 = (e.position - arena.player.camera.global_position).normalized()
			let_go(r, push if push else way * clampf(amount / 30.0, 0.5, 5))
			return

func where(r: Dictionary) -> Vector3:
	return r.body.position if r.body else at_wall(homes[r.by], r.aside, r.down) if homes.has(r.by) else Vector3.UP * 9999

# An explosion out there. An explosion on the roof doesn't get through the floor to the zombies.
func blast(at: Vector3, reach: float) -> bool:
	if climbing.is_empty() or at.y > Arena.floor_y(arena.wave) + 3:
		return false
	if not seen and awake <= 0:
		snap()
	var any := false
	for r in climbing.duplicate():
		if r.state == "falls":
			continue
		var there := where(r)
		var off: Vector3 = there - at
		var out: Vector3 = homes[r.by].out * 0.25 if homes.has(r.by) else Vector3.ZERO
		if off.length() < reach + 0.8 and arena.ray(at + out * 0.4, there + out + Vector3.UP * 0.3, Arena.WORLD).is_empty():
			any = true
			let_go(r, off.normalized() * 6 + Vector3.UP * 2, false, true)
	return any

func let_go(r: Dictionary, push: Vector3, quietly := false, burst := false) -> void:
	var h: Dictionary = homes.get(r.by, {})
	r.state = "falls"
	r.speed = push + (h.out * randf_range(1.0, 2.2) if h else Vector3.ZERO)
	r.spin = Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized() * randf_range(2.5, 6)
	awake = 1.0
	if r in coming: # the zombie would have come over, and now the zombie won't
		coming.erase(r)
		arena.to_spawn = maxi(arena.to_spawn - 1, 0)
	reckon()
	if r.body:
		r.body.remove_from_group("hanging")
		r.body.health = 0
		r.body.collision_layer = 0
		r.body.hull.disabled = true
		arena.spray(r.body.position + Vector3.UP * 0.4, push.normalized() if push else Vector3.UP, 1.6)
		if burst and randf() < 0.5:
			var i: int = [3, 5, 8, 10, 2, 4].pick_random()
			if not r.body.pieces[i].has("gone"):
				r.body.sever(i, push + Vector3.UP * 3)
		sound("wall_cry", r.body.position, randf_range(0.79, 1.12), 0, r.body)
	if not quietly: # the player has been paid for the zombies once
		if arena.coop and not arena.quiet:
			arena.coop.net.tell("loose", [r.tag, push])

func fall(r: Dictionary, delta: float) -> void:
	var e: Node3D = r.body
	if not e:
		land(r)
		return
	if e.parts: # blown to pieces, and the pieces fall alone
		r.speed = e.parts[0].linear_velocity
		e.position = e.parts[0].position
	else:
		r.speed.y -= DROP * delta
		e.position += r.speed * delta
		e.basis = Basis(r.spin.normalized(), r.spin.length() * delta) * e.basis
	var far: float = e.position.distance_to(arena.player.camera.global_position)
	if far < 45 and not e.parts: # arms and legs all over the place
		for k in 2:
			e.turn(3 + k * 2, 1.7 + sin(clock * 11 + k * 2.1 + r.stride) * 1.2, 0, (k * 2 - 1) * (0.8 + 0.5 * sin(clock * 7 + k)), 0.3)
			e.turn(8 + k * 2, 0.5 + sin(clock * 13 + k) * 0.5, 0, 0, 0.3)
			e.turn(2 + k * 2, sin(clock * 9 + k * 3 + r.stride) * 0.9, 0, (k * 2 - 1) * 0.3, 0.25)
			e.turn(7 + k * 2, -0.6 - sin(clock * 12 + k) * 0.5, 0, 0, 0.25)
	if r.body.health == 0 and not r.get("from_friend", false):
		knock_down(e.position, r.speed, TOUCH, r)
	if e.position.y < arena.City.STREET + 1:
		land(r)

# A zombie that hangs where something falls past goes with the falling body.
func knock_down(at: Vector3, speed: Vector3, reach: float, by := {}) -> bool:
	var any := false
	for o in climbing.duplicate():
		if o.state == "falls" or o.tag == by.get("tag", 0):
			continue
		var off: Vector3 = where(o) - at
		if Vector2(off.x, off.z).length() > reach or absf(off.y) > 1.3 + absf(speed.y) * 0.02:
			continue
		any = true
		var side: Vector3 = homes[o.by].along if homes.has(o.by) else Vector3.RIGHT
		let_go(o, speed * 0.45 + Vector3(off.x, 0, off.z).normalized() * randf_range(0.5, 2.5) + side * randf_range(-3.2, 3.2))
		sound("wall_chain", at, randf_range(0.85, 1.1))
		if by:
			by.speed = by.speed * 0.8 + side * randf_range(-1.5, 1.5)
	return any

func land(r: Dictionary) -> void:
	climbing.erase(r)
	if r.body:
		r.gone = arena.Coop.gone_of(r.body)
		sound("street_end", arena.player.position + (r.body.position - arena.player.position).limit_length(13))
		arena.city.street.comes_down(r.body.position, r.kind) # on a car, maybe
		r.body.queue_free()
		r.body = null
	r.lives = false
	lie_down(r)
	reckon()
	if climbing.is_empty() and phase == "":
		sleep()

# Bodies, bits of crates, grenades, coffins: anything that goes down the side goes through the hanging zombies.
func fall_past() -> void:
	var edge: float = Arena.floor_y(arena.wave) - 0.4
	var all := []
	for e: Node3D in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("bodies"):
		if e.position.y < edge + 0.9 and e.parts and not arena.is_roof(e.position):
			all.append([e.parts[0].position, e.parts[0].linear_velocity, TOUCH * 1.35])
	if Engine.get_physics_frames() % 2 == 0:
		for g: RigidBody3D in get_tree().get_nodes_in_group("gibs"):
			if g.position.y < edge and g.linear_velocity.y < -5:
				all.append([g.position, g.linear_velocity, 0.75])
	for d: Node3D in get_tree().get_nodes_in_group("drones"):
		if d.position.y < edge and not arena.is_roof(d.position):
			all.append([d.position, d.velocity, 1.0])
	for l: Node3D in get_tree().get_nodes_in_group("lobs"):
		if l.position.y < edge and not l.is_queued_for_deletion():
			all.append([l.position, l.velocity, 1.7, l])
	if all.is_empty():
		return
	if awake <= 0 and not seen:
		snap()
	awake = 1.5
	for a: Array in all:
		var hit: bool = knock_down(a[0], a[1], a[2])
		if hit and a.size() > 3: # the grenade goes off among the zombies
			a[3].lands.call(a[0], {position = a[0], normal = Vector3.UP, collider = wall})
			a[3].queue_free()

# --- Before the zombies come ---

# On the floor where the zombies will arrive the player hears the zombies at the outside of the wall, and dust falls off the parapet.
func scratch(delta: float) -> void:
	if left > 0 or arena.next or arena.over or arena.is_dark() or not climbing.any(func(r: Dictionary) -> bool: return r.by == me() and r.wave < arena.wave):
		return
	next_scratch -= delta
	if next_scratch > 0 or edges.is_empty():
		return
	next_scratch = randf_range(4, 9)
	var near := edges.filter(func(e: Array) -> bool: return e[2].distance_to(arena.player.position) < 13)
	if near:
		crumbles(near.pick_random(), 1.0)

func crumbles(edge: Array, much: float) -> void:
	var out := Vector3(edge[1].x, 0, edge[1].y)
	var at: Vector3 = edge[2] + out * 0.3
	if much >= 1 or Time.get_ticks_msec() - arena.heard.get("sill_dust", -600) > 460:
		sound("sill_dust", at + out * 0.5 + Vector3.DOWN, randf_range(0.81, 1.14), 3 if much >= 1 else -10)
	arena.only_here(func() -> void:
		for k in 3:
			var b = arena.burst(at + out.cross(Vector3.UP) * randf_range(-0.8, 0.8) + Vector3.UP * Arena.PARAPET_H, Color("7d766a"), int(10 + 8 * much), 0.07 if k else 0.12)
			b.shine = 0
			b.direction = Vector3.UP * 0.7 - out
			b.spread = 50
			b.slowest = 0.3
			b.fastest = 1.8
			b.life = 1.1
			b.smallest = 0.3)
	arena.player.rattle(0.35 * much * clampf(1.4 - at.distance_to(arena.player.position) / 6, 0, 1))

# What the display says when the player is at the edge and has never seen a hanging zombie.
func prompt() -> String:
	return "[W] Look over the edge: something hangs there" if hint and not arena.player.ledge.out_there() and phase == "" else ""

# How many have come up to the edge without anybody noticing yet (hud.gd).
func unnoticed() -> int:
	return coming.size() if phase == "hush" else 0

# --- The night the zombies arrive ---

# Called by the machine that runs the waves, in every step. True while the thrown zombies have a turn, so no other zombie comes out of a grave.
func comes(delta: float) -> bool:
	if phase == "":
		if left > 0 or climbing.is_empty() or arena.still_to_come() > 0 or arena.alive > FEW or arena.next or arena.over or arena.goal or arena.is_dark() or not arena.stage.free_for("owed") or arena.get_tree().get_node_count_in_group("bowing"): # what crawls comes first
			return false
		var all := climbing.filter(func(r: Dictionary) -> bool: return r.state == "climbs" and r.wave < arena.wave) # a zombie that went over just now is still down there
		if not all or arena.alive > 0 and (arena.player.down or ["face", "knife", "floored", "staggered", "knocked"].any(arena.player.holds.has)): # but if the player kills the last enemy the zombies come now, or the floor would be over
			return false
		if arena.coop:
			arena.coop.net.tell("hush", [arena.wave, all.map(func(r: Dictionary) -> int: return r.tag)])
		hush(all)
	if not coming:
		return phase != ""
	if t > HUSH - PLANS:
		plan()
	if phase == "hush":
		return true
	for k in coming.size(): # every window goes at once
		if arena.shell and coming[k].spot and t - delta < HUSH + k * 0.05 and t >= HUSH + k * 0.05 and k < 9:
			burst_pane(coming[k])
	for r in coming.duplicate():
		if t < r.comes or not r.spot:
			continue
		if r.state == "climbs" and t < r.comes + 3 and (leans(r.by) and not r.under or r.under and r.down > 0.5): # not from under your eyes to somewhere else
			continue
		if arena.alive >= Arena.CROWD:
			if r.state == "climbs":
				holds_on(r)
				if arena.coop:
					arena.coop.net.tell("waits", [arena.wave, r.tag, r.spot[0], r.spot[1], false])
			continue
		come_over(r)
	return true

# The thrown zombies are part of this floor from now on, so the floor can't be over before the zombies have been here.
func hush(all: Array) -> void:
	phase = "hush"
	t = 0.0
	waited = 0.0
	now = false
	good.clear()
	taken.clear()
	coming.assign(all)
	coming.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [a.kind == "brute", a.down] < [b.kind == "brute", b.down])
	for k in coming.size():
		coming[k].comes = HUSH + randf() * ALL_IN * float(k > 3) + LAST * float(coming[k].kind == "brute")
	arena.to_spawn += all.size()
	arena.timer = 0.0 # if no zombie gets over the edge, the floor is over right away
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e):
			e.hark(HUSH + 0.9)
	arena.play("vacancy")

func finish() -> void:
	phase = ""
	coming.clear()
	if climbing:
		first = climbing.reduce(func(least: int, r: Dictionary) -> int: return mini(least, r.wave), 999)
	forecast()
	if arena.shell:
		arena.shell.cut_power(false)

# The last seconds: dust off the edges around the player, and scratching, from everywhere. Then the zombies are there.
func quiver(delta: float) -> void:
	if t > HUSH:
		phase = "over"
		arena.play("hands_over")
		arena.player.rattle(0.8)
		return
	if not now and t > HUSH - PLANS:
		t = HUSH - PLANS
		waited += delta
		if (not arena.coop or arena.coop.leads()) and (waited > PATIENT or Engine.get_physics_frames() % 15 == 0 and around(me()).filter(func(s: Dictionary) -> bool: return s.seen).size() >= SIGHTS):
			now = true
			if arena.coop:
				arena.coop.net.tell("now", [arena.wave])
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"): # for as long as the floor is quiet. A zombie that was just climbing out, or flying, as soon as the zombie can
		if e.harks > 0:
			e.harks = maxf(e.harks, 1.0)
		elif arena.is_ours(e):
			e.hark(1.0)
	if arena.shell and t - delta < HUSH * 0.35 and t >= HUSH * 0.35:
		arena.shell.cut_power(true)
	if t > HUSH * 0.45 and edges and randf() < delta * (4 + 10 * t / HUSH):
		var near := edges.filter(func(e: Array) -> bool: return e[2].distance_to(arena.player.position) < 14)
		crumbles((near if near else edges).pick_random(), 0.4)

# Works out where the zombies come over, a few each step: [where the zombie lands, which way is out]. If there are more zombies than places, two
# come over at the same one, after each other.
func plan() -> void:
	var done := 0
	for r in coming:
		if r.spot:
			continue
		if not good.has(r.by):
			good[r.by] = around(r.by)
			if done:
				return
		var best := {}
		var least := INF
		var again := 0.0
		while best.is_empty() and again < 9:
			for s: Dictionary in good[r.by]:
				var much: float = s.much
				for o in taken:
					var near: float = o[0].distance_to(s.at)
					if o[1] == s.out:
						much += 2.5 # the sides take turns
					if near < 1.5 and o[2] >= again:
						much = INF
					elif near < 3.2:
						much += 5
				if much < least:
					least = much
					best = s
			again += 1
		if best.is_empty():
			best = {at = arena.ways.pick_grave(place_of(r.by)), out = Vector3.ZERO, under = false}
		r.spot = [best.at, best.out]
		r.under = best.under and again == 1
		r.comes += (again - 1) * 1.7
		taken.append([best.at, best.out, again])
		if r.under and arena.coop:
			arena.coop.net.tell("waits", [arena.wave, r.tag, best.at, best.out, true])
		done += 1
		if done > 1:
			return

# The places near a player, and how good each place is: right under the player if the player is leaning out, then the places the player sees, most of all in front
# of the player, then the places nearby.
func around(by: int) -> Array:
	if edges.is_empty():
		survey()
	var from := place_of(by)
	var eye := from + Vector3.UP * 1.6
	var looks: Vector3 = -arena.player.basis.z if by == me() or not arena.coop.mates.has(by) else -arena.coop.mates[by].global_basis.z
	var h: Dictionary = homes[by] if leans(by) and homes.has(by) else {}
	var all := []
	var add := func(at: Vector3, out: Vector3) -> void:
		var to := (at - from) * Vector3(1, 0, 1)
		var far := to.length()
		var under: bool = not h.is_empty() and out.dot(h.out) > 0.9 and absf((at - h.at).dot(out) + 0.65) < 0.7 and far < 3.4
		if under and not arena.shell: # there are better places, below
			return
		if far > 40 or far < (0.8 if under else 3.5):
			return
		var seen: bool = under or arena.ray(eye, at + out * 0.55 + Vector3.UP * 1.45, Arena.WORLD).is_empty()
		all.append({at = at, out = out, under = under, seen = seen, much = far - 30 if under else absf(far - 6) + (0.0 if seen else 30.0) - (6.0 if seen and to.normalized().dot(looks) > 0.5 else 0.0)})
	if arena.shell:
		for p: Dictionary in arena.shell.panes:
			var at: Vector3 = arena.shell.to_global(p.at - p.out * 0.95)
			at.y = Arena.floor_y(arena.wave)
			if arena.map.get(arena.cell_of(at), " ") in ".S":
				add.call(at, p.out)
	else:
		for e in edges:
			if arena.map.get(e[0], " ") == ".":
				var out := Vector3(e[1].x, 0, e[1].y)
				add.call(e[2] - out * 0.65, out)
		if h: # right beside you
			for x: float in [-0.8, 0.8, -2.1, 2.1]:
				var at: Vector3 = h.at + h.along * (h.s + x) - h.out * 0.65
				if h.s + x > h.low and h.s + x < h.high and arena.map.get(arena.cell_of(at), " ") == ".":
					all.append({at = at, out = h.out, under = true, seen = true, much = absf(x) - 30})
	if arena.rig: # up the legs of the platforms, too
		for d: Vector3i in arena.rig.rig.decks:
			for way: Vector2i in Floors.WAYS:
				if d.y == 1 and arena.map.get(Vector2i(d.x, d.z) + way, " ") == " " and Vector3i(d.x + way.x, 1, d.z + way.y) not in arena.rig.rig.decks and not arena.rig.open_side(Vector2i(d.x, d.z), way, 1, {}):
					var out := Vector3(way.x, 0, way.y)
					add.call(arena.cell_center(d.x, d.z) + out * 0.35 + Vector3.UP * (Arena.floor_y(arena.wave) + arena.Rig.HIGH), out)
	return all

# The zombie's hands are on the edge where the zombie will come over.
func take_place(r: Dictionary) -> void:
	var e: Node3D = r.body if r.body else build(r, self)
	r.body = e
	var at: Vector3 = r.spot[0]
	var out: Vector3 = r.spot[1]
	var near: bool = e.visible and r.state == "climbs" and out and e.position.distance_to(at + out * 0.8) < 2.6 # and the player sees the zombie come
	e.show()
	var stood: Vector3 = e.position
	if out:
		arena.ways.gets_over(e, at, out)
		e.position = stood
	e.ground = at.y
	e.vaults = out
	e.rising = e.RISE * (0.74 if near else 1.0)
	e.came_back = true
	e.usual_eyes()
	e.crawling = [2, 4, 7, 9].any(e.is_lost)
	up_over(e)
	if not near:
		e.blends = 0.0
		e.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), at + Vector3.DOWN * e.DEPTH * e.size)
		e.reset_physics_interpolation()
	burst_pane(r)

func burst_pane(r: Dictionary) -> void:
	if not arena.shell or not r.spot[1]:
		return
	for p: Dictionary in arena.shell.panes:
		if not p.broken and p.out.dot(r.spot[1]) > 0.9 and arena.shell.to_global(p.at).distance_to(r.spot[0] + r.spot[1] * 0.95) < 1.6 + p.at.y:
			if absf((arena.shell.to_global(p.at) - r.spot[0]).dot(r.spot[1].cross(Vector3.UP))) < 0.3:
				arena.shell.break_pane(p.i, -r.spot[1])

# There's no room for the zombie yet, so the zombie hangs there and waits. The player can hit the zombie: the zombie is right in front of the player.
func holds_on(r: Dictionary) -> void:
	take_place(r)
	r.state = "waits"
	r.body.clinging = true
	r.body.collision_layer = Arena.ENEMY
	r.body.hull.disabled = false
	r.body.add_to_group("hanging")

func wait(r: Dictionary, delta: float) -> void:
	r.body.rising = maxf(r.body.rising, r.body.RISE * 0.58 + delta)
	r.body.climb(delta)

# The player always sees the zombies' eyes, however far away the zombies are.
func stare() -> void:
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("hanging"):
		if e.came_back:
			for eye: Node3D in e.eyes:
				eye.scale = Vector3.ONE * (1.25 + clampf(e.position.distance_to(arena.player.position) - 6, 0, 14) / 8)

# The first time, the display says who the zombies are: when the player looks at a zombie that came back.
func recognize() -> void:
	var eye: Transform3D = arena.player.camera.global_transform
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = e.position + Vector3.UP * 1.5 - eye.origin
		if e.came_back and to.length() < 18 and to.normalized().dot(-eye.basis.z) > 0.72 and arena.ray(eye.origin, eye.origin + to, Arena.WORLD).is_empty():
			told = true
			arena.hud.announce("YOU THREW THE ENEMIES OFF" if climbing.size() + arena.alive != 1 else "YOU THREW THIS ENEMY OFF")
			return

# The player is leaning out, and a zombie comes up right in front of the player's face. The zombie throws the player back in.
func face_to_face() -> void:
	var edge = arena.player.ledge
	if edge.over < 0.4:
		return
	var eye: Vector3 = arena.player.camera.global_position
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.came_back and e.vaults and e.rising > 0 and e.rising < e.RISE * 0.66 and Vector2(e.position.x - eye.x, e.position.z - eye.z).length() < 1.7:
			edge.thrown_in()
			arena.play("face_over", e.position + Vector3.UP, e.throat)
			return

# The same zombie that hung there is an enemy on the floor again.
func come_over(r: Dictionary) -> void:
	var tag := randi()
	arena.to_spawn = maxi(arena.to_spawn - 1, 0)
	var e := go_live(r, tag)
	if r.kind == "brute":
		arena.play_for_all("bellow", r.spot[0] + Vector3.UP, 0.8, 3)
		arena.player.rattle(0.7)
	arena.alive += 1
	back = 30.0
	if arena.coop:
		var c = arena.coop
		var prey: int = r.by if c.standing().has(r.by) else c.next_prey()
		c.enlist(e, c.net.me)
		if prey != c.net.me:
			e.turns = 1
		e.whose = prey
		c.net.tell("returns", [r.tag, c.about(e), arena.to_spawn, r.spot[0], r.spot[1]])
		if prey != c.net.me:
			c.give_up(e, prey)

func go_live(r: Dictionary, tag: int) -> Node3D:
	climbing.erase(r)
	coming.erase(r)
	if r.state != "waits": # the zombie hangs there already, and goes on from there
		take_place(r)
		r.body.peeks = PEEKS * (1.0 if r.body.rising >= r.body.RISE else 0.5) if r.body.vaults else 0.0
	r.body.remove_from_group("hanging")
	var e: Node3D = r.body
	r.body = null
	e.reparent(arena.game)
	throws_shadow(e, true)
	e.tag = tag
	e.clinging = false
	e.max_health = maxi(int(e.KINDS[r.kind].health * e.toughness(arena.wave) * WORN), 1)
	e.health = e.max_health
	e.speed = (e.KINDS[r.kind].speed + minf(arena.wave * 0.07, 1.1)) * FAST
	if r.kind == "runner":
		e.speed = minf(e.KINDS.runner.speed + arena.wave * 0.03, 4.9)
	e.damage = mini(12 + arena.wave / 2, 25) * (9 if r.kind == "brute" else 5) / 5
	e.collision_layer = Arena.ENEMY
	e.collision_mask = Arena.SOLID | Arena.FENCE
	e.hull.shape.radius = 0.45
	e.hull.shape.height = 1.8 * e.size
	e.hull.disabled = false
	if e.crawling:
		e.set_hull()
	if r.kind != "brute":
		e.broken = absf(neck(r)) > 1
		e.tilt = neck(r)
		e.jerky = true
		e.sway = 1.8
		e.lame = [0, 1, -1][hash([r.tag, 8]) % 3]
	e.add_to_group("enemies")
	e.set_physics_process(true)
	e.strike = 9.0
	e.attack = 0.6
	e.unseen = 0.0
	e.body.show()
	return e

# --- For friends ---

func tell(r: Dictionary) -> Array:
	return [r.tag, r.kind, r.look, r.gone, r.by, r.wave, r.lives, r.stuck, r.get("held", false)]

func untell(v: Array) -> Dictionary:
	if not arena.Coop.fits(v, [TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_INT, TYPE_BOOL, TYPE_STRING, TYPE_BOOL]) or v[1] not in arena.Enemy.KINDS or v[4] not in range(4) or v[7] != "" and v[7] not in STUCK or v[6] and v[1] not in LIVES:
		return {}
	return {tag = v[0], kind = v[1], look = clampi(v[2], 0, Bodies.LOOKS - 1), gone = v[3] & 0x7ffe, by = v[4], wave = v[5], lives = v[6], stuck = v[7], held = v[8], holes = {}, burnt = false}

# For a friend who joins later.
func state() -> Array:
	return (climbing.filter(func(r: Dictionary) -> bool: return r.state != "falls") + lying).map(tell)

# And of the night the zombies arrive: how far the night is, and which zombies come.
func about() -> Array:
	return [phase, float(t), coming.map(func(r: Dictionary) -> int: return r.tag)] if phase else []

func joins(v: Variant) -> void:
	if not v is Array or not arena.Coop.fits(v, [TYPE_STRING, TYPE_FLOAT, TYPE_ARRAY]) or v[0] not in ["hush", "over"]:
		return
	var many: int = arena.to_spawn
	hush(climbing.filter(func(r: Dictionary) -> bool: return r.tag in v[2] and r.state == "climbs"))
	arena.to_spawn = many # the zombies are in the count already
	phase = v[0]
	t = clampf(v[1], 0, 99)
	if arena.shell and t >= HUSH * 0.35:
		arena.shell.cut_power(true)

func recall(v: Variant) -> void:
	if not v is Array:
		return
	for r in climbing:
		if r.body:
			r.body.queue_free()
	climbing.clear()
	lying.clear()
	for entry: Variant in v.slice(0, MOST * 2):
		var r := untell(entry) if entry is Array else {}
		if r:
			note(r, true)

func find(tag: int) -> Dictionary:
	for r in climbing:
		if r.tag == tag:
			return r
	return {}

func hear(from: int, what: String, v: Array) -> void:
	var fits: Callable = arena.Coop.fits
	match what:
		"owed": # a friend threw a zombie off
			var r := untell(v)
			var e: Node3D = arena.coop.anyone(r.tag) if r else null
			if r and e and arena.coop.has_body(e): # with the holes that this player saw the zombie get
				r.holes = record(e, r.lives, r.by).holes
			if r:
				note(r, true)
		"wall": # where the zombies are that the friend threw off
			if fits.call(v, [TYPE_INT, TYPE_VECTOR2I, TYPE_VECTOR2I, TYPE_FLOAT, TYPE_BOOL]) and v[0] == arena.wave and arena.map.get(v[1], " ") != " " and v[2] in Floors.WAYS:
				settle(from, v[1], v[2])
				homes[from].s = clampf(v[3], homes[from].low, homes[from].high)
				homes[from].leans = v[4]
		"loose":
			var r := find(v[0]) if fits.call(v, [TYPE_INT, TYPE_VECTOR3]) else {}
			if r and r.state != "falls":
				r.from_friend = true
				if not seen and awake <= 0:
					snap()
				let_go(r, v[1].limit_length(40), true)
		"hush":
			if v.size() == 2 and v[0] is int and v[0] == arena.wave and v[1] is Array and v[1].size() <= MOST and phase == "":
				hush(climbing.filter(func(r: Dictionary) -> bool: return r.tag in v[1] and r.state == "climbs"))
				arena.to_spawn = v[1].size()
		"now":
			now = true
		"waits": # where a zombie will come over, or hangs already because there's no room
			var r := find(v[1]) if fits.call(v, [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_BOOL]) and v[0] == arena.wave else {}
			if r and r.state == "climbs":
				r.spot = [v[2], v[3].limit_length(1)]
				r.under = v[4]
				if not r.under:
					holds_on(r)
		"returns": # a zombie is over the edge, and whose zombie
			if v.size() == 5 and v[1] is Array and fits.call([v[0], v[2], v[3], v[4]], [TYPE_INT, TYPE_INT, TYPE_VECTOR3, TYPE_VECTOR3]):
				arena.to_spawn = clampi(v[2], 0, 400)
				var r := find(v[0])
				if not r or not arena.coop.is_whole(v[1]) or arena.coop.roll.has(v[1][0]) or arena.coop.dead.has(v[1][0]):
					arena.coop.raise(v[1])
					return
				r.spot = [v[3], v[4].limit_length(1)]
				back = 30.0
				var e := go_live(r, v[1][0])
				e.max_health = maxi(v[1][6], 1)
				e.health = clampi(v[1][5], 1, e.max_health)
				arena.coop.enlist(e, v[1][4])
				e.turns = v[1][3]
				if v[1][4] != me():
					arena.coop.give_up(e, v[1][4])
