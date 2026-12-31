extends Node3D
# THE LIFT (issue 84, number 30), a separate floor in every run (`LIFT` in floors.gd, plan `shaft`). While the player fights nothing shows that this floor is different (the user). Once the floor is
# cleared the stairs grow out of the floor as ever, break in the middle and come down. Then a steel frame shoots up past the edge of the tower, and a builders' hoist comes up the frame. The way to the
# next floor, a boss's, is the ride: enemies jump on from the windows and drop from above, and the more people stand on the deck, the slower the lift. arena.lift is the lift, or null.
#   hangs   nothing of the lift is there yet, because the floor isn't cleared
#   comes   the stairs break, the frame goes up, and the lift comes up the frame
#   waits   the plate lies on the floor, and a player on the deck can pull the lever
#   rides   up. `high` says how many metres
#   top     the lift has reached the floor. Everybody gets off, and then the lift falls
# The deck is a separate small floor (plan `lift` in floors.gd) with the same number as the floor that the player leaves, so everybody walks, fights and falls there as anywhere. Nobody moves
# on the way up: the city, the old floor and the dead storeys (`wall`) sink past the deck. Between the two floors lie storeys that are in no count, so the near things sink HIGH metres, and the city
# only the one floor that the player really climbs. Only at the top everybody, the deck and the lift are put that floor higher, in the moment of the jolt, because the new floor belongs there.
# The player who leads says who jumps on and when the lift is up. Every machine works out the speed from who stands there, and follows the leader's `high`.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Mason := preload("res://game/mason.gd")
const Look := preload("res://game/lift_look.gd")
const Wreck := preload("res://game/wreck.gd")
const STOREYS := 5 # that the lift passes, with the next floor
const HIGH := STOREYS * Arena.FLOOR_H
const WIDE := 5 # cells along the tower
const DEEP := 4 # and away from the tower
const PLATE := 3 # cells: how wide the way onto the deck is
const DECK := Rect2i(Arena.COLS, 4, DEEP, WIDE) # beside the stairs. This floor and the next floor both end there (`area` in floors.gd)
const MOUTH := Vector3((Arena.COLS - 1) * Arena.CELL, 0, (4 + WIDE / 2.0) * Arena.CELL) # where the floor ends, before the middle of the deck
const BROKEN := Rect2i(14, 5, 2, 6) # the cells of what is left of the stairs
const GROWS := 1.7 # seconds until the stairs are up,
const CRACKS := 2.3 # until the stairs break,
const CRASHES := 2.95 # and until the upper half lies on the floor
const FRAME := [2.6, 5.6] # seconds: the frame shoots up
const COMES := 3.4 # and so long the lift comes up the frame,
const DEPTH := 34.0 # from so many metres below
const FASTEST := 1.7 # metres a second with one player and nobody else
const SLOWS := 0.5 # how much each more slows the lift
const SLOWEST := 0.2 # so the ride always ends
const WEIGHS := {brute = 4.0, floater = 0.5, crow = 0.0, gargoyle = 2.0} # everybody else counts as one, and a body that lies there as half
const FULL := 8.0 # with that much on the deck the motor burns
const LANDS := 1.5 # seconds that the storeys fall, all in one piece (the user)
const JUMPERS := [5, 7, 8, 10] # who jumps on from the windows of each storey, on floor 5. One more every five floors, and with each friend
const DROPS := [3, 3, 4, 0] # and who drops from above
const MOST := 14 # living enemies at once
const FLAT := Vector3(1, 0, 1)

var arena: Node3D
var number := 0
var mood := "hangs"
var t := 0.0
var high := 0.0
var out := Vector3.RIGHT # away from the tower
var across := Vector3.BACK # along the wall
var middle := Vector3.ZERO # of the deck, on the floor's own ground
var turn := Basis() # x along the wall, z away from the wall
var site: Mason.Site # the deck
var there: Mason.Site # the floor at the top
var wall := Node3D.new() # the storeys that sink past
var storeys: Array[Dictionary] = [] # {node, k, windows: [{at, x, pane, kinds, looks, who: the enemy behind the glass, next: the enemy behind that enemy}], jumped, dropped}
var block := 0.0 # seconds until the storeys lie there
var up := 0.0 # 0-1, how far the lift has come up the frame
var ropes: Node3D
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

# --- What always stands on that floor ---

# The sides of cells where neither floor has a parapet: before the plate.
static func gates() -> Dictionary:
	var all := {}
	for k in PLATE:
		all[[Vector2i(Arena.COLS - 2, DECK.position.y + 1 + k), Vector2i.RIGHT]] = true
	return all

# The broken stairs, out of sight until the floor is cleared, and the piece of the parapet that the lift breaks away (mason.gd). known: the player has seen the stairs break already.
static func wrecks(root: Node3D, arena_: Node3D, known: bool) -> void:
	var stairs := Look.stairs(arena_)
	stairs.name = "broken_stairs"
	root.add_child(stairs)
	var cells := Rect2(BROKEN.position * Arena.CELL, BROKEN.size * Arena.CELL)
	var middle_ := Vector3(cells.get_center().x, 0, cells.get_center().y)
	solid(stairs, middle_ + Vector3.UP * 3, Vector3(cells.size.x, 6, cells.size.y), Arena.FENCE)
	for part: Array in Look.LUMPS:
		solid(stairs, part[0], part[1], Arena.WORLD)
	stairs.visible = known
	if not known:
		is_hard(stairs, false)
	var wall_ := Node3D.new()
	wall_.name = "bars"
	root.add_child(wall_)
	Arena.box(wall_, MOUTH + Vector3(Arena.PARAPET_W / 2, (Arena.PARAPET_H - Arena.SLAB_H) / 2, 0), Vector3(Arena.PARAPET_W, Arena.PARAPET_H + Arena.SLAB_H, PLATE * Arena.CELL), arena_.builder.rock_of(Floors.theme(arena_.tower_seed, Floors.LIFT)))
	solid(wall_, MOUTH + Vector3(Arena.PARAPET_W / 2, 3, 0), Vector3(0.5, 6, PLATE * Arena.CELL), Arena.FENCE)

# Whether anybody runs into the broken stairs.
static func is_hard(stairs: Node3D, much: bool) -> void:
	for body in stairs.find_children("*", "StaticBody3D", false, false):
		if not body.has_meta("layer"):
			body.set_meta("layer", body.collision_layer)
		body.collision_layer = body.get_meta("layer") if much else 0

# Across the way onto the plate, before the lift is there and after the lift has gone.
static func bars(root: Node3D) -> void:
	var fence := Look.barrier()
	fence.name = "bars"
	fence.transform = Transform3D(Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT), MOUTH + Vector3.RIGHT * Arena.PARAPET_W / 2)
	root.add_child(fence)
	solid(fence, Vector3(0, 3, 0), Vector3(PLATE * Arena.CELL, 6, 0.5), Arena.FENCE)
	solid(fence, Vector3(0, 0.15, 0), Vector3(PLATE * Arena.CELL, 0.4, 0.5), Arena.WORLD)

# --- The lift hangs there, comes, and waits ---

# The player is on another floor (`settle_in` in arena.gd).
static func comes(to: Node3D, n: int) -> void:
	if to.lift or to.collapse or Floors.plan_of(to.tower_seed, n) != "shaft":
		return
	var one := new()
	one.arena = to
	one.number = n
	to.lift = one
	to.game.add_child(one)
	var stairs: Node3D = to.level.get_node_or_null("broken_stairs")
	if stairs and stairs.visible:
		one.blocks()

# Every way leads around the broken stairs.
func blocks() -> void:
	for x in BROKEN.size.x:
		for y in BROKEN.size.y:
			arena.in_the_way(arena.cell_center(BROKEN.position.x + x, BROKEN.position.y + y))

func _init() -> void:
	name = "lift"
	add_child(wall)

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

func ground() -> float:
	return Arena.floor_y(number)

# Whether the lift is the way to the next floor, instead of stairs.
func is_way() -> bool:
	return mood in ["hangs", "comes", "waits"]

# The floor is cleared.
func wakes() -> void:
	if mood != "hangs":
		return
	mood = "comes"
	t = 0.0
	builds()
	masts.position = at(middle) + Vector3.DOWN * (Look.LONG + 8)
	there = arena.mason.ask(number + 1, {high = HIGH, way = {}, gates = gates(), remembered = true}) # the player may have been up there
	there.rests = false
	there.when_solid(func() -> void:
		if mood in ["comes", "waits"] or block > 0:
			there.root.hide())

# Whether everybody is on the way up. No enemy but the lift's own comes meanwhile, and no floor is cleared.
func rides() -> bool:
	return mood == "rides"

# Everything of the lift.
func builds() -> void:
	faces()
	site = arena.mason.ask(number, {way = {plan = "lift", twist = ""}, high = -DEPTH})
	site.rests = false
	site.when_solid(furnishes)

# The numbers that follow from the place, and what slides past the deck.
func faces() -> void:
	turn = Basis(Vector3.UP.cross(out), Vector3.UP, out)
	middle = Vector3(DECK.position.x + DEEP / 2.0, 0, DECK.position.y + WIDE / 2.0) * Arena.CELL
	masts = Look.masts(turn)
	add_child(masts)
	weight = Look.counterweight()
	add_child(weight)
	wall.hide()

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
	ropes = Look.ropes([-0.5, 0.5])
	ropes.position.y = Look.TALL + 0.5
	deck.add_child(ropes)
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
	gear = Look.motor()
	deck.add_child(gear)
	solid(deck, gear.position + Vector3.UP * 0.7, Vector3(1.5, 1.4, 1.0), Arena.WORLD)
	plate = Look.plate()
	deck.add_child(plate)
	plate.rotation.x = 1.5

static func solid(on: Node3D, where: Vector3, size: Vector3, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.add_child(Arena.box_shape(size, where))
	on.add_child(body)
	return body

# The way from the floor onto the deck: the plate slams down, and the parapet there breaks away.
func opens() -> void:
	door.collision_layer = 0
	var shut: Node = arena.level.get_node_or_null("bars")
	if shut:
		shut.queue_free()
		for k in 3:
			Wreck.dust(arena, at(MOUTH) + across * (k - 1) * 2 + Vector3.UP * 0.6, 1.2)
			for n in 2:
				var lump := Vector3(randf_range(0.3, 0.8), randf_range(0.25, 0.6), randf_range(0.3, 0.6))
				var paint := Arena.matte((Wreck.rubble_look(arena) * [0.6, 0.8][n]).clamp())
				arena.gib_body(Arena.mesh_box(lump, paint), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf())), at(MOUTH) + across * (k - 1 + randf_range(-0.4, 0.4)) * 2 + Vector3.UP * randf_range(0.2, 1)), AABB(-lump / 2, lump), -out * randf_range(2, 5) + Vector3.UP * randf_range(1, 3), paint)
	lays(site.root)

func lays(on: Node3D) -> void:
	var long := middle.dot(out) - DEEP * Arena.CELL / 2.0 - MOUTH.dot(out)
	var way := solid(on, Vector3.ZERO, Vector3(PLATE * Arena.CELL, 0.2, long + 0.1), Arena.WORLD)
	way.name = "way"
	way.transform = Transform3D(turn, MOUTH + out * long / 2 - Vector3.UP * 0.1)
	for side: float in [-1, 1]: # nobody steps off beside the plate
		var rail := Arena.box_shape(Vector3(0.2, 6, long + 0.1), Vector3(side * (PLATE * Arena.CELL / 2.0 + 0.1), 3, 0))
		var fence := StaticBody3D.new()
		fence.collision_layer = Arena.FENCE
		fence.add_child(rail)
		way.add_child(fence)
	plate.scale.z = long / Look.PLATE
	plate.rotation.x = 0
	arena.play("hoist_plate", at(MOUTH))
	arena.player.rattle(0.9)
	dust(at(MOUTH), 24, 3.0)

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
	return "[F] Up to floor %d" % (number + 1) if everybody() else "The lift waits for everybody"

func more() -> Array[String]:
	return ["enemies jump on from the windows", "the fewer stand here, the faster the lift"]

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
			breaks(t - delta)
			frames(t - delta)
			prepares()
			if up >= 1:
				arena.hush(gear.get_node_or_null("motor_hoist_motor"))
				site.rests = true
				mood = "waits"
				t = 0.0
				opens()
		"waits":
			prepares()
			if pulled:
				goes()
			elif asked:
				asked = false
				arena.player.position = at(MOUTH - out * 1.5) + Vector3.UP * 0.05
				arena.player.rotation.y = atan2(-out.x, -out.z)
		"rides": climbs(delta)
		"top": leaves(delta)
	if gear:
		gear.shows(delta, load if mood == "rides" else 0.0, FULL, pace / FASTEST if mood == "rides" else float(up > 0 and up < 1))
		stretches()

# The cables reach up to the head of the frame.
func stretches() -> void:
	var head: float = masts.position.y + Look.LONG
	if is_instance_valid(ropes):
		ropes.scale.y = maxf(head - ropes.global_position.y, 0.1)
	if is_instance_valid(weight):
		weight.get_node("ropes").scale.y = maxf(head - weight.position.y - 3.3, 0.1)

# --- The stairs break, and the lift comes ---

func now(was: float, when: float) -> bool:
	return was < when and t >= when

# The stairs grow out of the floor as on every floor, and just when the stairs are up the upper half tears off and comes down.
func breaks(was: float) -> void:
	var stairs: Node3D = arena.level.get_node_or_null("broken_stairs")
	if not stairs or was > CRASHES or stairs.visible and was <= 0:
		return
	var upper: Node3D = stairs.get_node("upper")
	var where := at(Vector3(30, 0, 16))
	if now(was, 0.001):
		stairs.show()
		stairs.get_node("rubble").hide()
		arena.play("fault", where)
	stands_aside()
	stairs.position.y = -6.6 * pow(1 - clampf(t / GROWS, 0, 1), 1.6)
	if t < GROWS:
		arena.player.rattle(0.35)
		if int(t * 9) != int(was * 9):
			arena.play("stone_step", at(Vector3(30, 1, 10 + 7 * t)), 0.81 + 0.25 * t, -1)
			dust(at(Vector3(randf_range(28, 32), 0.1, randf_range(10, 22))), 8, 2.5)
	if now(was, GROWS):
		blocks()
	if now(was, CRACKS - 0.35):
		arena.play("ice_line", where + Vector3.UP * 3)
	if now(was, CRACKS):
		arena.play("break_row", where + Vector3.UP * 4)
		dust(at(Vector3(30, 3.6, 17.2)), 30, 4.0)
	var falls := clampf((t - CRACKS) / (CRASHES - CRACKS), 0, 1)
	var from := Look.stood()
	var to := Look.fell()
	upper.transform = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), falls)), from.origin.lerp(to.origin, falls * falls))
	if t >= CRASHES:
		upper.transform = to
		stairs.get_node("rubble").show()
		is_hard(stairs, true)
		arena.play("headstone", at(to.origin), 0.7, 3)
		arena.player.rattle(1.6)
		Wreck.dust(arena, at(to.origin), 2.0)
		Wreck.dust(arena, at(Vector3(30, 2, 17)), 1.4)

# Nobody is walled in by the stairs: a player who stands there is pushed out to the side.
func stands_aside() -> void:
	var me = arena.player
	var half := Vector2(BROKEN.size) * Arena.CELL / 2 + Vector2.ONE * 0.5
	var off: Vector3 = me.position - at(Vector3(BROKEN.get_center().x, 0, BROKEN.get_center().y) * Arena.CELL)
	if absf(off.x) > half.x or absf(off.z) > half.y or absf(off.y) > 3:
		return
	var way := Vector3.LEFT if half.x + off.x < half.y - absf(off.z) else Vector3.BACK * (signf(off.z) if off.z else 1.0)
	me.position += way * minf(0.2, (half.x + off.x if way == Vector3.LEFT else half.y - absf(off.z)) + 0.05)

# The frame shoots up past the edge, and then the lift comes up the frame.
func frames(was: float) -> void:
	var share := clampf((t - FRAME[0]) / (FRAME[1] - FRAME[0]), 0, 1)
	masts.position = at(middle) + Vector3.DOWN * (Look.LONG + 8) * pow(1 - share, 2)
	var beside := at(middle) - out * 4.6
	if now(was, FRAME[0]):
		arena.play("hoist_horn", at(middle), 1.11, -2)
		arena.play("cage_scrape", beside)
	if share > 0 and share < 1:
		arena.player.rattle(0.3 * (1 - share))
		if int(t * 12) != int(was * 12):
			arena.play("rack_rung", beside + across * 5.7 * (1 if randf() < 0.5 else -1), randf_range(0.8, 1.2))
			var sparks = arena.burst(beside + across * 5.7 * (1 if randf() < 0.5 else -1) + Vector3.UP * randf_range(-0.5, 0.8), Color("ffc060"), 12, 0.03)
			sparks.direction = Vector3.UP
			sparks.spread = 50
			sparks.fastest = 7
			sparks.shine = 4
	if now(was, FRAME[1]):
		arena.play("iron_pass", beside + Vector3.UP * 4)
		arena.player.rattle(1.2)
	weight.position = at(middle) + turn * Look.WEIGHT_RUNS + Vector3.UP * (lerpf(Look.LONG - 5, HIGH, up) - (Look.LONG + 8) * pow(1 - share, 2))
	weight.basis = turn
	if share < 1 or not site.solid or not door:
		return
	if up <= 0:
		site.root.show()
	up = minf(up + get_physics_process_delta_time() / COMES, 1)
	site.root.position.y = ground() - DEPTH * pow(1 - up, 1.7)
	arena.sounds.engine(gear, "hoist_motor", 1.1 - 0.3 * up, -3)

# While the player still takes a coffin: the storeys and the enemies behind the windows, a little in every step.
func prepares(at_once := false) -> void:
	if arena.is_dark():
		return
	while storeys.size() < STOREYS - 1 and (at_once or t > FRAME[1] and Engine.get_physics_frames() % 12 == 0):
		var k := storeys.size() + 1
		var one := Look.storey(arena, k, hash([arena.tower_seed, number, k]))
		one.node.position.y = k * Arena.FLOOR_H
		wall.add_child(one.node)
		one.merge({k = k, jumped = 0, dropped = 0})
		storeys.append(one)
		if not at_once:
			return
	if storeys.size() < STOREYS - 1 or not at_once and Engine.get_physics_frames() % 3:
		return
	for s in storeys:
		for w: Dictionary in s.windows:
			for n in 2:
				var place: String = ["who", "next"][n]
				if not w.has(place):
					var e: Arena.Enemy = arena.make_puppet(w.kinds[n], s.node, w.looks[n])
					e.position = Vector3(w.x + (0.0 if n == 0 else 0.35 * (1 if s.k % 2 else -1)), 0, -0.8 if n == 0 else -1.9)
					e.rotation.y = PI
					Arena.shadeless(e)
					w[place] = e
					if not at_once:
						return

# --- Up ---

# The old floor, the city and everything out there sink from now on, and the deck is the floor.
func goes() -> void:
	if mood != "waits" or not arena.next:
		return
	var me = arena.player
	changes = true
	was = arena.level
	arena.memory.leave() # the old floor as the floor is, before the deck takes the number
	arena.next.queue_free()
	arena.next = null
	var calm: bool = arena.is_dark() # the player has fallen back down, and only wants to go up again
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
	begins(plan, calm)
	arena.play("hoist_horn")
	arena.play("hoist_start", at(middle))
	me.rattle(2.0)
	me.body.speed.y -= 2.5
	me.neck.speed += Vector3(1.4, 0, 0.6)
	arena.hud.announce("KEEP THE LIFT EMPTY\nthe more stand here, the slower the lift", true)

# The deck is the floor now. under: what the tower below the old floor looks like from above. calm: nobody jumps on.
func begins(under: Array, calm := false) -> void:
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
	prepares(true)
	wall.show()
	block = LANDS
	arena.play("storey_air", at(middle) + Vector3.UP * 14)
	var more: int = number / Arena.BOSS_EVERY - 1 + (arena.coop.mates.size() * 2 if arena.coop else 0)
	for k in JUMPERS.size() if not calm else 0:
		due[k + 1] = {jumps = JUMPERS[k] + more, drops = DROPS[k] + mini(more, 2)}
		arena.to_spawn += due[k + 1].jumps + due[k + 1].drops
	if not there: # for a friend who comes now
		there = arena.mason.ask(number + 1, {high = HIGH, way = {}, gates = gates(), remembered = true})
		there.rests = false

func climbs(delta: float) -> void:
	if arena.over:
		return
	weighs()
	var want := maxf(FASTEST / (1 + SLOWS * (load - 1)), SLOWEST) * clampf((t - LANDS - 0.3) / 1.5, 0, 1) # not before the storeys lie there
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
	pounds(delta)
	if leads() and due:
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

# Everything near the deck is that much further down, and the city a fifth of that.
func sinks() -> void:
	var down := Vector3.DOWN * high
	arena.city.tilt(Transform3D(Basis(), down / STOREYS), Transform3D(Basis(), down)) # the tower under the player goes as fast as the storeys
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
	wall.position = at(MOUTH + out * 0.7) + down
	wall.basis = turn
	masts.position = at(middle) + down # the head of the frame comes nearer
	weight.transform = Transform3D(turn, at(middle) + turn * Look.WEIGHT_RUNS + Vector3.UP * (HIGH - high * 2))
	weight.visible = absf(weight.position.y - ground()) < 45
	stretches()

# All the storeys that the lift is going to pass, with the boss's floor on top, come down out of the sky in one piece (the user), before the lift moves.
func stacks(delta: float) -> void:
	var before := block
	block = maxf(block - delta, 0)
	var over := 70 * (1 - pow(1 - block / LANDS, 2))
	for s in storeys:
		s.node.position.y = s.k * Arena.FLOOR_H + over
	if there.solid:
		there.root.show()
		there.root.position.y = ground() + HIGH - high + over
	if before > 0 and block <= 0:
		arena.player.rattle(3.0)
		for k in STOREYS:
			slams(at(MOUTH) + Vector3.UP * k * Arena.FLOOR_H)
		arena.play("headstone", at(MOUTH), 0.6, 4)

func slams(where: Vector3) -> void:
	arena.play("storey_hit", where, randf_range(0.9, 1.07))
	arena.player.rattle(1.7)
	arena.player.neck.speed += Vector3(-1.2, randf_range(-0.4, 0.4), 0)
	for k in 9:
		dust(where + across * (k - 4) * 1.6 + out * 0.3, 20, 5.0)

# --- Who comes aboard (only the player who leads) ---

func sends() -> void:
	for s in storeys if block <= 0 else []:
		var all: Dictionary = due[s.k]
		var over: float = s.k * Arena.FLOOR_H - high # how high the storey is over the deck
		if s.jumped < all.jumps and over < 2.6:
			if over < -0.7: # the windows are below the deck, and who hasn't jumped has missed the lift
				arena.to_spawn = maxi(arena.to_spawn - all.jumps + s.jumped, 0)
				s.jumped = all.jumps
			elif arena.alive < MOST and (2.6 - over) / 3.3 * all.jumps >= s.jumped:
				s.jumped += 1
				jumps(s)
		if s.dropped < all.drops and over < -1.2:
			if over < -5.0:
				arena.to_spawn = maxi(arena.to_spawn - all.drops + s.dropped, 0)
				s.dropped = all.drops
			elif arena.alive < MOST and (-1.2 - over) / 3.6 * all.drops >= s.dropped:
				s.dropped += 1
				drops("brute" if s.k == 3 and s.dropped == 1 else "walker")

func brings(kind: String, look := -1) -> Arena.Enemy:
	arena.to_spawn = maxi(arena.to_spawn - 1, 0)
	var e: Arena.Enemy = arena.spawn_enemy(kind, {}, look)
	e.vaults = Vector3.ZERO
	e.rising = 0
	e.ground = ground()
	return e

# Out through the glass, over the gap and onto the deck: the very enemy who has stood behind the glass.
func jumps(s: Dictionary) -> void:
	var from: Array = s.windows.filter(func(w: Dictionary) -> bool: return is_instance_valid(w.get("who")))
	var w: Dictionary = (from if from else s.windows).pick_random()
	var here: Vector3 = s.node.to_global(w.at)
	var kind: String = w.who.kind if from else w.kinds[0]
	var look: int = w.who.look if from else randi() % Arena.Bodies.LOOKS
	bursts(w)
	var e := brings(kind, look)
	e.position = here + out * 0.2 + Vector3.DOWN * 0.85
	e.rotation.y = atan2(-out.x, -out.z)
	e.limp()
	e.shove(out * randf_range(4.6, 6.4) + across * randf_range(-1.0, 1.0) + Vector3.UP * randf_range(1.6, 2.6))
	arena.play_for_all("hoist_window", here)
	arena.sounds.deck_hit(e)

# The enemy behind the glass is out, the glass flies, and the enemy behind comes to the window.
func bursts(w: Dictionary) -> void:
	Arena.rid(w.get("who"))
	w.who = w.get("next")
	w.next = null
	if not is_instance_valid(w.pane):
		return
	var here: Vector3 = w.pane.global_position
	w.pane.queue_free()
	for of: Array in [["bfe4ea", 40, 0.05, 7], ["4a3626", 12, 0.09, 6]]:
		var bits = arena.burst(here, Color(of[0]), of[1], of[2])
		bits.direction = out
		bits.spread = 50
		bits.fastest = of[3]

# The enemies behind the glass see the player and beat against the glass. Only near the deck, so enemies out of sight cost nothing.
func pounds(delta: float) -> void:
	var quick := 1 - exp(-delta * 12)
	var out_now: Array = [] if leads() else arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Arena.Enemy) -> bool: return e.thrown or not e.parts.is_empty())
	for s in storeys:
		var over: float = s.k * Arena.FLOOR_H - high
		var near := over > -4.5 and over < 11
		s.node.visible = over > -14 # and what is far down is never seen again
		for w: Dictionary in s.windows:
			for n in 2:
				var e: Variant = w.get(["who", "next"][n])
				if not is_instance_valid(e):
					continue
				e.visible = near
				if not near:
					continue
				w.hits += delta * (1.0 if n == 0 else 0.6)
				if n == 0:
					e.position = e.position.move_toward(Vector3(w.x, 0, -0.8), delta * 2.2)
				var sways: float = sin(w.hits * 2.3 + n)
				e.turn(e.HIPS, -0.08, 0.1 * sways, 0.05 * sways, quick)
				e.turn(0, 0.22, 0.14 * sways, 0.08 * sways, quick)
				var to: Vector3 = e.to_local(arena.player.camera.global_position) - Vector3.UP * 1.5
				e.turn(1, clampf(atan2(to.y, maxf(-to.z, 0.5)), -0.7, 0.7), clampf(atan2(-to.x, maxf(-to.z, 0.5)), -0.9, 0.9), e.tilt, quick)
				for k in 2:
					var side := k * 2 - 1.0
					var beat := pow(maxf(sin(w.hits * 5.2 + k * PI), 0), 3) # one fist after the other
					e.reach(3 + k * 2, Vector3(side * 0.27, 1.42 + 0.16 * beat, -0.3 - 0.32 * beat), Vector3(side, -0.4, 0.5), quick)
			if out_now.any(func(e: Arena.Enemy) -> bool: return is_instance_valid(w.get("who")) and e.position.distance_to(w.who.global_position) < 1.5): # on a friend's machine: the leader says who jumps
				bursts(w)

func drops(kind: String) -> void:
	var e := brings(kind)
	e.position = at(middle) + turn * Vector3(randf_range(-3.4, 3.4), 13, randf_range(-1.5, 2.6))
	e.limp()
	e.shove(Vector3.DOWN * 9)
	arena.play_for_all("deck_cry", e.position)
	arena.sounds.deck_hit(e)

# --- What the motor says ---

func strains(delta: float) -> void:
	var me = arena.player
	var much := clampf((load - 1) / (FULL - 1), 0, 1)
	arena.sounds.engine(gear, "hoist_motor", 0.61 + 0.52 * pace / FASTEST - 0.11 * much, 2.0 + much * 2)
	arena.sounds.engine(gear, "hoist_load", 1.15 - 0.37 * much, -28.0 + 30.0 * sqrt(much))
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
		arena.play("rack_rung", at(middle) + across * 5 * (1 if randf() < 0.5 else -1), randf_range(0.93, 1.08))
	if load > FULL * 0.7 and randf() < delta * 0.6:
		arena.play("brake_slip", at(middle) + Vector3.UP * 4, randf_range(0.87, 1.05))
	if weight.visible and absf(weight.position.y - ground() - 2) < pace * delta * 2.2: # the counterweight goes past
		arena.play("iron_pass", weight.position)
		me.rattle(1.2)

# A player who has fallen off comes to on the deck again: under the lift hangs a chain with a hook. `wakes` in edge.gd takes the price.
func catches() -> Vector3:
	arena.hud.announce("CAUGHT\nThe hook under the lift had the coat", true)
	arena.play("coat_hook", at(middle))
	return at(middle + turn * Vector3(randf_range(-2, 2), 0.05, 1.5))

# --- The top ---

# The jolt at the top hides that everybody on the deck, the deck and the lift are put one floor higher, where the new floor belongs.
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
	var up := Vector3.UP * Arena.FLOOR_H
	var stays := []
	for e: Arena.Enemy in arena.get_tree().get_nodes_in_group("enemies") + arena.get_tree().get_nodes_in_group("bodies"):
		if not on_deck(e.position):
			e.queue_free() # on the way down to the street
			if e.is_in_group("enemies"):
				e.remove_from_group("enemies")
			continue
		e.position += up
		e.ground += Arena.FLOOR_H
		stays.append_array(e.parts)
	for thing: RigidBody3D in stays + arena.get_tree().get_nodes_in_group("gibs"):
		thing.position += up
	me.position += up
	me.velocity = Vector3.ZERO
	var deck: Node3D = site.root
	number += 1
	deck.position.y = ground()
	masts.position = at(middle) + Vector3.DOWN * HIGH
	Arena.rid(weight)
	for s in storeys:
		s.node.queue_free()
	storeys.clear()
	lies.clear()
	Floors.picked.erase(number - 1)
	arena.city.tilt(Transform3D())
	there.finish(false)
	there.root.position.y = ground()
	there.root.show()
	there.rests = true
	arena.come_to(there)
	arena.bleeds.show()
	arena.alive = arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Arena.Enemy) -> bool: return e.health > 0).size()
	changes = false
	arena.wave = number - 1
	arena.start_wave()
	arena.hush(gear.get_node_or_null("motor_hoist_motor"))
	arena.hush(gear.get_node_or_null("motor_hoist_load"))
	door.collision_layer = 0
	lays(deck)
	arena.play("hoist_stop")
	arena.play("buffer_spring", at(middle))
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
		var off: bool = arena.is_roof(me.position) and (me.position - at(MOUTH)).dot(out) < -0.4
		if not off and t > 8.0: # nobody can stay
			me.position = at(MOUTH - out * 1.2) + Vector3.UP * 0.05
			me.velocity = -out * 4
			me.rattle(1.5)
			off = true
		if off and t > 1.5 or t > 14:
			lever = 0.01
			bars(there.root) # behind the player, where the plate was
			arena.play("cage_scrape", at(middle))
			arena.play("cable_part", at(middle) + Vector3.UP * 4)
			var below := at(middle) + Vector3.DOWN * 16
			var floor_now = arena.level
			me.soon(5.8, func() -> void:
				if is_instance_valid(floor_now) and me.arena.level == floor_now and not me.arena.over:
					me.arena.play("cage_street", below))
		return
	lever += delta
	var falls := maxf(lever - 0.7, 0)
	var root: Node3D = site.root
	root.position.y = ground() - 6 * falls * falls
	root.rotation = turn * Vector3(0.05 * minf(lever, 1) + 0.12 * falls, 0, 0.07 * falls)
	masts.position.y = ground() - HIGH - 5 * falls * falls
	if lever > 4.0:
		ends()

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
	faces()
	furnishes()
	var come: int = arena.to_spawn # as the others say
	begins(Floors.as_if(number, {}, Arena.ground_plan.bind(arena.tower_seed, number)))
	arena.to_spawn = come
	high = how_high
	block = 0.0
	for s in storeys.filter(func(o: Dictionary) -> bool: return o.k * Arena.FLOOR_H < high): # everybody from down there has jumped already
		s.jumped = due[s.k].jumps
		s.dropped = due[s.k].drops
	arena.player.position = at(middle) + Vector3.UP * 0.05
	arena.player.velocity = Vector3.ZERO
