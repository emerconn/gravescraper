extends Node3D
# A floor that doesn't rest on the tower: a crane has the floor on four chains, takes the floor off, swings the floor out over the cemetery and holds the floor
# there, over a hundred and fifty metres of nothing. The floor leans to where the weight is: every body on the floor counts, dead or alive, and the player.
# lean.gd does the leaning and what slides. This does everything that hangs, breaks and rolls:
#   chains   two are yours, orange and bright, at opposite corners: a few good hits or one explosion, a second of groaning, and that
#            corner drops. The other two are in armour, and the winch hangs on the armoured chains: armoured chains always hold. All four are also how zombies get
#            to you: hand over hand down from the hook
#   rails    all around the floor, two metres at a time. A corner that drops loses all the railing there, and a railing that a crowd slides into breaks
#   grips    posts and railings, for your left hand
#   crates   piles of girders break loose when the floor gets too steep, and take along any zombie in the way
# When all the enemies are dead the crane brings the floor back, sets the floor down on the tower with a blow, and only then the stairs come.
# One crane node hangs on such a floor ("crane"), and arena.crane is the crane of the player's floor, or null.
#
# Where things are: this node and all on this node are the floor, which never moves. `out_there` is the city, and leans the other way. The
# crane stands in `out_there` as well (mast.gd).

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/crane_look.gd")
const Links := preload("res://game/links.gd")
const Mast := preload("res://game/mast.gd")
const HOOK := Mast.HOOK # how high over the floor the hook hangs. The floor leans about this point
const LIFTS := 8.0 # how far up the crane takes the floor
const KG := {brute = 300, gargoyle = 250, crow = 3, leech = 6, floater = 25, host = 100}
const PERSON := 80.0
const YOU := 90.0
const COFFIN := 900.0 # the iron coffin, with the player inside
const CRATE := 120.0
const PILE := 18.0 # what one weighs in the balance. The crane makes up for the rest
const PER_DEGREE := 950.0 # kilos times metres
const MOST := 14.0 # the most that weight alone can lean the floor
const LOOSER := 1.3 # each missing chain makes the floor easier to lean
const DROP := 34.0 # degrees, when a corner falls
const GROANS := 1.05 # seconds from the last hit until the corner falls
const SLIPS := 3.1 # then the corner hangs there until the winch slips,
const FURTHER := 6.0 # that many degrees more,
const HANGS := 5.4 # and until then
const SUMS := 0.4 # and a moment later the player is told how many enemies went down and what the enemies pay, once friends have said so as well
const DONE := 4.2 # or no longer than this when nobody's left
const HEAVES := 3.4 # until the winch has the corner up again
const TEARS := 13.5 # metres around the corner in which the railing goes too
const CROOKED := 3.2 # degrees that stay
const HITS := [0.17, 0.4] # share of a chain that a shot takes, at least and at most
const BURSTS := 300.0 # kilos times metres a second that a railing takes
const SHEET := 0.23 # how high each of the five strips of a tarpaulin is
const LET_GO := 9 # piles of girders in one drop
const LONG := 130.0 # how far the player sees enemies fall
const TIMES := {waits = 3.6, up = 2.6, out = 8.5, back = 4.4, down = 1.2, leaves = 20.0} # leaves: at the very most
const ROADS := {chain = 0.55, arm = 0.17} # how many come down a chain, and how many are dropped on you from the arm. The rest hung under the floor all along, and come up through the hatches
const DOWN := {walker = 5.4, runner = 8.5, spitter = 5.4, host = 4.8} # metres a second, down a chain
const FROM := 27.0 # how high over the floor a zombie is let go

var arena: Node3D
var number := 0
var awake := 0.0 # 0-1: the two chains that the player can break glow
var mood := "rests" # goes, hangs, comes, lands, down
var t := 0.0
var clock := 0.0
var deck := Rect2() # in metres
var middle := Vector3.ZERO # of the deck, as this floor sees the deck
var out := 0.0 # how far the arm has swung, 0-1
var up := 0.0
var from_out := 0.0
var speed_was := Vector3.ZERO
var swing := Vector3.ZERO # how hard the arm drags the floor along
var homeward := false # all the enemies are dead, and the floor goes home as soon as the corner is up again
var owed := 0 # what the enemies who went down were worth: the player gets the money when the drop is over, and not in the middle of the view
var lurches := 9.0 # seconds until something up there slips a little
var dropped: Array = [] # who's still on the way down from the arm
var weight := Vector3.ZERO # which way the weight pulls, in kilos times metres
var trim := Vector3.ZERO # what was on the floor from the start doesn't count
var crooked := Vector3.ZERO
var told := Vector3.ZERO # what the leading player's machine says about the lean, and when
var told_at := -9.0
var leans := [] # the console: [which way, how far]
var chains: Array[Dictionary] = []
var falling := {} # a corner is down: {k, t}
var warns := false # the winch on the floor is about to let a corner down (tipper.gd), and the player may hold on already
var rails: Array[Dictionary] = []
var posts: Array[Vector3] = [] # where your hand goes on each
var corners := {} # the corners between cells where a post stands. The corner (7, 10) is where the cell (7, 10) begins
var loose: Array[Dictionary] = [] # girders on the way down: {body, boxes, met, still}
var pipes: Array[RigidBody3D] = [] # and drums, cones, buckets: whatever nobody tied down
var scrap: Array[RigidBody3D] = [] # railing on the way to the street
var let_go := 0 # how many in this drop
var creaks := 0.0 # seconds until the next one
var went := 0.0
var gone_down := 0 # who
var tarps: Array[Dictionary] = []
# What you see
var out_there := Node3D.new() # what stands in the city: the top of the tower
var mast: Mast # and the crane
var stands := Vector3.ZERO # where the crane stands, from the middle of the tower
var came := 0.0 # 0-1, how far the hook has come over to the next floor and down
var bed := Node3D.new()
var rigging := Node3D.new() # what hangs: hook and chains
var lamp := Node3D.new()
var wire: MeshInstance3D
var light := OmniLight3D.new()
var hangs := Vector3.DOWN # the lamp, and how the lamp swings
var hang_speed := Vector3.ZERO
var links := Links.new() # what's left of a chain, on the hook

func _init() -> void: # all the nodes hang together from the start, or some nodes would be left over when a floor is thrown away half built
	out_there.top_level = true
	for n: Node3D in [rigging, out_there, lamp]:
		add_child(n)
	rigging.add_child(links)
	bed.hide()
	out_there.add_child(bed)
	lamp.add_child(light)

# b: who builds this floor bit by bit (mason.gd), and says when to rest.
func setup(from: Node3D, floor_number: int, plan: Dictionary, look: Dictionary, taken: Dictionary, b: Variant = null) -> void:
	arena = from
	number = floor_number
	name = "crane"
	var cells := Floors.area(arena.tower_seed, number).grow(-1)
	deck = Rect2(cells.position * Arena.CELL, cells.size * Arena.CELL)
	middle = Vector3(deck.get_center().x, 0, deck.get_center().y)
	stands = Mast.plan(arena.tower_seed, number).at
	var rng := Arena.seeded(hash("%d/%d/crane" % [arena.tower_seed, number]))
	var first := rng.randi() % 2
	for part: Callable in [put_rails.bind(cells), put_chains.bind(first, look), put_posts.bind(plan, rng, look, taken), put_pipes.bind(plan, rng, taken), put_litter.bind(plan, rng, taken), put_litter.bind(plan, rng, taken), put_litter.bind(plan, rng, taken), put_litter.bind(plan, rng, taken), put_up]:
		if b and b.tired(): await b.go
		part.call()

# --- Building the crane floor ---

func put_rails(cells: Rect2i) -> void:
	var root := get_parent()
	var all := []
	for side in 4: # -z, +x, +z, -x
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, -side * PI / 2)
		var along := Vector3.RIGHT.rotated(Vector3.UP, -side * PI / 2)
		var n := cells.size.x if side % 2 == 0 else cells.size.y
		var edge := middle + ahead * ((cells.size.y if side % 2 == 0 else cells.size.x) * Arena.CELL / 2.0)
		for i in n:
			var at := edge + along * ((i + 0.5) * Arena.CELL - n * Arena.CELL / 2.0) - ahead * 0.08
			var turned := Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), at)
			var boxes := Look.rail(i % 6 == 3)
			for b: Array in boxes:
				b[0] = turned * b[0]
			all.append_array(boxes)
			arena.box(root, at + Vector3.UP * 0.58, Vector3(Arena.CELL, 1.16, 0.14) if side % 2 == 0 else Vector3(0.14, 1.16, Arena.CELL), null, Arena.GRATE)
			var body: Node3D = root.get_node("solid%d" % Arena.GRATE)
			rails.append({at = at, out = ahead, along = along, boxes = boxes, shape = body.get_child(-1), heat = 0.0, due = false, gone = false})
			for b: Array in Look.stub():
				all.append([turned * Transform3D(Basis(), Vector3(-1, 0, 0)) * b[0], b[1], b[2]])
		arena.box(root, edge + ahead * 0.3 + Vector3.UP * 3, Vector3(n * Arena.CELL + 1.2, 6, 0.6) if side % 2 == 0 else Vector3(0.6, 6, n * Arena.CELL + 1.2), null, Arena.FENCE)
	all.append_array(Look.frame(deck, Arena.stairwell(number - 1)))
	for k in 60: # a warning all along the edge
		var side := k % 4
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, -side * PI / 2)
		var long := deck.size.x if side % 2 == 0 else deck.size.y
		var far := (deck.size.y if side % 2 == 0 else deck.size.x) / 2
		var at := middle + ahead * (far - 0.32) + Vector3.RIGHT.rotated(Vector3.UP, -side * PI / 2) * ((k / 4 + 0.5) / 15.0 - 0.5) * long
		Look.box(all, at + Vector3.UP * 0.006, Vector3(long / 15 * 0.5, 0.012, 0.34), Look.paint("c9971a"), Vector3(0, -side * PI / 2, 0))
	Arena.batch(root, all)

func put_chains(first: int, look: Dictionary) -> void:
	var all := []
	var ring := middle + Vector3.UP * HOOK
	Look.draw(rigging, Look.hook().map(func(b: Array) -> Array: return [Transform3D(b[0].basis, b[0].origin + ring), b[1], b[2]]))
	for k in 4:
		var way := Vector3([-1, 1, 1, -1][k], 0, [-1, -1, 1, 1][k])
		var corner := middle + way * Vector3(deck.size.x / 2 - 0.6, 0, deck.size.y / 2 - 0.6)
		way = ((corner - middle) * Vector3(1, 0, 1)).normalized()
		var yours := k % 2 == first
		all.append_array(Look.anchor(corner, -way, yours))
		var turn := atan2(-way.x, -way.z)
		Arena.hard(get_parent(), [[corner + Vector3.UP * 0.35, Vector3(0.85, 0.6, 0.85), turn], [corner + Vector3.UP * 0.78, Vector3(0.5, 0.3, 0.24), turn]])
		var foot := corner + Vector3.UP * 0.85
		var node := Node3D.new()
		var line := ring - foot
		node.transform = Transform3D(Basis.looking_at(-line, Vector3.UP), foot)
		rigging.add_child(node)
		Look.draw(node, Look.chain(line.length(), yours) + Look.shackle())
		var heat: Arena.Paint
		if yours: # the chain gets hotter with every hit
			heat = Arena.glow(Look.HOT, 0.55).duplicate()
			for m in node.get_children():
				m.material_override = Look.paint("6f767a", 0.8) # plain steel until a hit counts (`awake`)
		else:
			Look.draw(node, Look.armour())
		var body := StaticBody3D.new() # what a shot meets
		body.collision_layer = Arena.WORLD
		body.set_meta("chain", k)
		var shape := Arena.box_shape(Vector3(0.7, 0.7, line.length() - 0.4))
		shape.position.z = line.length() / 2 + 0.2
		body.add_child(shape)
		node.add_child(body)
		var board := Look.sign_board(yours) # between two posts, looking at the middle
		board.position = corner - way * 0.1 + way.rotated(Vector3.UP, PI / 2) * 1.7 + Vector3.UP * 1.5
		board.rotation.y = atan2(-way.x, -way.z)
		get_parent().add_child(board)
		chains.append({at = foot, way = way, yours = yours, left = 1.0, state = "holds", t = 0.0, node = node, body = body, heat = heat, line = line, jig = 0.0})
		var glows := OmniLight3D.new()
		chains[-1].shine = glows
		glows.position = corner - way * 1.6 + Vector3.UP * 2.0
		glows.light_color = Color(look.lamp)
		glows.light_energy = 2.2 if yours else 1.6
		glows.omni_range = 8.0
		get_parent().add_child(glows)
	Arena.batch(get_parent(), all)

# Posts on the corners between four cells: no straight step leads there, and the way goes round for a diagonal step (`corners`, `path` in arena.gd). And every second post is a lamp. Tarpaulins hang between two posts.
func put_posts(plan: Dictionary, rng: RandomNumberGenerator, look: Dictionary, taken: Dictionary) -> void:
	var all := []
	var spots: Array[Vector2i] = []
	var free := func(c: Vector2i) -> bool: # all four cells around this corner
		return range(4).all(func(k: int) -> bool:
			var at := c - Vector2i(k % 2, k / 2)
			return plan.get(at, " ") == "." and at not in taken and not Floors.near_stairs(at) and not Floors.landing(number).has_point(at))
	var tries: Array[Vector2i] = []
	for at: Vector2i in plan:
		if free.call(at):
			tries.append(at)
	var between: Array[Vector2i] = []
	for i in 3: # a frame with a sheet of tarpaulin
		for k in 20:
			var c: Vector2i = tries[rng.randi() % tries.size()]
			var along := Vector2i(2, 0) if rng.randf() < 0.5 else Vector2i(0, 2)
			if not free.call(c + along) or not free.call(c + along / 2) or tarps.any(func(s: Dictionary) -> bool: return (s.cell - c).length_squared() < 40):
				continue
			between.append_array([c, c + along])
			var from := Vector3(c.x, 0, c.y) * Arena.CELL
			var to := from + Vector3(along.x, 0, along.y) * Arena.CELL
			for at: Vector3 in [from, to]:
				Look.beam(all, at, at + Vector3.UP * 3.3, 0.12, Look.paint("6f7579", 0.6))
				posts.append(at + Vector3.UP * 1.12)
				arena.box(get_parent(), at + Vector3.UP * 0.7, Vector3(0.16, 1.4, 0.16), null, Arena.GRATE)
			Look.beam(all, from + Vector3.UP * 3.25, to + Vector3.UP * 3.25, 0.1, Look.paint("6f7579", 0.6))
			var rows := []
			for row in 5: # short enough to look under
				rows.append([Transform3D(Basis(), Vector3.DOWN * (row + 0.5) * SHEET), Vector3(3.7, SHEET, 0.05), Look.paint(["2f5a7a", "2a5270", "346384"][row % 3])])
			var holder := Node3D.new()
			holder.transform = Transform3D(Basis(Vector3.UP, 0.0 if along.x else PI / 2), (from + to) / 2 + Vector3.UP * 3.2)
			Arena.batch(holder, rows)
			get_parent().add_child(holder)
			tarps.append({cell = c, node = holder, mesh = holder.get_child(0).multimesh, bend = [0.0, 0.0, 0.0, 0.0, 0.0], speed = [0.0, 0.0, 0.0, 0.0, 0.0]})
			break
	for c in chains: # close enough to the player's chains that all the zombies go past the player, on both sides
		var near := tries.filter(func(at: Vector2i) -> bool:
			var d: float = (Vector3(at.x, 0, at.y) * Arena.CELL - c.at).length()
			return d > 5.5 and d < 10.5)
		for i in 40:
			if c.yours and near and spots.filter(func(at: Vector2i) -> bool: return at in near).size() < 3:
				var at: Vector2i = near[rng.randi() % near.size()]
				if (spots + between).all(func(s: Vector2i) -> bool: return (s - at).length_squared() >= 5):
					spots.append(at)
	for i in tries.size():
		var c: Vector2i = tries[rng.randi() % tries.size()]
		if spots.size() < 17 and (spots + between).all(func(s: Vector2i) -> bool: return (s - c).length_squared() >= 9.5):
			spots.append(c)
	for c: Vector2i in spots + between:
		corners[c] = true
	var lit: Array[OmniLight3D] = []
	var dark: Array[MeshInstance3D] = []
	for i in spots.size():
		var at := Vector3(spots[i].x, 0, spots[i].y) * Arena.CELL
		var tall := i % 3 != 1
		for b: Array in Look.post(tall):
			all.append([Transform3D(Basis(Vector3.UP, PI / 4 * (i % 4)), at) * b[0], b[1], b[2]])
		posts.append(at + Vector3.UP * 1.12)
		arena.box(get_parent(), at + Vector3.UP * 0.7, Vector3(0.2, 1.4, 0.2), null, Arena.GRATE)
		if tall:
			var glass := Look.glass()
			glass.transform = Transform3D(Basis(Vector3.UP, PI / 4 * (i % 4)), at + Vector3.UP * 3.45)
			if arena.unlit:
				glass.material_override = arena.slate
			get_parent().add_child(glass)
			if i % 3 == 0:
				arena.builder.add_light(get_parent(), at + Vector3.UP * 3.6, look, glass)
				if get_parent().get_child(-1) is OmniLight3D: # not on a floor you've come back to
					lit.append(get_parent().get_child(-1))
			else:
				dark.append(glass)
	for glass in dark: # lamps that don't light anything go out with the nearest lamp that does
		var nearest: OmniLight3D = null
		for l in lit:
			if not nearest or l.position.distance_to(glass.position) < nearest.position.distance_to(glass.position):
				nearest = l
		if nearest:
			nearest.set_meta("and", nearest.get_meta("and", []) + [glass])
	Arena.batch(get_parent(), all)

# Loose steel pipes that roll about as soon as the floor leans.
func put_pipes(plan: Dictionary, rng: RandomNumberGenerator, taken: Dictionary) -> void:
	var free := plan.keys().filter(func(c: Vector2i) -> bool: return plan[c] == "." and c not in taken and not Floors.kept_clear(c, number) and plan.get(c + Vector2i.RIGHT, " ") == "." and c + Vector2i.RIGHT not in taken)
	if not free:
		return
	for i in 3:
		var c: Vector2i = free[rng.randi() % free.size()]
		var turn := rng.randf() * TAU
		for k in 3:
			var long := rng.randf_range(2.2, 3.2)
			var b := RigidBody3D.new()
			b.physics_interpolation_mode = Arena.GLIDES
			b.mass = 45
			b.collision_layer = Arena.DEAD
			b.collision_mask = Arena.SOLID | Arena.DEAD
			b.continuous_cd = true
			b.freeze = true # until the floor leans for the first time
			b.physics_material_override = PhysicsMaterial.new()
			b.physics_material_override.friction = 0.5
			var shape := CollisionShape3D.new()
			shape.shape = CylinderShape3D.new()
			shape.shape.radius = 0.155
			shape.shape.height = long
			shape.rotation.z = PI / 2
			b.add_child(shape)
			Look.draw(b, Look.pipe(long, ["8a4a26", "7d8488", "6a5a30"][i]))
			b.transform = Transform3D(Basis(Vector3.UP, turn), arena.cell_center(c.x, c.y) + Vector3(0, 0.16 if k < 2 else 0.44, 0) + Vector3(0, 0, (k - 0.5) * 0.34 if k < 2 else 0.0).rotated(Vector3.UP, turn))
			get_parent().add_child(b)
			pipes.append(b)

# Litter that nobody tied down: the litter goes before any zombie slips, so the player sees at once how steep the floor is.
func put_litter(plan: Dictionary, rng: RandomNumberGenerator, taken: Dictionary) -> void:
	var free := plan.keys().filter(func(c: Vector2i) -> bool: return plan[c] == "." and c not in taken and not Floors.kept_clear(c, number))
	if not free:
		return
	for i in 6: # and the function is called four times, so nobody waits for the litter
		var kind: String = ["cone", "drum", "bucket", "plank", "cone", ["plank", "helmet"][rng.randi() % 2]][i]
		var c: Vector2i = free[rng.randi() % free.size()]
		var size: Vector3 = Look.LITTER[kind].size
		var b := RigidBody3D.new()
		b.physics_interpolation_mode = Arena.GLIDES
		b.mass = Look.LITTER[kind].kg
		b.collision_layer = Arena.DEAD
		b.collision_mask = Arena.SOLID | Arena.DEAD
		b.freeze = true
		b.physics_material_override = PhysicsMaterial.new()
		b.physics_material_override.friction = 0.35
		b.physics_material_override.bounce = 0.25
		if kind != "drum":
			b.set_meta("small", true)
		var shape := CollisionShape3D.new()
		if kind == "drum":
			shape.shape = CylinderShape3D.new()
			shape.shape.radius = size.x / 2
			shape.shape.height = size.y
		else:
			shape.shape = BoxShape3D.new()
			shape.shape.size = size
		b.add_child(shape)
		Look.draw(b, Look.litter(kind, rng.randi() % 6))
		b.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), arena.cell_center(c.x, c.y) + Vector3(rng.randf_range(-0.5, 0.5), size.y / 2 + 0.005, rng.randf_range(-0.5, 0.5)))
		get_parent().add_child(b)
		pipes.append(b)

# What the floor leaves on top of the tower, and the lamp over the middle.
func put_up() -> void:
	var ground := Vector3.UP * Arena.floor_y(number)
	Look.draw(bed, Look.bed(deck, ground.y - Arena.SLAB_H), false)
	Look.draw(lamp, Look.lamp(), false)
	wire = Arena.mesh_box(Vector3(0.05, 1, 0.05), Look.paint(Look.DARK, 0.5))
	add_child(wire)
	light.light_color = Color("fff0c8")
	light.light_energy = 3.2
	light.omni_range = 15.0
	light.position.y = -0.6
	links.knows(self, 0.0)
	links.ring = middle + Vector3.UP * HOOK

func _ready() -> void:
	place(0.0)

# --- The day's work ---

# The wave starts: after a moment the crane takes the player up.
func begin() -> void:
	t = 0

# Whether the floor hangs out there, with nothing underneath.
func is_out() -> bool:
	return mood == "hangs"

# Whether one of your chains still holds the corner over there.
func drops_there(way: Vector3) -> bool:
	return chains.any(func(c: Dictionary) -> bool: return c.yours and c.state == "holds" and c.way.dot(way) > 0.85)

func is_down() -> bool:
	return mood == "down"

# All the enemies are dead and the floor is on the way back, so the fight is over, though the next floor isn't there yet.
func is_home() -> bool:
	return homeward or mood in ["comes", "lands", "down"]

# Whether the dead stay, because the dead count.
func keeps() -> bool:
	return mood not in ["lands", "down"]

# Which pieces of railing are gone.
func torn() -> Array:
	return range(rails.size()).filter(func(i: int) -> bool: return rails[i].gone)

# The player has been here before, and the floor has been standing on the tower since. open: where the floor has no railing any more
func is_over(open := []) -> void:
	for i: int in open:
		rails[i].gone = true
		rails[i].shape.disabled = true
		for b: Array in rails[i].boxes:
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), rails[i].at))
	mood = "down"
	t = 99
	for c in chains:
		c.state = "gone"
		c.body.collision_layer = 0
	for b in pipes:
		b.freeze = false
	for n: Node3D in [rigging, lamp, wire]:
		n.hide()

# Everybody is dead: back onto the tower. If a corner is down, that comes up first.
func home() -> void:
	if is_home():
		return
	if arena.coop and arena.coop.leads():
		arena.coop.net.tell("crane_home", [number])
	homeward = true
	if not falling:
		go_home()

func go_home() -> void:
	homeward = false
	mood = "comes"
	t = 0
	from_out = out
	if out < 0.01: # the floor had hardly left
		t = TIMES.back - 0.3
	for c in chains: # the chain can wait now
		if c.state == "groans":
			c.state = "holds"
			c.left = 0.2
	arena.play("girder", arena.player.position + Vector3.UP * 14)
	arena.lean.to(Vector3.ZERO, 0, 2.6, 2.6)

func _physics_process(delta: float) -> void:
	if arena.level != get_parent():
		return
	clock += delta
	if arena.over: # nobody's left to carry
		hush_motor()
		return
	t += delta
	var was := place_of(out, up)
	match mood:
		"rests":
			if t > TIMES.waits and arena.wave == number and not arena.next:
				lift_off()
		"goes":
			up = smoothstep(0, 1, t / TIMES.up)
			out = smoothstep(0, 1, (t - 1.2) / TIMES.out)
			if out >= 1 and up >= 1:
				mood = "hangs"
				hush_motor()
				arena.play("strain", arena.player.position + Vector3.UP * 10)
				arena.hud.announce("TWO CHAINS ARE YOURS\nshoot one, and hold on")
		"comes":
			var before := up
			out = from_out * (1 - smoothstep(0, 1, t / TIMES.back))
			var low := clampf((t - TIMES.back + 0.3) / TIMES.down, 0, 1)
			up = minf(up, 1 - low * low)
			if t > TIMES.back - 0.1 and before >= 1 and up < 1:
				arena.play("rumble")
			if t > 0.8:
				arena.lean.to(Vector3.ZERO, 0, 6.0, 5.0)
			if low >= 1:
				touch_down()
		"lands", "down":
			leave()
	if not keeps():
		return
	arena.lean.gone = place_of(out, up)
	var now := (place_of(out, up) - was) / delta
	swing = swing.lerp((now - speed_was) / delta if speed_was.distance_to(now) < 1 else Vector3.ZERO, 0.08)
	speed_was = now
	arena.lean.pivot = get_parent().position + middle + Vector3.UP * HOOK
	if mood in ["goes", "comes"]:
		pulls(clampf(0.25 + now.length() / 14 + (0.5 if now.y > 0.3 else 0.0), 0, 1), 12.0)
	for c in chains:
		groan(c, delta)
	if falling:
		hang_down(delta)
	elif mood in ["goes", "hangs"]:
		if Engine.get_physics_frames() % 10 == 0:
			weigh()
		balance()
		lurch(delta)
	swings()
	creak(delta)
	roll(delta)
	press(delta)
	land_zombies()

# The motor, up there. hard: how much work the motor has, 0-1.
func pulls(hard: float, high: float) -> void:
	arena.sounds.engine(self, "winch", lerpf(0.62, 1.08, hard), lerpf(-4, 3, hard), arena.player.position + Vector3.UP * high)

func hush_motor() -> void:
	arena.hush(get_node_or_null("motor_winch"))

# When the floor leans, something up there slips a little every few seconds, and the player and all zombies find out how firmly the player and the zombies stand.
func lurch(delta: float) -> void:
	lurches -= delta
	if lurches > 0 or arena.lean.far < 4.5 or arena.lean.far > MOST - 2:
		return
	lurches = randf_range(6.0, 11.0)
	arena.lean.kick(arena.lean.way, 9)
	arena.play("chain_out", arena.player.position + Vector3.UP * 9, 0.7, 2)
	arena.play("strain", arena.player.position + Vector3.UP * 7, 0.8, 3)
	var me: CharacterBody3D = arena.player
	me.rattle(0.7)
	me.body.speed += me.basis.inverse() * arena.lean.way * 0.8 + Vector3.DOWN * 0.9
	for c in chains:
		c.jig = maxf(c.jig, 0.8)

# 200 tons on four chains are never quiet: every time the floor swings back, and the further the floor leans the lower the sound.
func creak(delta: float) -> void:
	creaks -= delta
	var goes: float = arena.lean.speed.dot(arena.lean.way)
	if creaks <= 0 and arena.lean.far > 2.0 and (goes < 0) != (went < 0):
		creaks = randf_range(1.6, 3.0)
		var c: Dictionary = chains.pick_random()
		arena.play(["strain", "girder", "taut"][randi() % 3 if arena.lean.far < 8 else randi() % 2], get_parent().position + c.at + c.line.normalized() * 5, lerpf(1.0, 0.6, clampf(arena.lean.far / 14, 0, 1)), 2)
	went = goes

# Where the crane has the floor, from where the floor belongs.
func place_of(out_now: float, up_now: float) -> Vector3:
	var from := Vector3(-stands.x, 0, -stands.z)
	var angle := Vector2(from.x, from.z).angle_to(Vector2(from.x, -from.z))
	return stands + from.rotated(Vector3.UP, -angle * out_now) + Vector3.UP * LIFTS * up_now

func lift_off() -> void:
	mood = "goes"
	t = 0
	arena.play("fault", null, 1.1, -2)
	arena.play("girder", arena.player.position + Vector3.UP * 12)
	arena.play("chain_out", arena.player.position + Vector3.UP * 6)
	arena.player.rattle(1.2)
	arena.lean.kick(chains[randi() % 4].way, 9)
	arena.hud.announce("THE CRANE TAKES YOU ALONG")
	for k in 24: # dust out of the gap all around
		var r: Dictionary = rails[randi() % rails.size()]
		var dust = arena.burst(get_parent().position + r.at + Vector3.DOWN * 0.3, Color("8a8072"), 14, 0.16)
		dust.direction = r.out + Vector3.UP * 0.6
		dust.spread = 40
		dust.fastest = 4.0
		dust.life = 1.2
		dust.shrinks = true

# The floor is on the tower again, and the floor weighs 200 tons.
func touch_down() -> void:
	mood = "lands"
	t = 0
	out = 0
	up = 0
	hush_motor()
	arena.lean.gone = Vector3.ZERO
	arena.lean.to(Vector3.ZERO, 0, 260.0, 30.0) # whatever was left of the lean goes with the blow
	for c in chains:
		c.body.collision_layer = 0
		c.state = "gone"
		c.jig = 1.0
	if not is_instance_valid(mast):
		mast = Mast.of(arena, number)
		mast.up = 1.0
		mast._process(0.0)
	mast.way = atan2(mast.arm.position.x - middle.x, mast.arm.position.z - middle.z)
	mast.aside = 0.0
	mast.reach = Vector2(mast.arm.position.x - middle.x, mast.arm.position.z - middle.z).length()
	mast.turns_to(mast.way)
	mast.hangs_down(mast.arm.position.y - Arena.floor_y(number) - HOOK - Mast.BLOCK)
	mast.takes(self) # hook and chains are the winch's from now on (winch.gd)
	for n: Node3D in rigging.get_children() + [lamp, wire]: # and here only the chains stay that still hold
		n.visible = chains.any(func(c: Dictionary) -> bool: return c.node == n) and n.visible
	var me: CharacterBody3D = arena.player
	me.shake = 2.0
	me.body.speed += Vector3(0, -3.0, 0)
	me.neck.speed += Vector3(-1.8, 0, randf_range(-1, 1))
	me.arms.speed.y -= 2.2
	if me.is_on_floor():
		me.velocity.y = 2.6
	arena.play("iron_land")
	arena.play("fault", null, 0.8)
	arena.play("wreck", me.position + Vector3.DOWN * 2, 0.7)
	for b: Node in arena.game.get_children() + get_parent().get_children():
		if b is RigidBody3D and not b.freeze:
			b.sleeping = false
			b.apply_central_impulse(Vector3(randfn(0, 0.6), randf_range(2.0, 4.5), randfn(0, 0.6)) * b.mass)
	for r: Dictionary in rails:
		if randf() < 0.5:
			var dust = arena.burst(get_parent().position + r.at + r.out * 0.4 + Vector3.DOWN * 0.2, Color("8a8072"), 18, 0.2)
			dust.direction = r.out * 0.6 + Vector3.UP
			dust.spread = 35
			dust.fastest = 7.0
			dust.life = 1.4
			dust.damping = 4
			dust.shrinks = true

# A shackle has burst open, and the chain is the winch's (winch.gd).
func lets_go_of(k: int) -> void:
	var c := chains[k]
	c.node.hide()
	if not c.yours: # the plates fall off
		var plates := Look.armour().slice(0, 12).map(func(b: Array) -> Array: return [c.node.transform * b[0], b[1], b[2]])
		arena.only_here(arena.breaks.crumble.bind(plates, c.at + c.line.normalized() * 2, -c.way * 0.3, get_parent().position.y))

# The winch and the arm take the chains away, and only then there's room for the next floor.
func leave() -> void:
	if mood == "down":
		return
	if t > 0.5 and not arena.lean.is_level():
		arena.lean.reset()
	if is_instance_valid(mast) and mast.winch and not mast.winch.is_clear() and t < TIMES.leaves:
		return
	mood = "down"
	t = 0
	if arena.alive + arena.to_spawn <= 0 and not arena.over and (not arena.coop or arena.coop.leads()): # or the leading friend's machine will say so
		arena.floor_cleared()

# What friends see before you do.
func down_now() -> void:
	if mood not in ["lands", "down"]:
		touch_down()
	if is_instance_valid(mast) and mast.winch:
		mast.winch.hurries()
	t = TIMES.leaves
	leave()

# --- Weight ---

func kilos(e: Node3D) -> float:
	return KG.get(e.kind, PERSON) * (0.75 if e.crawling else 1.0)

func weigh() -> void:
	weight = Vector3.ZERO
	var add := func(at: Vector3, kg: float) -> void:
		var here: Vector3 = (at - get_parent().position - middle) * Vector3(1, 0, 1)
		if absf(here.x) < deck.size.x / 2 + 0.6 and absf(here.z) < deck.size.y / 2 + 0.6 and at.y > get_parent().position.y - 1:
			weight += here * kg
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.rising <= 0:
			add.call(e.position, kilos(e))
	for e: Node3D in arena.get_tree().get_nodes_in_group("bodies"):
		if e.rising <= 0:
			add.call(e.position, kilos(e))
	add.call(arena.player.position, YOU if not arena.player.suit else COFFIN)
	if arena.coop:
		for m: Node3D in arena.coop.mates.values():
			if m.visible:
				add.call(m.global_position, YOU)
	for d: Node3D in arena.get_tree().get_nodes_in_group("drones"):
		if d.has_method("board") and d.mood == "open": # the iron coffin, with nobody inside
			add.call(d.position, COFFIN)
	for l in loose:
		add.call(l.body.position + get_parent().position, PILE)
	for b in pipes:
		if is_instance_valid(b) and not b.freeze:
			add.call(b.position + get_parent().position, b.mass * 0.35)
	weight -= trim

# Like a ship: to where the weight is, with a chain or two less more than before, and never quite still.
func balance() -> void:
	var degrees := minf(weight.length() / PER_DEGREE * pow(LOOSER, chains.filter(func(c: Dictionary) -> bool: return c.state == "gone").size()), MOST)
	var to := weight.normalized() * degrees + crooked
	if arena.coop:
		if arena.coop.leads():
			if to.distance_to(told) > 0.4 and clock - told_at > 0.2 or clock - told_at > 1.5:
				told = to
				told_at = clock
				arena.coop.net.tell("lean", [number, to])
		else:
			to = told
	if leans:
		to = (leans[0] * Vector3(1, 0, 1)).normalized() * leans[1]
	to += Vector3(sin(clock * 0.7), 0, cos(clock * 0.53 + 1)) * 0.5 # the wind
	to += (swing * 2.0).limit_length(4.0)
	to = to.limit_length(MOST + 1.5) if not leans else to # never more than zombies can climb on hands and feet
	arena.lean.to(to, to.length())

# --- Chains ---

# A shot has met something. what: the body the shot hit.
func shot(what: Object, at: Vector3, damage: float) -> void:
	rattles(at, damage)
	if is_instance_valid(what) and what.has_meta("chain"):
		strain(what.get_meta("chain"), clampf(damage / 260.0, HITS[0], HITS[1]), at)

# An explosion, or a blow.
func shock(at: Vector3, reach: float, share := 1.0) -> void:
	if keeps() and links.has_loose():
		links.shock(at - get_parent().position, reach * 1.6, 12.0 * clampf(share, 0.3, 1.0))
	for k in chains.size():
		var c := chains[k]
		var from: Vector3 = get_parent().position + c.at
		var near := Geometry3D.get_closest_point_to_segment(at, from, from + c.line)
		if near.distance_to(at) < reach:
			strain(k, share, near)

func strain(k: int, share: float, at: Vector3) -> void:
	var c := chains[k]
	var sparks = arena.burst(at, Color("ffc060") if c.yours else Color("d8dce0"), 26 if c.yours else 12, 0.04)
	sparks.shine = 3.0
	sparks.fastest = 9.0
	c.jig = 1.0
	if not c.yours:
		arena.play("hull_hit", at, randf_range(0.9, 1.2))
		return
	arena.play("link_strike", at, 0.86 + c.left * 0.35 - 0.22 * share, lerpf(-5, 3, smoothstep(0, 0.5, share)))
	if c.state != "holds" or mood != "hangs" or is_home(): # on the way out no hit counts, or the corner dropped the moment the floor was there (the user)
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("chain", [number, k, float(share)])
	c.left -= share
	arena.lean.kick(c.way, 1.5)
	if c.left < 0.4:
		arena.play("link_tight", at)
	if c.left <= 0 and (not arena.coop or arena.coop.leads()):
		gives(k)

# The hit was too much: the chain stretches, screams, and the player has a second.
func gives(k: int) -> void:
	var c := chains[k]
	if c.state != "holds" or is_home():
		return
	if arena.coop and arena.coop.leads():
		arena.coop.net.tell("chain_goes", [number, k])
	c.state = "groans"
	c.left = 0
	c.t = 0
	arena.hud.announce("HOLD ON", true)
	arena.play("groan_steel", get_parent().position + c.at)
	arena.lean.kick(c.way, 7)

# A chain is about to go.
func is_groaning() -> bool:
	return warns or chains.any(func(c: Dictionary) -> bool: return c.state == "groans")

func groan(c: Dictionary, delta: float) -> void:
	c.jig = maxf(c.jig - delta * 1.6, 1.0 if c.state == "groans" else 0.0)
	if c.state != "groans":
		return
	if is_home(): # too late for that
		c.state = "holds"
		c.left = 0.2
		return
	c.t += delta
	arena.player.rattle(0.45)
	if randf() < 0.4:
		var sparks = arena.burst(get_parent().position + c.at + c.line.normalized() * randf_range(0.5, 5), Color("ffd070"), 8, 0.04)
		sparks.shine = 3.0
	if c.t >= GROANS:
		snap(chains.find(c))

# And that corner drops.
func snap(k: int) -> void:
	var c := chains[k]
	c.state = "gone"
	c.body.collision_layer = 0
	if falling: # the other corner was still down: the floor goes over to this side
		crooked += chains[falling.k].way * CROOKED
	arena.hud.learn.call("chain")
	drops(k)
	var at: Vector3 = get_parent().position + c.at
	arena.play("shackle_burst", at)
	breaks_off(c)
	var dies := light.create_tween() # the lamp goes out, and comes back
	for bright: float in [0.0, 2.2, 0.0, 0.4, 0.0, 3.2]:
		dies.tween_property(light, "light_energy", bright, 0.03).set_delay(randf_range(0.04, 0.22))
	for n in 3:
		var sparks = arena.burst(at + c.line.normalized() * n, Color("ffd070"), 40, 0.05)
		sparks.shine = 4.0
		sparks.fastest = 14.0

# The corner goes down with everybody on the corner. whole: the chain holds, and the winch only lets the corner down (tipper.gd). deeper: degrees.
func drops(k: int, whole := false, deeper := 0.0) -> void:
	var c := chains[k]
	falling = {k = k, t = 0.0, ends = HANGS, tears = torn_by(c), whole = whole, deeper = deeper}
	let_go = 0
	gone_down = 0
	hush_motor()
	arena.lean.to(c.way, DROP + deeper, 13.0, 3.3)
	arena.lean.speed += c.way * 0.6
	arena.play("corner_gives")
	var me: CharacterBody3D = arena.player
	me.rattle(1.7)
	me.body.speed += me.basis.inverse() * c.way * 1.6 + Vector3.DOWN * 2.6
	me.neck.speed += Vector3(-1.6, 0, 2.0 * signf(c.way.dot(me.basis.x)))
	me.arms.speed += Vector3(0, 2.0, 0.6)
	me.wrist.speed += Vector3(3, randf_range(-2, 2), randf_range(-2, 2))
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.rope and e.rope.k == k and e.frozen > 0:
			e.frozen = 0
			e.tint()
		if not e.parts and e.rising <= 0 and not e.boss:
			e.trunk.speed += Vector3(randf_range(-6, 6), randf_range(-2, 2), randf_range(-6, 6))

func hang_down(delta: float) -> void:
	var before: float = falling.t
	falling.t += delta
	var c := chains[falling.k]
	var me: CharacterBody3D = arena.player
	if homeward and falling.ends == HANGS: # nobody's left, so you needn't wait
		falling.ends = clampf(falling.t + 0.9, DONE, HANGS)
	while falling.tears and falling.t > falling.tears[0][0]:
		peel(falling.tears.pop_front()[1])
	if before < SLIPS and falling.t >= SLIPS:
		slips_again(c)
	if before < falling.ends and falling.t >= falling.ends:
		arena.play("winch_horn", me.position + Vector3.UP * 14)
		arena.play("girder", null, 0.8, 3)
		if not falling.whole:
			crooked += c.way * CROOKED
	if before < falling.ends + SUMS and falling.t >= falling.ends + SUMS:
		if gone_down > 0:
			arena.hud.announce("%s WENT DOWN" % (["ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE"][gone_down - 1] if gone_down < 13 else str(gone_down)))
		pays_up()
	var deep: float = DROP + falling.deeper + (FURTHER if falling.t > SLIPS else 0.0)
	if falling.t < falling.ends:
		var sways := 1 + 0.07 * sin(falling.t * 2.6) * minf(falling.t, 1)
		arena.lean.to(c.way, deep * sways, 13.0, 3.3)
		return
	var u: float = (falling.t - falling.ends) / HEAVES # in heaves, with the drum turning
	var goes := smoothstep(0, 1, u) - sin(u * TAU * 4) * 0.035
	arena.lean.to(c.way * lerpf(deep, 0.0, goes) + crooked * goes, (c.way * lerpf(deep, 0.0, goes) + crooked * goes).length(), 6.0, 3.4)
	me.rattle(0.3)
	pulls(1.0 - 0.25 * sin(u * TAU * 4), 7.0)
	if u >= 1:
		falling = {}
		hush_motor()
		arena.play("brake_seats", me.position + Vector3.UP * 8)
		arena.lean.kick(-c.way, 5)
		arena.lean.eases()
		if homeward:
			go_home()

# Just when the player thinks the drop is over.
func slips_again(c: Dictionary) -> void:
	var me: CharacterBody3D = arena.player
	arena.lean.speed += c.way * 0.5
	arena.play("drum_slips", me.position + Vector3.UP * 9)
	arena.play("slab", null, 0.7)
	me.rattle(1.3)
	me.body.speed += me.basis.inverse() * c.way * 1.8 + Vector3.DOWN * 2.2
	me.neck.speed += Vector3(-1.4, 0, 1.6 * signf(c.way.dot(me.basis.x)))
	if arena.lean.grip != null:
		arena.play("effort")
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.slipping.has("hangs") and arena.is_ours(e) and randf() < 0.5:
			e.slipping.erase("hangs")
			arena.play("scream", e.position, e.throat)

# Whether that was in this very step.
func slipped(delta: float) -> bool:
	return not falling.is_empty() and falling.t >= SLIPS and falling.t - delta < SLIPS

# What the player is paid for enemies who went down waits until the player can look at the money.
func holds_back(points: int) -> bool:
	if not falling or falling.t >= falling.ends + SUMS:
		return false
	owed += points
	return true

func pays_up() -> void:
	var all := owed
	owed = 0
	if all > 0:
		arena.earn(all)
		arena.play("corner_tally", null, 0.92 + minf(gone_down, 10) * 0.023)

# --- Railings ---

func rail_at(at: Vector3) -> int:
	var here: Vector3 = at - get_parent().position
	var best := -1
	var least := 1.3
	for i in rails.size():
		var far := Vector2(rails[i].at.x - here.x, rails[i].at.z - here.z).length()
		if far < least:
			least = far
			best = i
	return best

# Whether you could go over the edge here.
func is_open(at: Vector3) -> bool:
	var i := rail_at(at)
	return i >= 0 and rails[i].gone

# A zombie, or something, has slid into the railing.
func rammed(at: Vector3, v: Vector3, kg: float) -> void:
	var i := rail_at(at)
	if i < 0 or rails[i].gone or arena.lean.far < MOST - 0.5 and kg < CRATE:
		return
	rails[i].heat += kg * maxf(v.dot(rails[i].out), 0)
	if rails[i].heat > BURSTS and not rails[i].due: # several at once are too much for one step
		rails[i].due = true
		arena.later.append([get_instance_id(), "burst", [i]])

func burst(i: int, told := false) -> void:
	var r := rails[i]
	if r.gone:
		return
	r.gone = true
	if arena.coop and not arena.quiet and not told:
		arena.coop.net.tell("rail", [number, i])
	r.shape.disabled = true
	arena.only_here(arena.breaks.crumble.bind(r.boxes, r.at + Vector3.UP * 0.6, r.out, get_parent().position.y))
	arena.play("rebar", get_parent().position + r.at, randf_range(0.8, 1.2), 2)
	for k: int in [i - 1, i + 1]: # and the next pieces of railing don't hold as well any more
		if k >= 0 and k < rails.size() and rails[k].out == r.out:
			rails[k].heat += BURSTS * 0.35
	out_of_hand(r)

# The player was holding on to the railing: the player's hand slides along to the post where the railing hung.
func out_of_hand(r: Dictionary) -> void:
	if arena.lean.grip == null:
		return
	var off: Vector3 = arena.lean.grip - get_parent().position - r.at
	if absf(off.dot(r.along)) < 1.01 and absf(off.dot(r.out)) < 0.4:
		arena.lean.slides_to(get_parent().position + r.at + r.along * signf(off.dot(r.along) + 0.01) + Vector3.UP)

# When a corner drops, all the corner's railing goes, in long pieces, and nothing is left between the player and the street: [when, which pieces].
func torn_by(c: Dictionary) -> Array:
	var sides := {}
	for i in rails.size():
		if not rails[i].gone and ((rails[i].at - c.at) * Vector3(1, 0, 1)).length() < TEARS:
			if rails[i].out not in sides:
				sides[rails[i].out] = []
			sides[rails[i].out].append(i)
	var all := []
	for side: Vector3 in sides:
		var half: int = ceili(sides[side].size() / 2.0)
		all.append([0.16 + all.size() * 0.13, sides[side].slice(0, half)])
		all.append([0.16 + all.size() * 0.13, sides[side].slice(half)])
	return all

func peel(which: Array) -> void:
	which = which.filter(func(i: int) -> bool: return not rails[i].gone)
	if not which:
		return
	var from := Vector3.ZERO
	for i: int in which:
		from += (rails[i].at + Vector3.UP * 0.6) / which.size()
	var boxes := []
	for i: int in which:
		var r := rails[i]
		r.gone = true
		r.shape.disabled = true
		for b: Array in r.boxes:
			boxes.append([Transform3D(b[0].basis, b[0].origin - from), b[1], b[2]])
			b[1] = Vector3.ZERO
			if b.size() > 3:
				b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), from))
		out_of_hand(r)
	var side: Dictionary = rails[which[0]]
	var body := RigidBody3D.new() # one long piece, that bends out and goes
	body.physics_interpolation_mode = Arena.GLIDES
	body.mass = 60
	body.collision_layer = 0
	body.collision_mask = 0
	body.angular_damp = 0.1
	body.position = from + side.out * 0.1
	body.linear_velocity = side.out * randf_range(2.5, 4.5) + Vector3.UP * randf_range(1.5, 3.0) + side.along * randf_range(-1, 1)
	body.angular_velocity = side.along * randf_range(1.2, 2.4) * signf(side.along.cross(Vector3.UP).dot(side.out)) * -1 + side.out * randf_range(-0.9, 0.9)
	Look.draw(body, boxes)
	get_parent().add_child(body)
	scrap.append(body)
	arena.play("rebar", get_parent().position + from, randf_range(0.6, 0.8), 5)
	for i: int in which:
		var sparks = arena.burst(get_parent().position + rails[i].at + Vector3.UP * 0.7, Color("ffd070"), 14, 0.045)
		sparks.shine = 3.5
		sparks.direction = side.out + Vector3.UP
		sparks.fastest = 11.0

# Bodies in a pile against the railing, and any zombie that has gone limp.
func press(delta: float) -> void:
	for r in rails:
		r.heat = maxf(r.heat - delta * 60, 0)
	if arena.lean.far < MOST - 1.0 or Engine.get_physics_frames() % 5:
		return
	for e: Node3D in arena.get_tree().get_nodes_in_group("bodies") + arena.get_tree().get_nodes_in_group("enemies"):
		if e.parts and e.position.y > get_parent().position.y - 1:
			var here: Vector3 = (e.parts[0].position - get_parent().position - middle).abs()
			if here.x > deck.size.x / 2 - 0.9 or here.z > deck.size.y / 2 - 0.9:
				rammed(e.parts[0].position, e.parts[0].linear_velocity + arena.lean.way * 1.6, kilos(e))

# --- What rolls and slides ---

func roll(delta: float) -> void:
	var lean = arena.lean
	if lean.far > lean.LOOSE:
		for b in pipes:
			if is_instance_valid(b):
				b.freeze = false
	for b in pipes:
		if not is_instance_valid(b) or b.freeze:
			continue
		var at: Vector3 = b.global_position
		if at.y < get_parent().position.y - LONG:
			b.queue_free()
			continue
		if Engine.get_physics_frames() % 20 == 0 and lean.far > lean.LOOSE:
			b.sleeping = false
		var fast: Vector3 = b.linear_velocity * Vector3(1, 0, 1)
		if fast.length() > 1.6 and at.y > get_parent().position.y - 0.5:
			var small: bool = b.has_meta("small")
			if randf() < delta * (2.0 if not small else 0.6):
				arena.play("impact", at, 0.5 if not small else 1.3, -8)
			if not small:
				trip(b, at, fast)
	if lean.far > lean.CRATES and let_go < LET_GO and Engine.get_physics_frames() % 9 == 0:
		if falling or lean.far > MOST - 1.5 and randf() < 0.15:
			break_loose()
	for l: Dictionary in loose.duplicate():
		shove_along(l, delta)
	for b: RigidBody3D in scrap.duplicate():
		if b.global_position.y < get_parent().position.y - LONG:
			scrap.erase(b)
			b.queue_free()

# The pipe takes the feet from under any zombie in the way.
func trip(b: RigidBody3D, at: Vector3, fast: Vector3) -> void:
	var along: Vector3 = b.global_basis.x
	for e: Node3D in arena.near(at, 1.9):
		if e.rising > 0 or e.parts or e.boss or e.slams or not arena.is_ours(e) or e.has_meta("tripped") and Engine.get_physics_frames() - e.get_meta("tripped") < 90:
			continue
		var off: Vector3 = (e.position - at) * Vector3(1, 0, 1)
		if absf(off.dot(along)) < 1.7 and absf(off.dot(along.cross(Vector3.UP).normalized())) < 0.5:
			e.set_meta("tripped", Engine.get_physics_frames())
			if fast.length() > 3.5 and falling and arena.lean.limp_zombies() < 8: # or the zombie could roll over the edge without the player having anything to do with the fall
				e.hurt(15)
				e.launch(fast, 2.5)
			else:
				e.stumble_on()
			arena.play("dead_hit", e.position)
	var me: CharacterBody3D = arena.player
	var off: Vector3 = (me.position - at) * Vector3(1, 0, 1)
	if fast.length() > 2.5 and absf(off.dot(along)) < 1.6 and off.length() < 1.7 and absf(off.dot(along.cross(Vector3.UP).normalized())) < 0.42 and me.is_on_floor() and not me.has_meta("tripped"):
		me.set_meta("tripped", true)
		get_tree().create_timer(1.5, false).timeout.connect(me.remove_meta.bind("tripped"))
		me.velocity *= 0.3
		me.body.speed += Vector3(0, -2.2, 0)
		me.neck.speed += Vector3(-1.8, 0, 0.8)
		arena.play("stumble", null)

# The highest pile comes loose.
func break_loose() -> void:
	if arena.coop and not arena.coop.leads():
		return
	var best := Vector2i.MAX
	var most := -INF
	var here: Vector3 = arena.player.position - get_parent().position
	for c: Vector2i in arena.map:
		if arena.map[c] == "c":
			var off: Vector3 = (arena.cell_center(c.x, c.y) - here) * Vector3(1, 0, 1)
			if off.dot(arena.lean.way) < 0 and absf(off.dot(arena.lean.way.cross(Vector3.UP))) < 2.6: # past you, but never down on you from behind
				continue
			var high: float = -arena.cell_center(c.x, c.y).dot(arena.lean.way) + randf() * 6
			if high > most:
				most = high
				best = c
	if best == Vector2i.MAX:
		return
	if arena.coop:
		arena.coop.net.tell("loosens", [number, best])
	set_loose(best)

# The pile was solid, and now the pile is half a ton of sliding steel.
func set_loose(best: Vector2i) -> void:
	if arena.map.get(best) != "c":
		return
	let_go += 1
	arena.holes.clears(best)
	arena.map[best] = "."
	arena.grid.set_point_solid(best, false)
	var at: Vector3 = arena.cell_center(best.x, best.y)
	for shape: CollisionShape3D in arena.level.get_node("solid%d" % Arena.WORLD).get_children():
		if shape.position.is_equal_approx(at + Vector3.UP * Arena.CRATE_H / 2):
			shape.disabled = true
	var crates: Dictionary = arena.level.get_meta("crates")
	var boxes := []
	for b: Array in crates.get(best, []):
		boxes.append([Transform3D(b[0].basis, b[0].origin - at - Vector3.UP * 0.6), b[1], b[2]])
		b[1] = Vector3.ZERO
		if b.size() > 3:
			b[3].set_instance_transform(b[4], Transform3D(Basis.from_scale(Vector3.ZERO), at))
	crates[best] = []
	trim += (at - middle) * Vector3(1, 0, 1) * PILE # from now on the pile counts where the pile is
	var body := RigidBody3D.new()
	body.physics_interpolation_mode = Arena.GLIDES
	body.mass = CRATE
	body.collision_layer = Arena.WORLD
	body.collision_mask = Arena.SOLID | Arena.BODY
	body.position = at + Vector3.UP * 0.63
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.06
	body.add_child(Arena.box_shape(Vector3(1.9, 1.16, 1.9)))
	Look.draw(body, boxes)
	get_parent().add_child(body)
	body.linear_velocity = arena.lean.way * 1.5
	arena.breaks.let_fall(AABB(get_parent().position + at - Vector3(1, 0, 1), Vector3(2, 1.2, 2)), arena.lean.way)
	arena.play("topple", get_parent().position + at, 0.8)
	loose.append({body = body, boxes = boxes, met = [], still = 0.0})

func shove_along(l: Dictionary, delta: float) -> void:
	var body: RigidBody3D = l.body
	var at := body.global_position
	var v := body.linear_velocity * Vector3(1, 0, 1)
	body.sleeping = false
	if at.y < get_parent().position.y - LONG:
		body.queue_free()
		loose.erase(l)
		return
	if at.y < get_parent().position.y - 1:
		body.collision_layer = 0
		return
	rammed(at, v * 1.4, CRATE * 1.5)
	if v.length() > 2:
		if Engine.get_physics_frames() % 24 == 0:
			arena.play("scrape", at, 0.8)
		if Engine.get_physics_frames() % 3 == 0:
			var grit = arena.burst(at + Vector3.DOWN * 0.55 - v.normalized() * 0.8, Color("ffb050"), 5, 0.035)
			grit.shine = 2.5
			grit.direction = Vector3.UP * 0.6 - v.normalized()
		for e: Node3D in arena.near(at + v.normalized() * 0.5 + Vector3.DOWN * 0.6, 1.6):
			if e in l.met or e.rising > 0 or not arena.is_ours(e):
				continue
			l.met.append(e)
			arena.play("collision", e.position)
			e.hurt(70 if falling else 25)
			if e.health > 0 and not e.boss and not e.slams:
				e.stagger(v, v.length())
				if e.slipping:
					e.slipping.v = v * 1.2
		var me: CharacterBody3D = arena.player
		var off := (me.position - at) * Vector3(1, 0, 1)
		if off.length() < 1.75 and off.dot(v) > 0 and me not in l.met and absf(me.position.y - at.y + 0.6) < 1.2 and me.dodged > me.DODGE.safe:
			l.met.append(me)
			me.hurt(18, at)
			me.velocity += v * 0.6 + off.normalized() * 3 # the player is still holding on, though: a handhold is for holding on
			arena.play("collision")
	l.still = l.still + delta if v.length() < 0.5 else 0.0
	if l.still > 0.6: # the pile is stuck, or lies level again, and falls to pieces
		loose.erase(l)
		var where := body.transform
		var boxes: Array = l.boxes.map(func(b: Array) -> Array: return [where * b[0], b[1], b[2]])
		arena.only_here(arena.breaks.crumble.bind(boxes, body.position, arena.lean.way, get_parent().position.y))
		arena.play("splinter", at, 0.7)
		body.queue_free()

# A sliding pile weighs half a ton, and presses zombies right through the invisible fence at the edge. Without the player's doing no zombie goes over.
func keeps_in(e: Node3D) -> void:
	var floor_at: Vector3 = get_parent().position
	var inside := deck.grow(-0.35)
	var at := Vector2(e.position.x - floor_at.x, e.position.z - floor_at.z)
	if not inside.has_point(at) and absf(e.position.y - floor_at.y) < 0.6:
		at = at.clamp(inside.position, inside.end - Vector2.ONE * 0.01)
		e.position = Vector3(at.x + floor_at.x, floor_at.y + 0.02, at.y + floor_at.z)

# --- How the zombies get to the player ---

# Out here no zombie comes up out of the earth. Zombies that were on the crane come down the chains, hand over hand, and the crane drops a zombie on the player
# now and then. The rest hung under the floor when the floor was torn off, and climb up through the hatches (the hatches are the graves of this floor).
# A missing chain is one way less, and any zombie on the chain goes too. Only for zombies that this player's machine moves.
# A tide comes down on one side, so the floor leans to the tide's side, and the player knows which chain to shoot.
func let_in(e: Node3D) -> void:
	if mood not in ["goes", "hangs"] or e.kind not in DOWN or e.crawling:
		return
	var luck := randf()
	var side: Vector3 = arena.rush.side if arena.rush.mood == "tide" else Vector3.ZERO
	if luck < ROADS.arm and not falling:
		let_fall(e)
	elif luck < ROADS.arm + ROADS.chain:
		var all := range(4).filter(func(k: int) -> bool: return chains[k].state == "holds")
		all += all.filter(func(k: int) -> bool: return not chains[k].yours) # most zombies take the chains the player can't shoot away
		if side and all.any(func(k: int) -> bool: return chains[k].way.dot(side) > 0.3):
			all = all.filter(func(k: int) -> bool: return chains[k].way.dot(side) > 0.3)
		if all:
			comes_down(e, all.pick_random())

func let_fall(e: Node3D) -> void:
	var me: Vector3 = arena.player.position
	var good: Array = arena.map.keys().filter(func(c: Vector2i) -> bool:
		var off: float = ((arena.cell_center(c.x, c.y) - me) * Vector3(1, 0, 1)).length()
		return arena.map[c] == "." and off > 5 and off < 13 and (arena.rush.mood != "tide" or arena.rush.is_ahead(arena.cell_center(c.x, c.y), 1.2, me)))
	if not good:
		return
	var c: Vector2i = good.pick_random()
	e.rising = 0
	e.ground = get_parent().position.y
	e.position = arena.cell_center(c.x, c.y) + Vector3.UP * e.ground - arena.lean.down * FROM
	arena.sounds.passing("scream", e, e.position, e.throat)
	e.limp()
	e.shove(arena.lean.down * 13)
	dropped.append(e)

# 80 kilos from that high up.
func land_zombies() -> void:
	for e: Variant in dropped.duplicate():
		if not is_instance_valid(e) or not e.parts:
			dropped.erase(e)
			continue
		var at: Vector3 = e.parts[0].position
		if at.y > get_parent().position.y + 1.1:
			continue
		dropped.erase(e)
		if at.y < get_parent().position.y - 0.5:
			continue
		arena.play("crater" if "crater" in arena.Sfx.all else "slab", at, 1.2, 2)
		var near := clampf(1.2 - at.distance_to(arena.player.position) / 14, 0, 1)
		arena.player.rattle(near)
		arena.mark(at, Vector3.UP, 1.2, Color("6e0606"), 1.0)
		var dust = arena.burst(at, Color("7a7264"), 26, 0.1)
		dust.direction = Vector3.UP
		dust.spread = 75
		dust.fastest = 6.0

func comes_down(e: Node3D, k: int) -> void:
	e.rope = {k = k, s = randf_range(0.5, 3.0), stops = randf_range(4, 9)}
	e.vaults = chains[k].way # what falls off here falls a long way
	e.rising = e.RISE
	e.ground = get_parent().position.y
	climbs_down(e, 0.0)

# Head first along the chain, like a cat down a tree. Every so often one stops and looks at you.
func climbs_down(e: Node3D, delta: float) -> void:
	var c := chains[e.rope.k]
	if c.state == "gone": # the zombie goes with the chain
		shaken_off(e)
		return
	var long: float = c.line.length()
	e.rope.stops -= delta
	var fast: float = DOWN[e.kind] * (0.0 if c.state == "groans" or e.rope.stops < 0 else 1.0)
	if e.rope.stops < -0.7:
		e.rope.stops = randf_range(4, 9)
	e.rope.s += fast * delta
	var along: Vector3 = -c.line.normalized()
	var up := along.cross(Vector3.UP).cross(along).normalized()
	e.position = get_parent().position + c.at + c.line * (1 - e.rope.s / long) + up * 0.12
	e.rotation = Vector3(0, atan2(-along.x, -along.z), 0)
	e.body.basis = Basis(Vector3.RIGHT, along.y * 0.95) * Basis.from_scale(Vector3.ONE * e.size)
	e.stride += fast * delta * 1.9
	e.close = true
	arena.lean.paws(e, delta)
	if fast == 0.0:
		e.turn(1, 0.5, sin(e.clock * 9) * 0.3, e.tilt, 0.3)
	if delta > 0 and int(e.rope.s / 2.2) != int((e.rope.s - fast * delta) / 2.2):
		arena.play("knuckle", e.position, 0.8, -4)
	c.jig = maxf(c.jig, 0.25)
	if e.rope.s > long - 1.7: # the zombie jumps the last bit
		off_rope(e)
		e.position = get_parent().position + c.at * Vector3(1, 0, 1) - c.way * 1.5 + Vector3.UP * 0.6
		e.velocity = -c.way * 4.0
		e.reeling = 0.35
		e.push = -c.way * 4.0
		arena.play("thud", e.position)

func off_rope(e: Node3D) -> void:
	e.rope = {}
	e.vaults = Vector3.ZERO
	e.rising = 0.0
	e.spots.fill(Vector3.INF)
	arena.lean.let_be(e)

func shaken_off(e: Node3D) -> void:
	var c := chains[e.rope.k]
	off_rope(e)
	arena.play("scream", e.position, e.throat)
	e.limp()
	e.thrown = true
	e.shove(arena.lean.down * 3 + c.way * randf_range(1, 6) + Vector3(randfn(0, 1.5), randf_range(0, 3), randfn(0, 1.5)))

# --- For your hand ---

# The nearest thing to hold on to, as far as this from you.
func nearest_grip(from: Vector3, reach: float) -> Variant:
	var here: Vector3 = from - get_parent().position
	var best: Variant = null
	var least := reach
	for p in posts:
		var far := Vector2(p.x - here.x, p.z - here.z).length()
		if far < least:
			least = far
			best = p
	for r in rails:
		var off: Vector3 = (here - r.at) * Vector3(1, 0, 1)
		if absf(off.x) > 3 or absf(off.z) > 3:
			continue
		var along := clampf(off.dot(r.along), -1, 1)
		if r.gone: # the posts still stand
			along = -1.0 if along < 0 else 1.0
		var p: Vector3 = r.at + r.along * along + Vector3.UP * (1.1 if not r.gone else 1.0)
		var far := Vector2(p.x - here.x, p.z - here.z).length()
		if far < least - 0.25: # rather a post
			least = far
			best = p
	return best + get_parent().position if best != null else null

# Which way a hand can slide from that handhold: down a post, or along a railing.
func slides_along(at: Vector3) -> Vector3:
	var here: Vector3 = at - get_parent().position
	if posts.any(func(p: Vector3) -> bool: return p.distance_to(here) < 0.05):
		return Vector3.DOWN
	for r in rails:
		if not r.gone and (here - r.at).length() < 1.6:
			return r.along
	return Vector3.DOWN

# What the tag says when the player stands by one of the player's chains, and there's nothing for F (grabs.gd).
func prompt() -> String:
	if mood != "hangs" or falling or arena.hud.learnt("chain") > 2:
		return ""
	for c in chains:
		if c.yours and c.state == "holds" and arena.player.position.distance_to(get_parent().position + c.at) < 4.5:
			return "Shoot this chain and the whole corner drops. Hold on to something"
	return ""

# Until the player has tried a chain, an arrow to the nearest of the player's chains: [where, what the arrow says, how near the player has to be not to need the arrow].
func next_place() -> Variant:
	if mood != "hangs" or falling or chains.any(func(c: Dictionary) -> bool: return c.state in ["gone", "groans"]) or arena.wave != Floors.HOIST:
		return null
	var best: Variant = null
	for c in chains:
		var at: Vector3 = get_parent().position + c.at + Vector3.UP * 1.6
		if c.yours and c.state == "holds" and (best == null or at.distance_to(arena.player.position) < best[0].distance_to(arena.player.position)):
			best = [at, "YOUR CHAIN", 6.0]
	return best

# A zombie has fallen off the floor. Zombies that go in a drop are counted, and announced all at once.
func goes_down() -> void:
	if falling:
		gone_down += 1

# --- Friends ---

# The leading player's machine says how the floor leans and when a chain goes. The rest happens on every machine alone.
func hear(what: String, v: Array) -> void:
	var fits := func(kinds: Array) -> bool: return arena.Coop.fits(v, kinds)
	var was_quiet: bool = arena.quiet
	arena.quiet = true
	match what:
		"lean":
			if fits.call([TYPE_INT, TYPE_VECTOR3]):
				told = (v[1] * Vector3(1, 0, 1)).limit_length(MOST + CROOKED * 2 + 4)
		"chain":
			if fits.call([TYPE_INT, TYPE_INT, TYPE_FLOAT]) and v[1] in range(4) and chains[v[1]].yours:
				strain(v[1], clampf(v[2], 0, 1), get_parent().position + chains[v[1]].at + chains[v[1]].line.normalized() * 2)
		"chain_goes":
			if fits.call([TYPE_INT, TYPE_INT]) and v[1] in range(4) and chains[v[1]].yours:
				gives(v[1])
		"rail":
			if fits.call([TYPE_INT, TYPE_INT]) and v[1] in range(rails.size()):
				burst(v[1])
		"loosens":
			if fits.call([TYPE_INT, TYPE_VECTOR2I]):
				set_loose(v[1])
		"crane_home":
			home()
	arena.quiet = was_quiet

const MOODS := ["rests", "goes", "hangs", "comes", "lands", "down"]

# For a friend who joins later.
func about() -> Array:
	return [MOODS.find(mood), float(t), chains.map(func(c: Dictionary) -> float: return float(c.left) if c.state == "holds" else -1.0), falling.get("k", -1), float(falling.get("t", 0.0)), crooked, torn(), told, float(from_out), homeward]

func catch_up(v: Array) -> void:
	if v.size() != 10 or not arena.Coop.fits([v[0], v[1], v[3], v[4], v[5], v[7], v[8], v[9]], [TYPE_INT, TYPE_FLOAT, TYPE_INT, TYPE_FLOAT, TYPE_VECTOR3, TYPE_VECTOR3, TYPE_FLOAT, TYPE_BOOL]) or v[2] is not Array or v[2].size() != 4 or v[6] is not Array:
		return
	var was_quiet: bool = arena.quiet
	arena.quiet = true
	mood = MOODS[clampi(v[0], 0, MOODS.size() - 1)]
	t = v[1]
	if mood in ["lands", "down"]: # the floor is there already, so the floor comes down in this very step
		mood = "comes"
		t = TIMES.back + TIMES.down
	if mood == "hangs":
		out = 1
		up = 1
	elif mood == "comes": # the floor is on the way home, and the player too
		from_out = clampf(v[8], 0, 1)
		out = from_out
		up = 1
	homeward = v[9]
	for k in 4:
		var left: Variant = v[2][k]
		if left is not float or not chains[k].yours:
			continue
		chains[k].left = clampf(left, 0, 1)
		if left < 0:
			chains[k].state = "gone"
			chains[k].body.collision_layer = 0
			breaks_off(chains[k])
	if v[3] in range(4) and chains[v[3]].state == "gone":
		falling = {k = v[3], t = v[4], ends = HANGS, tears = [], whole = false, deeper = 0.0}
	crooked = v[5].limit_length(CROOKED * 2)
	for i: Variant in v[6].slice(0, rails.size()):
		if i is int and i in range(rails.size()):
			burst(i)
	told = v[7].limit_length(MOST * 2)
	arena.quiet = was_quiet

# --- What you see ---

func _process(delta: float) -> void:
	if not arena.get_tree().paused:
		place(delta)

func place(delta: float) -> void:
	var on_crane: bool = arena.level == get_parent()
	out_there.global_transform = arena.lean.laid if on_crane else Transform3D()
	if keeps() and (on_crane or arena.next == get_parent() and get_parent().position.y < Arena.floor_y(number) + 0.01):
		if not is_instance_valid(mast):
			mast = Mast.of(arena, number)
		mast.lets_go()
		if on_crane:
			came = 1.0
			mast.up = 1.0 # you may have been put here
			mast.before = null
			mast.aside = 0.0
			mast.hook = hook_at()
			rigging.position = Vector3.ZERO
		else: # the arm turns over the floor and lets the hook down. The hook never moves without the cable
			came = move_toward(came, 1.0, delta / 6.0 * float(mast.up >= 1))
			mast.hook = middle + Vector3.UP * (Arena.floor_y(number) + HOOK + (mast.high - Mast.IDLE - Mast.BLOCK) * (1 - smoothstep(0.62, 1.0, came)))
			rigging.position = mast.ring() - middle - Vector3.UP * (Arena.floor_y(number) + HOOK) if came < 1 else Vector3.ZERO
	rigging.visible = mood != "down" and came > 0
	if keeps():
		lamp.visible = came > 0
		wire.visible = came > 0
	bed.visible = up > 0.08
	if keeps():
		swing_lamp(delta)
	awake = move_toward(awake, float(mood == "hangs" and not is_home()), delta / 0.9) # orange says: shoot here. So the two chains only light up once a hit counts (the user)
	for c in chains:
		if c.state == "gone" and (keeps() or not c.node.visible):
			continue
		var shakes: float = c.jig
		if shakes > 0 or arena.lean.far > 3:
			var much := 0.004 + 0.012 * shakes
			c.node.rotation = Basis.looking_at(-c.line, Vector3.UP).get_euler() + Vector3(sin(Time.get_ticks_msec() * 0.031) * much, sin(Time.get_ticks_msec() * 0.027 + 1) * much, 0)
		if c.yours:
			if (awake > 0) != c.get("hot", false):
				c.hot = awake > 0
				for m in c.node.get_children():
					if m is GeometryInstance3D:
						m.material_override = c.heat if c.hot else Look.paint("6f767a", 0.8)
			c.shine.light_color = Color(arena.Floors.theme(arena.tower_seed, number).lamp).lerp(Color("ff8a30"), awake)
			c.heat.emission_energy_multiplier = (0.5 + (1 - c.left) * 0.45 + shakes * 0.3) * awake + 2.2 * sin(PI * awake)
			c.heat.emission = Look.HOT.lerp(Color("ff9a30"), clampf((1 - c.left) * 0.7, 0, 1))
	if keeps() and not links.asleep and links.has_loose():
		links.show_at(Engine.get_physics_interpolation_fraction())
	for s in tarps:
		if s.node.is_inside_tree(): # the tarpaulin comes into the world bit by bit
			flap(s, delta)

# Where the hook hangs, in the city, while the player is on this floor.
func hook_at() -> Vector3:
	return middle + arena.lean.gone_was.lerp(arena.lean.gone, Engine.get_physics_interpolation_fraction()) * arena.lean.shows + Vector3.UP * (HOOK + get_parent().position.y)

# The lamp hangs straight down, whatever the floor does, and swings slowly.
func swing_lamp(delta: float) -> void:
	var down: Vector3 = arena.lean.down if arena.level == get_parent() else Vector3.DOWN
	hang_speed += ((down - hangs) * 1.5 - hang_speed * 0.22) * delta
	hangs = (hangs + hang_speed * delta).normalized()
	var from := middle + rigging.position + Vector3.UP * (HOOK - 0.3)
	var long := HOOK - 6.2
	lamp.position = from + hangs * long
	var tilt := Basis(Quaternion(Vector3.DOWN, hangs))
	lamp.basis = tilt
	wire.transform = Transform3D(tilt.scaled_local(Vector3(1, long - 0.7, 1)), from + hangs * (long - 0.7) / 2)

# A sheet in five strips, each hanging from the strip above, in the wind and in whatever way is down.
func flap(s: Dictionary, delta: float) -> void:
	var down: Vector3 = s.node.global_basis.inverse() * (arena.lean.down if arena.level == get_parent() else Vector3.DOWN)
	var hanging := atan2(down.z, -down.y)
	var wind: float = arena.city.now.get("wind", 0.3)
	var at := Vector3.ZERO
	var now := Time.get_ticks_msec() / 1000.0
	for row in 5:
		var to: float = hanging + (sin(now * 2.3 + row * 0.9 + s.cell.x) * 0.16 + 0.12) * (0.4 + wind) * (0.4 + row * 0.25)
		s.speed[row] += ((to - s.bend[row]) * 26 - s.speed[row] * 2.6) * delta
		s.bend[row] += s.speed[row] * delta
		var strip := Vector3(0, -cos(s.bend[row]), sin(s.bend[row]))
		var middle_of := at + strip * SHEET / 2
		s.mesh.set_instance_transform(row, Transform3D(Basis(Vector3.RIGHT, -s.bend[row]).scaled_local(Vector3(3.7, SHEET + 0.02, 0.05 + row % 2 * 0.006)), middle_of))
		at += strip * SHEET

# --- The end of a chain that has snapped (links.gd) ---

# The end of the chain flies up, comes back, and lies on the floor in loops for the rest of the fight.
func breaks_off(c: Dictionary) -> void:
	c.node.hide()
	var loose := links.add(chains.find(c), c.yours, c.line, false)
	for i in loose.links + 1:
		links.speed[loose.first + i] = (c.line.normalized() * 11 + Vector3(randfn(0, 3), randfn(0, 1), randfn(0, 3))) * pow(float(i) / loose.links, 1.5)

func swings() -> void:
	if not links.has_loose():
		return
	var down: Vector3 = arena.lean.down
	var floor_at: Vector3 = get_parent().position
	if links.asleep:
		if down.angle_to(links.slept) < Links.TILT and (Engine.get_physics_frames() % 10 or not links.is_met(arena.player.position - floor_at)):
			return
		links.wakes()
	if arena.lean.speed.length() > 0.05: # the floor pulls the chains along
		links.alone = minf(links.alone, 1.0)
	links.step(down * Links.FALL, 0.5, Vector3.ZERO, Basis.IDENTITY, floor_at)
	links.clank(floor_at)
	if links.still > Links.RESTS:
		links.sleeps(down)

# A shot of the player goes past or into a chain that hangs there loose.
func rattles(to: Vector3, damage: float) -> void:
	if not keeps() or not links.has_loose():
		return
	var floor_at: Vector3 = get_parent().position
	if links.hit(arena.player.camera.global_position - floor_at, to - floor_at, clampf(damage / 12.0, 3, 12)):
		arena.play("loose_ping", links.rang + floor_at, randf_range(0.82, 1.13))
