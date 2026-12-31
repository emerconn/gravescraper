extends Node3D
# The lift on the outside of the tower (issue 84, number 30): once a boss is dead a builders' hoist comes down beside the floor, and takes the player five floors up without a stop, straight to
# the next boss. Enemies jump on from the windows and drop from above, and the more people stand on the deck, the slower the lift. arena.lift is the lift, or null.
#   comes   the lift comes down out of the dark, like the next floor
#   waits   the plate lies on the floor, and a player on the deck can pull the lever. The player may take the stairs instead
#   rides   up. `high` says how many metres
#   top     the lift has reached the floor. Everybody gets off, and then the lift falls
# The deck is a separate small floor (plan `lift` in floors.gd) with the same number as the floor that the player leaves, so everybody walks, fights and falls there as anywhere. Nobody moves
# on the way up: the city, the old floor and the storeys of the tower (`wall`) sink past the deck. Only at the top everybody, the deck and the lift are put HIGH metres further up, in the
# moment of the jolt, because the new floor belongs there.
# The player who leads says who jumps on and when the lift is up. Every machine works out the speed from who stands there, and follows the leader's `high`.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Mason := preload("res://game/mason.gd")
const Look := preload("res://game/lift_look.gd")
const Wreck := preload("res://game/wreck.gd")
const UP := 5 # floors
const HIGH := UP * Arena.FLOOR_H
const WIDE := 5 # cells along the tower
const DEEP := 4 # and away from the tower
const PLATE := 3 # cells: how wide the way onto the deck is
const REACHES := 5 # cells: at most so much further out than the floor stands the tower beside the deck
const COMES := 1.7
const FALLS_IN := 30.0 # metres
const FASTEST := 1.7 # metres a second with one player and nobody else
const SLOWS := 0.5 # how much each more slows the lift
const SLOWEST := 0.2 # so the ride always ends
const WEIGHS := {brute = 4.0, floater = 0.5, crow = 0.0, gargoyle = 2.0} # everybody else counts as one, and a body that lies there as half
const FULL := 8.0 # with that much on the deck the motor burns
const LANDS := 1.1 # seconds that a storey falls
const JUMPERS := [5, 7, 8, 10] # who jumps on from the windows of each storey, on floor 5. One more every five floors, and with each friend
const DROPS := [3, 3, 4, 0] # and who drops from above
const MOST := 14 # living enemies at once
const COFFINS := 3 # more to take after the next boss, for the floors that the player has missed
const FLAT := Vector3(1, 0, 1)

static var places := {} # [tower, floor]: where the lift stands

var arena: Node3D
var number := 0
var mood := "comes"
var t := 0.0
var high := 0.0
var spot := {}
var out := Vector3.RIGHT # away from the tower
var across := Vector3.BACK # along the wall
var middle := Vector3.ZERO # of the deck, on the floor's own ground
var turn := Basis() # x along the wall, z away from the wall
var site: Mason.Site # the deck
var there: Mason.Site # the floor at the top
var wall := Node3D.new() # the storeys that sink past
var storeys: Array[Dictionary] = [] # {node, k, falls: seconds until the storey lies there, windows: [{at, who, pane}], lamp, met: who has jumped, dropped}
var masts: Node3D
var weight: Node3D # the counterweight, on the way down
var gear: Look.Gear # the motor, the lever and the row of lamps
var plate: Node3D
var door: StaticBody3D # the fence between the deck and the tower
var was: Node3D # the floor that the player has left
var tower := [] # what the tower under that floor covers
var lies: Array = [] # the bodies on that floor
var load := 1.0
var pace := 0.0
var told := 0.0 # seconds since the leader last said how high
var due := {} # storey: who still comes from there
var changes := false # the change to another floor is this script's own
var lever := 0.0
var asked := false # by the console: the player is put before the plate
var pulled := false # by a friend, whose lift was here a moment earlier

# --- Where ---

# The lift stands beside a straight side that both floors have, clear of both floors and of the next floor, which hangs over the player. As near as possible, or the plate gets long.
# {way: away from the tower, deck: the cells, here and there: how far out the floor below and the floor at the top reach, wall: how far out the tower does}, or nothing.
static func place(tower: int, n: int) -> Dictionary:
	var key := [tower, n]
	if key in places:
		return places[key]
	var maps := [n, n + UP, n + 1].map(func(k: int) -> Dictionary: return Floors.as_if(k, {}, Floors.generate.bind(tower, k)))
	var best := {}
	var least := INF
	for way: Vector2i in Floors.WAYS:
		var along := Vector2i(absi(way.y), absi(way.x))
		var rims := maps.map(func(map: Dictionary) -> Dictionary: return rim(map, way, along))
		for from: int in range(-30, 40):
			var rows := range(from, from + WIDE)
			if not rows.all(func(k: int) -> bool: return rims[0].get(k, -99) == rims[0].get(from, 99) and rims[1].get(k, -99) == rims[1].get(from, 99)):
				continue
			var ends := [rims[0][from], rims[1][from]]
			var far: int = range(from - 1, from + WIDE + 1).map(func(k: int) -> int: return rims.map(func(r: Dictionary) -> int: return r.get(k, -99)).max()).max()
			if far - mini(ends[0], ends[1]) > REACHES:
				continue
			var free := true
			for i in 2: # room before the plate, on both floors
				for k in PLATE:
					for deep in 2:
						var c: Vector2i = along * (from + 1 + k) + way * (ends[i] - deep)
						free = free and maps[i].get(c, " ") == "." and not Floors.kept_clear(c, [n, n + UP][i])
			var cost: float = (far * 2 - ends[0] - ends[1]) * 4.0 + absf(from + WIDE / 2.0 - (Arena.COLS if along.x else Arena.ROWS) / 2.0)
			if free and cost < least:
				least = cost
				var a: Vector2i = along * from + way * (far + 2)
				var b: Vector2i = along * (from + WIDE - 1) + way * (far + 1 + DEEP)
				best = {way = way, deck = Rect2i(a.min(b), (a - b).abs() + Vector2i.ONE), here = ends[0], there = ends[1], wall = far, from = from}
	places[key] = best
	return best

# How far out that way each row of the floor reaches.
static func rim(map: Dictionary, way: Vector2i, along: Vector2i) -> Dictionary:
	var all := {}
	for c: Vector2i in map:
		if map[c] != " ":
			var row := c.x * along.x + c.y * along.y
			all[row] = maxi(all.get(row, -99), c.x * way.x + c.y * way.y)
	return all

# Where the plate lies on a floor whose rows end there: [the place where the floor ends, before the middle of the deck].
func mouth(ends: int) -> Vector3:
	var row: float = (spot.from + WIDE / 2.0) * Arena.CELL
	var deep: float = (ends + (1 if spot.way.x + spot.way.y > 0 else 0)) * Arena.CELL
	return across * row + out * deep

# --- The lift comes, and waits ---

# After a boss (`open_market` in yard.gd).
static func comes(to: Node3D) -> void:
	if to.lift or to.wave < 1 or to.wave % Arena.BOSS_EVERY or to.collapse:
		return
	var one := new()
	one.arena = to
	one.number = to.wave
	to.lift = one
	to.game.add_child(one)

func _init() -> void:
	name = "lift"
	for n: Node3D in [wall]:
		add_child(n)

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

func ground() -> float:
	return Arena.floor_y(number)

# Whether everybody is on the way up. No enemy but the lift's own comes meanwhile, and no floor is cleared.
func rides() -> bool:
	return mood == "rides"

# Everything of the lift that stands there from the start. false: the maps aren't drawn yet.
func builds() -> bool:
	for k: int in [number + UP, number + 1]:
		if not Floors.as_if(k, {}, Floors.is_drawn.bind(arena.tower_seed, k)):
			return false
	spot = place(arena.tower_seed, number)
	if not spot: # no side of this tower has room
		ends()
		return false
	faces()
	site = arena.mason.ask(number, {way = {plan = "lift", twist = ""}, high = FALLS_IN})
	site.rests = false
	site.when_solid(furnishes)
	masts.position = at(middle)
	return true

# The numbers that follow from the place, and what slides past the deck.
func faces() -> void:
	out = Vector3(spot.way.x, 0, spot.way.y)
	across = Vector3(absf(out.z), 0, absf(out.x))
	turn = Basis(Vector3.UP.cross(out), Vector3.UP, out)
	var cells: Rect2i = spot.deck
	middle = Vector3(cells.get_center().x + 0.5 * (cells.size.x % 2), 0, cells.get_center().y + 0.5 * (cells.size.y % 2)) * Arena.CELL
	masts = Look.masts(turn)
	add_child(masts)

# A place on the deck's own ground in the world. Everything is as high as the floor of the old number until the lift is up.
func at(where: Vector3) -> Vector3:
	return where + Vector3.UP * ground()

# What stands on the deck: railings, the frame, the motor. x: along the wall, z: away from the wall, from the middle of the deck.
func furnishes() -> void:
	var deck := Node3D.new()
	deck.name = "cage"
	deck.transform = Transform3D(turn, middle)
	site.root.add_child(deck)
	Arena.batch(deck, Look.cage())
	var wide := WIDE * Arena.CELL
	var deep := DEEP * Arena.CELL
	for side: Array in [[Vector3(0, 0, deep / 2 + 0.15), Vector3(wide + 0.6, 0, 0.3)], [Vector3(-wide / 2 - 0.15, 0, 0), Vector3(0.3, 0, deep + 0.6)], [Vector3(wide / 2 + 0.15, 0, 0), Vector3(0.3, 0, deep + 0.6)]]:
		solid(deck, side[0] + Vector3.UP * 0.05, side[1] + Vector3.UP * 0.6, Arena.WORLD)
		solid(deck, side[0] + Vector3.UP * 3, side[1] + Vector3.UP * 6, Arena.FENCE)
	for x: float in [-1, 1]: # beside the way onto the deck
		solid(deck, Vector3(x * (wide / 2 - 1), 3, -deep / 2 - 0.15), Vector3(2, 6, 0.3), Arena.FENCE)
		solid(deck, Vector3(x * (wide / 2 - 1), 0.05, -deep / 2 - 0.15), Vector3(2, 0.6, 0.3), Arena.WORLD)
	for post: Vector3 in Look.POSTS:
		solid(deck, post + Vector3.UP * 2.2, Vector3(0.24, 4.4, 0.24), Arena.WORLD)
	door = solid(deck, Vector3(0, 3, -deep / 2 - 0.15), Vector3(PLATE * Arena.CELL, 6, 0.3), Arena.FENCE)
	door.collision_layer = 0
	gear = Look.motor()
	deck.add_child(gear)
	solid(deck, gear.position + Vector3.UP * 0.7, Vector3(1.5, 1.4, 1.0), Arena.WORLD)
	plate = Look.plate()
	deck.add_child(plate)
	plate.rotation.x = 1.5

func solid(on: Node3D, where: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.add_child(Arena.box_shape(size, where))
	on.add_child(body)
	return body

# The way from the floor onto the deck. The parapet gives way, and the plate slams down on what is left.
func opens(ends: int) -> void:
	var from := mouth(ends)
	Wreck.gap(arena, at(from) + out * 0.3, PLATE * Arena.CELL)
	Wreck.opens_fence(arena, from + out * Arena.PARAPET_W / 2, across, PLATE * Arena.CELL)
	for stand: Arena.Shop in arena.get_tree().get_nodes_in_group("shops"):
		var off := stand.position - from
		if stand.get_parent() == arena.level and absf(off.dot(across)) < PLATE * Arena.CELL / 2.0 + 0.8 and off.dot(out) > -4:
			stand.sink()
	lays(ends, site.root)

func lays(ends: int, on: Node3D) -> void:
	var from := mouth(ends)
	var inner := middle.dot(out) - DEEP * Arena.CELL / 2.0
	var long := inner - from.dot(out)
	var way := solid(on, Vector3.ZERO, Vector3(PLATE * Arena.CELL, 0.2, long + 0.1), Arena.WORLD)
	way.name = "way"
	way.transform = Transform3D(turn, from + out * long / 2 - Vector3.UP * 0.1)
	for side: float in [-1, 1]: # nobody steps off beside the plate
		var rail := Arena.box_shape(Vector3(0.2, 6, long + 0.1), Vector3(side * (PLATE * Arena.CELL / 2.0 + 0.1), 3, 0))
		var fence := StaticBody3D.new()
		fence.collision_layer = Arena.FENCE
		fence.add_child(rail)
		way.add_child(fence)
	plate.scale.z = long / Look.PLATE
	plate.rotation.x = 0
	arena.play("slab_slam", at(from), 1.3)
	arena.player.rattle(0.9)
	dust(at(from), 24, 3.0)

func dust(where: Vector3, many: int, fast: float) -> void:
	var b = arena.burst(where, Color("8a8274"), many, 0.09)
	b.direction = Vector3.UP
	b.spread = 80
	b.fastest = fast
	b.life = 0.9
	b.shrinks = true

# The lever: everybody has to stand on the deck.
func prompt() -> String:
	if mood != "waits" or not gear or arena.next == null:
		return ""
	var to: Vector3 = gear.global_position - arena.player.global_position
	if (to * FLAT).length() > 2.6 or (to * FLAT).normalized().dot(-arena.player.basis.z) < 0.5 or not on_deck(arena.player.position):
		return ""
	return "[F] Up, five floors, without a stop" if everybody() else "The lift waits for everybody"

func more() -> Array[String]:
	return ["straight to the next boss, and three more coffins after the boss", "the fewer stand here, the faster the lift"]

func on_deck(p: Vector3) -> bool:
	var off := turn.inverse() * (p - at(middle))
	return absf(off.x) < WIDE * Arena.CELL / 2.0 + 0.4 and absf(off.z) < DEEP * Arena.CELL / 2.0 + 0.4 and off.y > -1.2 and off.y < 9

func everybody() -> bool:
	return on_deck(arena.player.position) and (not arena.coop or arena.coop.mates.values().all(func(m: Node3D) -> bool: return m.away or on_deck(m.global_position)))

func pulls() -> void:
	arena.hud.did("lift")
	if arena.coop:
		arena.coop.net.tell("cage", [number, "goes", 0.0])
	goes()

# --- Sixty times a second ---

func _physics_process(delta: float) -> void:
	t += delta
	match mood:
		"comes":
			if not site:
				if not builds():
					t = 0.0
				return
			if not site.solid or not door:
				t = 0.0
				return
			var u := clampf(t / COMES, 0, 1)
			site.root.position.y = ground() + FALLS_IN * pow(1 - u, 3)
			masts.position = at(middle) + Vector3.UP * FALLS_IN * pow(1 - u, 3)
			if u >= 1:
				site.rests = true
				mood = "waits"
				t = 0.0
				opens(spot.here)
				arena.hud.announce("THE LIFT\nfive floors up, straight to the next boss")
		"waits":
			if pulled:
				goes()
			elif asked and arena.next:
				asked = false
				arena.player.position = at(mouth(spot.here) - out * 1.5)
				arena.player.rotation.y = atan2(-out.x, -out.z)
		"rides": climbs(delta)
		"top": leaves(delta)
	if gear:
		gear.shows(delta, load if mood == "rides" else 0.0, FULL, pace / FASTEST)

# --- Up ---

# The old floor, the city and everything out there sink from now on, and the deck is the floor.
func goes() -> void:
	if mood != "waits" or not arena.next:
		return
	var me = arena.player
	changes = true
	was = arena.level
	arena.memory.leave() # the old floor as the floor is, before the deck takes the number
	var up: Node3D = arena.next
	arena.rush.above.leave_with(up)
	arena.next = null
	var flies := up.create_tween()
	flies.tween_property(up, "position:y", up.position.y + 70, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	flies.tween_callback(arena.mason.clear_away.bind(up))
	var plan := Arena.ground_plan(arena.tower_seed, number)
	var sky: String = arena.Floors.weather(arena.tower_seed, number)
	Floors.picked[number] = {plan = "lift", twist = ""}
	lies = arena.get_tree().get_nodes_in_group("bodies") + arena.get_tree().get_nodes_in_group("gibs")
	for stand: Node in arena.get_tree().get_nodes_in_group("shops"): # out of reach
		stand.remove_from_group("shops")
	arena.come_to(site)
	arena.yard.coffins.clear() # the coffins stay down there
	changes = false
	arena.city.turn_to(sky)
	var way: Node = site.root.get_node_or_null("way")
	if way:
		way.queue_free()
	begins(plan)
	arena.play("winch_horn", null, 0.8, 4)
	arena.play("drum_slips", at(middle), 0.8, 5)
	me.rattle(2.0)
	me.body.speed.y -= 2.5
	me.neck.speed += Vector3(1.4, 0, 0.6)
	arena.hud.announce("KEEP THE LIFT EMPTY\nthe more stand here, the slower the lift", true)

# The deck is the floor now. under: what the tower below the old floor looks like from above.
func begins(under: Array) -> void:
	tower = under
	arena.level.set_meta("noted", true) # the tower remembers the floor and not the deck
	arena.city.raise_to(ground(), tower)
	arena.rush.mood = "end"
	arena.bleeds.hide()
	mood = "rides"
	t = 0.0
	high = 0.0
	told = 0.0
	door.collision_layer = Arena.FENCE
	var folds := plate.create_tween()
	folds.tween_property(plate, "rotation:x", -1.52, 0.7) # down into the gap, or the player sees no window.set_trans(Tween.TRANS_BACK)
	due.clear()
	arena.to_spawn = 0
	var more: int = number / Arena.BOSS_EVERY - 1 + (arena.coop.mates.size() * 2 if arena.coop else 0)
	for k in JUMPERS.size():
		due[k + 1] = {jumps = JUMPERS[k] + more, drops = DROPS[k] + mini(more, 2)}
		arena.to_spawn += due[k + 1].jumps + due[k + 1].drops
	weight = Look.counterweight()
	add_child(weight)
	there = arena.mason.ask(number + UP, {high = HIGH, way = {}, gates = gates()})
	there.rests = false
	there.when_solid(func() -> void:
		if mood == "rides":
			there.root.hide())

# Where the floor at the top has no parapet: before the plate.
func gates() -> Dictionary:
	var all := {}
	var along := Vector2i(absi(spot.way.y), absi(spot.way.x))
	for k in PLATE:
		all[[along * (spot.from + 1 + k) + spot.way * spot.there, spot.way]] = true
	return all

func climbs(delta: float) -> void:
	if arena.over:
		return
	weighs()
	var want := maxf(FASTEST / (1 + SLOWS * (load - 1)), SLOWEST) * clampf(t / 1.5, 0, 1)
	pace = move_toward(pace, want, delta * (0.9 if want > pace else 3.0))
	high += pace * delta
	if arena.coop:
		told += delta
		if leads() and told > 1.0:
			told = 0.0
			arena.coop.net.tell("cage", [number, "high", high])
	if high >= HIGH:
		if leads():
			if arena.coop:
				arena.coop.net.tell("cage", [number, "top", HIGH])
			arrives()
			return
		high = HIGH - 0.01
	sinks()
	stacks(delta)
	if leads():
		sends()
	strains(delta)

# How much stands and lies on the deck.
func weighs() -> void:
	load = 1.0
	if arena.coop:
		for m: Node3D in arena.coop.mates.values():
			load += float(not m.away and on_deck(m.global_position))
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if e.health > 0 and e.rising <= 0 and on_deck(e.position):
			load += WEIGHS.get(e.kind, 1.0)
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("bodies"):
		if on_deck(e.position):
			load += WEIGHS.get(e.kind, 1.0) * 0.5

# Everything but the deck is that much further down.
func sinks() -> void:
	var down := Vector3.DOWN * high
	arena.city.tilt(Transform3D(Basis(), down))
	if is_instance_valid(was):
		was.position.y = ground() - high
	for e: Variant in lies:
		if is_instance_valid(e):
			var by := Vector3.DOWN * pace * get_physics_process_delta_time()
			if e is Arena.Enemy:
				for b: RigidBody3D in e.parts:
					b.freeze = true
					b.position += by
			else:
				e.freeze = true
			e.position += by
	if high > 14 and is_instance_valid(was): # out of sight
		for e: Variant in lies:
			Arena.rid(e)
		lies.clear()
		arena.mason.clear_away(was)
		was = null
		arena.city.raise_to(ground(), tower) # or the tower down there would get the shape of the deck
	wall.position = at(mouth(spot.wall) + out * 0.7) + down
	wall.basis = turn
	masts.position = at(middle) + Vector3.DOWN * fposmod(high, Look.SECTION)
	weight.transform = Transform3D(turn, at(middle) + turn * Look.WEIGHT_RUNS + Vector3.UP * (HIGH - high * 2))
	weight.visible = absf(weight.position.y - ground()) < 45

# The tower the player has left has no more storeys yet: each storey slams down onto the storey below while the lift is still under the place, and the floor with the boss comes last.
func stacks(delta: float) -> void:
	var k := storeys.size() + 1
	if k < UP and high >= (k - 1) * Arena.FLOOR_H + 0.6:
		var one := Look.storey(arena, number + k, k, hash([arena.tower_seed, number, k]))
		wall.add_child(one.node)
		one.merge({k = k, falls = LANDS, jumped = 0, dropped = 0})
		storeys.append(one)
		arena.play("office_drop", at(middle) + Vector3.UP * 14, 0.9)
	for s in storeys:
		if s.falls <= 0:
			continue
		s.falls = maxf(s.falls - delta, 0)
		s.node.position.y = s.k * Arena.FLOOR_H + 45 * (1 - pow(1 - s.falls / LANDS, 2))
		if s.falls <= 0:
			slams(wall.to_global(s.node.position))
	if high >= (UP - 1) * Arena.FLOOR_H + 0.6 and there.solid:
		var before: float = there.root.position.y
		var from: float = ground() + HIGH - high
		if not there.root.visible:
			there.root.show()
			there.root.position.y = from + 45
			before = from + 46
		there.root.position.y = maxf(before - pace * delta - 40 * delta, from)
		if there.root.position.y == from and before > from + pace * delta + 0.1:
			slams(there.root.position + mouth(spot.there))
	elif there.solid:
		there.root.hide()

func slams(where: Vector3) -> void:
	arena.play("slab_slam", where, 0.8, 6)
	arena.player.rattle(1.7)
	arena.player.neck.speed += Vector3(-1.2, randf_range(-0.4, 0.4), 0)
	for k in 9:
		dust(where + across * (k - 4) * 1.6 + out * 0.3, 20, 5.0)

# --- Who comes aboard (only the player who leads) ---

func sends() -> void:
	for s in storeys:
		var all: Dictionary = due[s.k]
		var over: float = s.k * Arena.FLOOR_H - high # how high the storey is over the deck
		if s.falls > 0:
			continue
		if s.jumped < all.jumps and over < 2.6:
			if over < -0.7: # the windows are below the deck, and who hasn't jumped has missed the lift
				arena.to_spawn = maxi(arena.to_spawn - all.jumps + s.jumped, 0)
				s.jumped = all.jumps
			elif arena.alive < MOST and (2.6 - over) / 3.3 * all.jumps >= s.jumped:
				s.jumped += 1
				jumps(s, "runner" if randf() < 0.3 else "spitter" if randf() < 0.14 else "walker")
		if s.dropped < all.drops and over < -1.2:
			if over < -5.0:
				arena.to_spawn = maxi(arena.to_spawn - all.drops + s.dropped, 0)
				s.dropped = all.drops
			elif arena.alive < MOST and (-1.2 - over) / 3.6 * all.drops >= s.dropped:
				s.dropped += 1
				drops("brute" if s.k == 3 and s.dropped == 1 else "walker")

func brings(kind: String) -> Arena.Enemy:
	arena.to_spawn = maxi(arena.to_spawn - 1, 0)
	arena.spawn_enemy(kind)
	var e: Arena.Enemy = arena.get_tree().get_nodes_in_group("enemies")[-1]
	e.vaults = Vector3.ZERO
	e.rising = 0
	e.ground = ground()
	return e

# Out through the glass, over the gap and onto the deck.
func jumps(s: Dictionary, kind: String) -> void:
	var from: Array = s.windows.filter(func(w: Dictionary) -> bool: return is_instance_valid(w.who))
	var w: Dictionary = (from if from else s.windows).pick_random()
	var here: Vector3 = s.node.to_global(w.at)
	Arena.rid(w.who)
	Arena.rid(w.pane)
	var e := brings(kind)
	e.position = here + out * 0.35 + Vector3.DOWN * 0.7
	e.limp()
	e.shove(out * randf_range(4.6, 6.4) + across * randf_range(-1.0, 1.0) + Vector3.UP * randf_range(1.6, 2.6))
	arena.play_for_all("boots_through", here)
	var glass = arena.burst(here, Color("bfe4ea"), 40, 0.05)
	glass.direction = out
	glass.spread = 50
	glass.fastest = 7

func drops(kind: String) -> void:
	var e := brings(kind)
	e.position = at(middle) + turn * Vector3(randf_range(-3.4, 3.4), 13, randf_range(-1.5, 2.6))
	e.limp()
	e.shove(Vector3.DOWN * 9)
	arena.play_for_all("falling_dead", e.position)

# --- What the motor says ---

func strains(delta: float) -> void:
	var me = arena.player
	var much := clampf((load - 1) / (FULL - 1), 0, 1)
	arena.sounds.engine(gear, "gears", 0.45 + 0.55 * pace / FASTEST, 2.0)
	me.rattle(0.06 + 0.16 * much)
	var smokes := gear.to_global(Vector3(0, 1.5, 0))
	if randf() < delta * (1.5 + 14 * much):
		var smoke = arena.burst(smokes, Color(0.2, 0.19, 0.18).lerp(Color(0.05, 0.05, 0.05), much), 2 + int(5 * much), 0.16 + 0.2 * much)
		smoke.smoke = true
		smoke.direction = Vector3.UP
		smoke.spread = 22
		smoke.slowest = 0.6
		smoke.fastest = 2.4
		smoke.gravity = -0.6
		smoke.life = 1.8
	if load > FULL * 0.6 and randf() < delta * 9 * much:
		var sparks = arena.burst(smokes + Vector3.DOWN * 0.6, Color("ffc060"), 14, 0.03)
		sparks.spread = 70
		sparks.fastest = 6
		sparks.shine = 4
	if int(high / Look.SECTION) != int((high - pace * delta) / Look.SECTION):
		arena.play("link_tight", at(middle) + across * 5 * (1 if randf() < 0.5 else -1), randf_range(0.9, 1.3), -8)
	if load > FULL * 0.7 and randf() < delta * 0.6:
		arena.play("groan_steel", at(middle) + Vector3.UP * 4, randf_range(0.8, 1.0), 3)
	if weight.visible and absf(weight.position.y - ground() - 2) < pace * delta * 2.2: # the counterweight goes past
		arena.play("yard_pass", weight.position, 0.7, 6)
		me.rattle(1.2)

# A player who has fallen off comes to on the deck again: under the lift hangs a chain with a hook. `wakes` in edge.gd takes the price.
func catches() -> Vector3:
	arena.hud.announce("CAUGHT\nThe hook under the lift had the coat", true)
	arena.play("chain_pays", at(middle), 0.8, 4)
	return at(middle + turn * Vector3(randf_range(-2, 2), 0.05, 1.5))

# --- The top ---

# The jolt at the top hides that everybody on the deck, the deck and the lift are put where the new floor belongs.
func arrives() -> void:
	var me = arena.player
	changes = true
	mood = "top"
	t = 0.0
	if me.edge.how or me.last.how or not on_deck(me.position):
		arena.freefall.lets_go_of_all()
		me.position = at(middle) + Vector3.UP * 0.05
	if me.down:
		me.get_up(me.max_health / 2)
	var up := Vector3.UP * HIGH
	var stays := []
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("bodies"):
		if not on_deck(e.position):
			e.queue_free() # on the way down to the street
			if e.is_in_group("enemies"):
				e.remove_from_group("enemies")
			continue
		e.position += up
		e.ground += HIGH
		stays.append_array(e.parts)
	for thing: RigidBody3D in stays + arena.get_tree().get_nodes_in_group("gibs"):
		thing.position += up
	me.position += up
	me.velocity = Vector3.ZERO
	var deck: Node3D = site.root
	number += UP
	deck.position.y = ground()
	masts.position = at(middle)
	Arena.rid(weight)
	for s in storeys:
		s.node.queue_free()
	storeys.clear()
	lies.clear()
	Floors.picked.erase(number - UP)
	arena.city.tilt(Transform3D())
	there.finish(false)
	there.root.position.y = ground()
	there.root.show()
	there.rests = true
	arena.come_to(there)
	arena.bleeds.show()
	arena.alive = arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Arena.Enemy) -> bool: return e.health > 0).size()
	arena.yard.missed = COFFINS
	changes = false
	arena.wave = number - 1
	arena.start_wave()
	var motor: Node = gear.get_node_or_null("motor_gears")
	if motor:
		arena.hush(motor)
	door.collision_layer = 0
	lays(spot.there, deck)
	arena.play("collision", null, 0.8, 5)
	arena.play("brake_seats", at(middle), 0.8, 5)
	me.rattle(3.0)
	me.body.speed.y += 3.0
	me.neck.speed += Vector3(-2.4, 0.5, 0.8)
	arena.city.flash = maxf(arena.city.flash, 0.3)
	for k in 10:
		var sparks = arena.burst(at(middle) + across * (k - 4.5) * 1.1 + Vector3.UP * randf_range(0.2, 4.2), Color("ffd070"), 26, 0.035)
		sparks.spread = 80
		sparks.fastest = 9
		sparks.shine = 4

# The lift holds until the player is off the plate, and then the brake gives.
func leaves(delta: float) -> void:
	var me = arena.player
	if lever == 0.0:
		var off: bool = arena.is_roof(me.position) and (me.position - at(mouth(spot.there))).dot(out) < -0.4
		if not off and t > 8.0: # nobody can stay
			me.position = at(mouth(spot.there) - out * 1.2) + Vector3.UP * 0.05
			me.velocity = -out * 4
			me.rattle(1.5)
			off = true
		if off and t > 1.5 or t > 14:
			lever = 0.01
			shuts()
			arena.play("yield_iron", at(middle), 0.9, 4)
			arena.play("shackle_burst", at(middle) + Vector3.UP * 4, 0.9, 5)
		return
	lever += delta
	var falls := maxf(lever - 0.7, 0)
	var root: Node3D = site.root
	root.position.y = ground() - 6 * falls * falls
	root.rotation = turn * Vector3(0.05 * minf(lever, 1) + 0.12 * falls, 0, 0.07 * falls)
	masts.position.y = ground() - 5 * falls * falls
	if lever > 4.0:
		ends()

# The railing goes up behind the player, where the plate was.
func shuts() -> void:
	var fence := Look.barrier()
	fence.transform = Transform3D(turn, mouth(spot.there) + out * Arena.PARAPET_W / 2)
	there.root.add_child(fence)
	solid(fence, Vector3(0, 3, 0), Vector3(PLATE * Arena.CELL, 6, 0.5), Arena.FENCE)
	solid(fence, Vector3(0, 0.15, 0), Vector3(PLATE * Arena.CELL, 0.4, 0.5), Arena.WORLD)

# The player has gone another way, or the lift is at the bottom of the street.
func ends() -> void:
	if changes or arena.lift != self:
		return
	arena.lift = null
	set_physics_process(false) # or one more step meets a deck that is gone, and tilts the city once more
	if mood == "rides":
		Floors.picked.erase(number)
		arena.city.tilt(Transform3D())
		arena.bleeds.show()
	for one: Variant in [site, there if mood != "top" else null]:
		if is_instance_valid(one) and one.root != arena.level:
			arena.mason.clear_away(one.root)
	if is_instance_valid(was) and was != arena.level:
		arena.mason.clear_away(was)
	queue_free()

# --- Friends, and the console ---

func hear(v: Array) -> void:
	if not Arena.Coop.fits(v, [TYPE_INT, TYPE_STRING, TYPE_FLOAT]) or v[0] != number:
		return
	match v[1]:
		"goes":
			pulled = true
			goes()
		"high":
			if mood == "rides":
				high = lerpf(high, clampf(v[2], 0, HIGH), 0.5) if absf(v[2] - high) < 4 else clampf(v[2], 0, HIGH)
		"top":
			if mood == "rides":
				arrives()

func state() -> Array:
	return [number, high] if mood == "rides" else []

# For a friend who comes while the others are on the way up. The deck is the friend's floor already.
static func joins(to: Node3D, v: Variant) -> void:
	if not v is Array or not Arena.Coop.fits(v, [TYPE_INT, TYPE_FLOAT]) or v[0] != to.wave or to.lift or Floors.plan_of(to.tower_seed, to.wave) != "lift":
		return
	var one := new()
	one.arena = to
	one.number = v[0]
	one.site = Mason.site_of(to.level)
	to.lift = one
	to.game.add_child(one)
	one.picks_up(clampf(v[1], 0, HIGH - 0.5))

func picks_up(how_high: float) -> void:
	spot = place(arena.tower_seed, number)
	faces()
	furnishes()
	var come: int = arena.to_spawn # as the others say
	begins(Floors.as_if(number, {}, Arena.ground_plan.bind(arena.tower_seed, number)))
	arena.to_spawn = come
	high = how_high
	while storeys.size() + 1 < UP and high >= storeys.size() * Arena.FLOOR_H + 0.6:
		stacks(0.0)
		storeys[-1].falls = 0.001
	for s in storeys.slice(0, -1): # everybody from down there has jumped already
		s.jumped = due[s.k].jumps
		s.dropped = due[s.k].drops
	arena.player.position = at(middle) + Vector3.UP * 0.05
	arena.player.velocity = Vector3.ZERO
