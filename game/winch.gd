extends Node3D
# What hangs on the crane once the crane's floor is back on the tower (crane.gd, mast.gd): the block with the hook, four chains with the shackles, and the
# work lamp. A short scene that every friend's machine works out alone, from the moment the floor lands:
#   the shackles burst open at the corners, one after the other, and the chains fall slack
#   the drum pulls up block and chains, slowly at first. The cable is always tight between the arm and the block
#   the arm turns and carries the load away from the tower, and the load lags behind and swings out
#   beside the tower the drum lets the load down a little, so a player on the crane's floor sees the ends hang there as well
#   the load swings to rest, and from then on nothing is worked out any more. The load only hangs there, until the crane goes
# Everything is measured in the city's metres, like the crane, sixty times a second, and shown in between.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/crane_look.gd")
const Mast := preload("res://game/mast.gd")
const STEP := 1.0 / 60
const PIECES := 26 # straight pieces of a chain
const FALL := 14.0 # m/s²
const OPENS := [0.2, 0.5, 0.72, 1.05] # seconds until each shackle bursts open
const WINDS := 1.3 # and until the drum turns
const HAULS := [0.7, 4.4, 2.4] # metres a second: while the chains are slack, later, and down again
const DOWN := 9.0 # metres that the load comes down again beside the tower
const EASES := 4.0 # metres before the top at which the arm begins to turn
const CLEARS := 5.0 # metres between the floor and the ends of the chains: over the lamp posts
const FOOT := 0.85 # how high over the floor the chains are held
const LAMP := 14.5 # how far under the hook the work lamp hangs
const HEAVY := 1.6 # what the chains weigh, in blocks
const CALM := 0.08 # metres a second
const PATIENCE := 16.0 # seconds after the turn, at most

class Chain:
	var k := 0
	var yours := false
	var at := PackedVector3Array() # where the pieces meet, from the hook down
	var was := PackedVector3Array() # a step ago
	var speed := PackedVector3Array()
	var piece := 1.0 # metres
	var links := 0
	var side := Vector3.RIGHT # across the chain, so the links never turn over
	var out := Vector3.ZERO # which corner of the ring
	var opens := 0.0
	var free := false
	var spread := 0.0 # 0-1, from the middle of the ring to the ring's corner
	var mesh: MultiMeshInstance3D
	var shackle: Node3D # or null, if the chain broke in the fight

var arena: Node3D
var mast: Mast
var floor_of: Variant # the crane's floor, as long as the floor is there
var steps := 0
var t := 0.0
var still := false # nothing moves any more, and nothing is worked out
var cleared := false # the chains are clear of where the next floor comes down
var silent := false # hurrying after friends who are further on
var chains: Array[Chain] = []
var hook := Vector3.ZERO # the ring
var hook_was := Vector3.ZERO
var hook_speed := Vector3.ZERO
var from_way := 0.0 # where the arm looked when the floor landed
var angle := 0.0 # how far the arm has turned since then
var angle_was := 0.0
var turning := -1.0 # seconds, once the arm turns
var long := 0.0 # from the arm to the ring
var most := 0.0
var hauls := 0.0 # metres a second
var bob := Vector3.ZERO # the lamp
var bob_was := Vector3.ZERO
var bob_speed := Vector3.ZERO
var ground := 0.0 # how high the crane's floor is
var deck := Rect2()
var posts := PackedVector3Array() # what stands on that floor, and in y how high
var high := {} # cell: how high the crate or the wall there is
var next := Rect2() # the floor that comes down there
var carrier := Node3D.new() # the block
var lamp := Node3D.new()
var light := OmniLight3D.new()
var wire: MeshInstance3D
var rng := RandomNumberGenerator.new() # the same for all friends

# How long the crane's chains are on a floor.
static func longest(tower: int, n: int) -> float:
	var half := Vector2(Floors.area(tower, n).grow(-1).size) * Arena.CELL / 2 - Vector2.ONE * 0.6
	return Vector3(half.x, Mast.HOOK - FOOT, half.y).length()

func setup(crane: Node3D) -> void:
	name = "winch"
	floor_of = crane
	ground = Arena.floor_y(mast.number)
	rng.seed = hash("%d/%d/winch" % [arena.tower_seed, mast.number])
	hook = mast.ring()
	from_way = mast.turned
	most = mast.arm.position.y - hook.y
	long = most
	Look.draw(carrier, Look.hook())
	Look.draw(lamp, Look.lamp(), false)
	wire = Arena.mesh_box(Vector3(0.05, 1, 0.05), Look.paint(Look.DARK, 0.5))
	light.light_color = Color("fff0c8")
	light.light_energy = 3.2
	light.omni_range = 15.0
	light.position.y = -0.6
	lamp.add_child(light)
	for n: Node3D in [carrier, lamp, wire]:
		add_child(n)
	bob = hook + Vector3.DOWN * LAMP
	if crane:
		takes_over(crane)
	else:
		put_at_rest()
	hook_was = hook
	bob_was = bob
	for c in chains:
		c.was = c.at.duplicate()
	show_at(1.0)
	if not crane:
		rests()

# --- What the winch gets from the crane's floor ---

func takes_over(crane: Node3D) -> void:
	deck = crane.deck
	for at: Vector3 in crane.posts:
		posts.append(Vector3(at.x, ground + 3.8, at.z))
	for s: Dictionary in crane.tarps: # a sheet between two posts
		for k in 5:
			posts.append(s.node.transform * Vector3(k - 2, 0, 0) * Vector3(1, 0, 1) + Vector3.UP * (ground + 3.5))
	for cell: Vector2i in arena.map:
		if arena.map[cell] in ["c", "#"]:
			high[cell] = Arena.CRATE_H if arena.map[cell] == "c" else Arena.WALL_H
	var opens := OPENS.duplicate()
	for i in range(3, 0, -1):
		var j := rng.randi() % (i + 1)
		var was: float = opens[i]
		opens[i] = opens[j]
		opens[j] = was
	for n: Node3D in crane.rigging.get_children():
		if n.is_in_group("hangs"): # cloth on the hook goes along
			n.remove_from_group("hangs")
			var there := n.transform.translated(-crane.middle - Vector3.UP * Mast.HOOK)
			n.reparent(carrier, false)
			n.transform = there
	var up := Vector3.UP * ground
	for k in 4:
		var held: Dictionary = crane.chains[k]
		var broken: Array = crane.whips.filter(func(w: Dictionary) -> bool: return w.k == k)
		var c := add_chain(k, held.yours, held.line, broken.is_empty())
		if broken:
			c.free = true
			var points: Array = broken[0].points
			c.piece = broken[0].long * (points.size() - 1) / PIECES
			for i in PIECES + 1:
				var u := i * (points.size() - 1.0) / PIECES
				var j := mini(int(u), points.size() - 2)
				c.at[i] = points[j].lerp(points[j + 1], u - j) + up
		else:
			c.opens = opens[k]
			for i in PIECES + 1:
				c.at[i] = hook - held.line * i / PIECES

# line: from the foot of the chain to the ring.
func add_chain(k: int, yours: bool, line: Vector3, whole: bool) -> Chain:
	var c := Chain.new()
	c.k = k
	c.yours = yours
	c.piece = line.length() / PIECES
	c.links = int(line.length() * (1.0 if whole else 0.92) / Look.LINK)
	c.out = -(line * Vector3(1, 0, 1)).normalized()
	c.side = c.out.cross(Vector3.UP)
	c.at.resize(PIECES + 1)
	c.speed.resize(PIECES + 1)
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_colors = true # like every other block, or the engine would compile one more shader in the middle of the scene
	copies.mesh = Look.link_mesh(yours)
	copies.instance_count = c.links
	for i in c.links:
		copies.set_instance_color(i, Color.WHITE)
	c.mesh = MultiMeshInstance3D.new()
	c.mesh.multimesh = copies
	c.mesh.material_override = Arena.glow(Look.HOT, 0.4) if yours else Look.paint("6f767a", 0.8)
	c.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	c.mesh.visible = not whole or not floor_of
	add_child(c.mesh)
	if whole:
		c.shackle = Node3D.new()
		Look.draw(c.shackle, Look.shackle())
		c.shackle.visible = c.mesh.visible
		add_child(c.shackle)
	chains.append(c)
	return c

# As the load hangs at the end, for a player who hasn't seen how the load came there.
func put_at_rest() -> void:
	var half := Vector2(Floors.area(arena.tower_seed, mast.number).grow(-1).size) * Arena.CELL / 2 - Vector2.ONE * 0.6
	var dice := RandomNumberGenerator.new()
	dice.seed = hash("%d/%d/crane" % [arena.tower_seed, mast.number])
	var first := dice.randi() % 2 # as in setup of crane.gd
	from_way = mast.way
	angle = mast.turn
	angle_was = angle
	long = Mast.SHORT + Mast.BLOCK + DOWN
	hook = trolley(angle) + Vector3.DOWN * long
	bob = hook + Vector3.DOWN * LAMP
	light.omni_range = 9.0
	for k in 4:
		var way := Vector3([-1, 1, 1, -1][k], 0, [-1, -1, 1, 1][k])
		var c := add_chain(k, k % 2 == first, Vector3.UP * (Mast.HOOK - FOOT) - way * Vector3(half.x, 0, half.y), true)
		c.free = true
		c.spread = 1.0
		for i in PIECES + 1:
			c.at[i] = corner_of(c, Basis(Vector3.UP, angle)) + Vector3.DOWN * c.piece * i
	cleared = true

# Where the cable comes from the arm, when the arm has turned that far.
func trolley(turned: float) -> Vector3:
	return mast.arm.position + Vector3(0, 0, -mast.reach).rotated(Vector3.UP, from_way + turned)

func corner_of(c: Chain, block: Basis) -> Vector3:
	return hook + block * c.out * 0.92 * c.spread

# How the block hangs: along the cable, and turned with the arm.
func tilt(from: Vector3, ring: Vector3, turned: float) -> Basis:
	return Basis(Quaternion(Vector3.DOWN, (ring - from).normalized())) * Basis(Vector3.UP, turned)

func is_clear() -> bool:
	return cleared

# The floor's next floor comes at once, because friends are further on: the rest of the way in one step.
func hurries() -> void:
	silent = true
	for i in 60 * 40:
		if cleared or still:
			break
		step()
	silent = false

# --- Every step ---

func _physics_process(_delta: float) -> void:
	if not still and not arena.get_tree().paused:
		step()

func step() -> void:
	steps += 1
	t = steps * STEP
	hook_was = hook
	angle_was = angle
	bob_was = bob
	for c in chains:
		if not c.free and t >= c.opens:
			bursts_open(c)
	winds()
	turns()
	var over := turning - lasts() # seconds since the arm stood still
	var loss := 0.45 if over < 0 else minf(0.45 + over * 0.28, 1.25)
	var wind := Vector3(0.894, 0, 0.447) * (sin(t * 0.9) + 0.5 * sin(t * 2.3)) * 0.35 * (1.0 - smoothstep(0, 5, over))
	var from := trolley(angle)
	var carried := (from - trolley(angle_was)) / STEP # what swings loses speed, and what the arm carries along doesn't
	var pull := Vector3.ZERO # the chains drag the block along
	for c in chains:
		if c.free and c.at[0].distance_to(c.at[1]) > c.piece * 0.97:
			pull += c.at[0].direction_to(c.at[1]) / chains.size()
	var to := hook + (hook_speed.lerp(carried, loss * STEP) + (Vector3.DOWN * FALL + pull * FALL * HEAVY + wind) * STEP) * STEP
	hook = from + from.direction_to(to) * long
	hook_speed = (hook - hook_was) / STEP
	var block := tilt(from, hook, angle)
	var people := PackedVector3Array()
	for who: Node3D in [arena.player] + (arena.coop.mates.values() if arena.coop else []):
		people.append(who.global_position)
	if steps % 30 == 1: # the player may still choose another
		next = Rect2(Floors.area(arena.tower_seed, mast.number + 1).grow(-1))
		next = Rect2(next.position * Arena.CELL, next.size * Arena.CELL)
	for c in chains:
		c.was = c.at.duplicate()
		if c.free:
			c.spread = minf(c.spread + STEP * 1.6, 1.0)
			falls(c, block, loss, carried, wind, people)
	to = bob + (bob_speed.lerp(carried, loss * STEP) + (Vector3.DOWN * FALL + wind) * STEP) * STEP
	bob = hook + hook.direction_to(to) * LAMP
	bob_speed = (bob - bob_was) / STEP
	keeps_apart()
	if not cleared and turning > 0 and next.has_area():
		cleared = [next.grow(1.5), deck.grow(1.0)].all(func(room: Rect2) -> bool:
			return chains.all(func(c: Chain) -> bool: return not room.has_point(Vector2(c.at[-1].x, c.at[-1].z)) and not room.has_point(Vector2(c.at[0].x, c.at[0].z))))
	if over > 3 and (over > PATIENCE or long == Mast.SHORT + Mast.BLOCK + DOWN and calm()):
		cleared = true
		rests()

func calm() -> bool:
	return hook_speed.length() < CALM and bob_speed.length() < CALM and chains.all(func(c: Chain) -> bool: return c.at[-1].distance_to(c.was[-1]) < CALM * STEP and c.at[PIECES / 2].distance_to(c.was[PIECES / 2]) < CALM * STEP)

# From here on the load is only a thing that hangs there: no lamp has to draw a shadow again, and no script runs.
func rests() -> void:
	still = true
	arena.hush(get_node_or_null("motor_winch"))
	show_at(1.0)
	set_physics_process(false)
	set_process(false)

# The drum turns: slowly while the chains are slack, then with all the winch has, in heaves, and gently at the top. And beside the tower the drum lets the load down.
func winds() -> void:
	var top := Mast.SHORT + Mast.BLOCK
	if turning > lasts() + 0.6 and long < top + DOWN:
		hauls = move_toward(hauls, minf(HAULS[2], sqrt(2.0 * (top + DOWN - long)) + 0.05), 1.5 * STEP)
		long = minf(long + hauls * STEP, top + DOWN)
		motor(0.25, -3.0)
		if long == top + DOWN:
			arena.hush(get_node_or_null("motor_winch"))
	if t < WINDS or long <= top or turning > lasts():
		return
	var left := long - top
	hauls = move_toward(hauls, HAULS[0] if t < WINDS + 0.8 else minf(HAULS[1], sqrt(3.4 * left) + 0.05), 2.4 * STEP)
	long = maxf(long - hauls * (1 + 0.22 * sin(t * 11)) * STEP, top)
	if long == top:
		hauls = 0.0
	motor(0.55 + hauls / HAULS[1] * 0.45, 0.0)
	if turning < 0 and left < EASES:
		turning = 0.0
		sound("winch_horn", 0.8)
		sound("girder", 0.7, 6)

func lasts() -> float:
	return 4.4 + 3.8 * absf(mast.turn)

# The arm weighs as much as a house: a slow start, a slow stop, and a shudder when the brake takes hold.
func turns() -> void:
	if turning < 0:
		return
	var before := turning
	turning += STEP
	var u := minf(turning / lasts(), 1.0)
	var over := maxf(turning - lasts(), 0.0)
	angle = mast.turn * (u * u * u * (u * (u * 6 - 15) + 10) + 0.012 * sin(over * 10) * exp(-over * 2.5) * float(over < 3))
	light.omni_range = lerpf(15.0, 9.0, u) # beside the next floor the lamp lights only the load, and no enemy keeps the lamp busy
	if long == Mast.SHORT + Mast.BLOCK and u < 1:
		motor(0.35 + 0.3 * sin(u * PI), -3.0)
	if before < lasts() and turning >= lasts():
		arena.hush(get_node_or_null("motor_winch"))
		sound("brake_seats", 0.7, 4)
		sound("strain", 0.7, 2)

# One chain, from the hook down: each piece hangs on the piece above, and what a piece loses that way the piece above feels.
func falls(c: Chain, block: Basis, loss: float, carried: Vector3, wind: Vector3, people: PackedVector3Array) -> void:
	var at := c.at
	var was := c.was
	var v := c.speed
	at[0] = corner_of(c, block)
	var lost := loss * STEP
	var fall := (Vector3.DOWN * FALL + wind) * STEP * STEP
	for i in range(1, PIECES + 1):
		var to := was[i] + v[i].lerp(carried, lost) * STEP + fall
		var off := to - at[i - 1]
		var far := off.length()
		var held := to
		if far > c.piece:
			held = at[i - 1] + off * (c.piece / far)
		elif far < c.piece * 0.6 and far > 0.01:
			held = at[i - 1] + off * (c.piece * 0.6 / far)
		if i > 1:
			v[i - 1] = (v[i - 1] - (held - to) * 0.9 / STEP).limit_length(24)
		var lies := false
		if held.y < ground + 4.0 and not cleared:
			var on := lands_on(held, was[i], people)
			lies = on.y > held.y
			held = on
		if cleared: # brushes along the edge of a floor, never through the floor
			for solid: Rect2 in [next, deck]:
				if solid.has_point(Vector2(held.x, held.z)):
					held = held.move_toward(beside(held, solid), 0.12)
		at[i] = held
		v[i] = (held - was[i]) / STEP
		if lies:
			v[i] *= 1 - 3.5 * STEP
			if i == PIECES and v[i].length() > 1.2:
				drags(c, held, v[i])

func beside(at: Vector3, solid: Rect2) -> Vector3:
	var ways := [at.x - solid.position.x, solid.end.x - at.x, at.z - solid.position.y, solid.end.y - at.z]
	var k: int = ways.find(ways.min())
	return at + [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][k] * (ways[k] + 0.5)

# On the floor, on a crate, past the posts, and round everybody who stands there.
func lands_on(at: Vector3, was: Vector3, people: PackedVector3Array) -> Vector3:
	for p in posts:
		if at.y < p.y:
			at = goes_round(at, p, 0.45)
	for p in people:
		if absf(at.y - p.y - 0.9) < 1.3:
			at = goes_round(at, p, 0.95)
	if not deck.has_point(Vector2(at.x, at.z)):
		return at
	var on: float = ground + 0.1 + high.get(Vector2i(floori(at.x / Arena.CELL), floori(at.z / Arena.CELL)), 0.0)
	if at.y < on:
		at.y = minf(on, maxf(was.y + 0.14, ground + 0.1)) # up the side of a crate, and not all at once
	return at

func goes_round(at: Vector3, what: Vector3, wide: float) -> Vector3:
	var off := Vector2(at.x - what.x, at.z - what.z)
	var far := off.length()
	if far < wide:
		off = off / far * wide if far > 0.01 else Vector2(wide, 0)
		return Vector3(what.x + off.x, at.y, what.z + off.y)
	return at

# Steel against steel: chains never hang inside each other, or in the lamp.
func keeps_apart() -> void:
	for a in chains.size():
		var one := chains[a].at
		for b in range(a + 1, chains.size()):
			var other := chains[b].at
			for i in range(2, PIECES + 1):
				var off := other[i] - one[i]
				if off.length_squared() < 0.25:
					var push := off.normalized() * (0.5 - off.length()) * 0.5 if off else Vector3(0.05, 0, 0)
					one[i] -= push
					other[i] += push
					if off.length_squared() < 0.1 and randf() < 0.02:
						sound("knuckle", randf_range(0.7, 1.0), -4, one[i])
		for i in range(2, PIECES + 1):
			if absf(one[i].y - bob.y - 0.2) < 0.9:
				one[i] = one[i].lerp(goes_round(one[i], bob, 0.95), 0.3)

# --- What the player sees and hears ---

func _process(_delta: float) -> void:
	if not still:
		show_at(Engine.get_physics_interpolation_fraction())

# f: how far between the last step and this one.
func show_at(f: float) -> void:
	var turned := lerpf(angle_was, angle, f)
	var ring := hook_was.lerp(hook, f)
	var from := trolley(turned)
	mast.turns_to(from_way + turned)
	mast.hangs_along(ring - from)
	carrier.transform = Transform3D(tilt(from, ring, turned), ring)
	var low := bob_was.lerp(bob, f)
	var leans := Basis(Quaternion(Vector3.DOWN, ring.direction_to(low)))
	lamp.transform = Transform3D(leans * Basis(Vector3.UP, turned + smoothstep(0, 5, t) * PI / 4), low) # a corner between two chains each
	wire.transform = Transform3D(leans * Basis.from_scale(Vector3(1, ring.distance_to(low) - 0.7, 1)), ring.lerp(low, 0.48))
	for c in chains:
		if c.free:
			lay_out(c, f, turned)

func lay_out(c: Chain, f: float, turned: float) -> void:
	var copies := c.mesh.multimesh
	var side := c.side.rotated(Vector3.UP, turned)
	var a := c.was[0].lerp(c.at[0], f)
	var each := float(PIECES) / c.links
	var n := 0
	var way := Vector3.DOWN
	var x := side
	for i in PIECES:
		var b := c.was[i + 1].lerp(c.at[i + 1], f)
		way = a.direction_to(b)
		x = (side - way * side.dot(way)).normalized()
		var y := way.cross(x)
		var links := [Basis(x, y, way), Basis(y, -x, way)]
		while n < c.links and (n + 0.5) * each < i + 1:
			copies.set_instance_transform(n, Transform3D(links[n % 2], a.lerp(b, (n + 0.5) * each - i)))
			n += 1
		a = b
	if c.shackle:
		c.shackle.transform = Transform3D(Basis(x, x.cross(way), -way), a)

# A shackle under two hundred tons, and the load is gone from one moment to the next.
func bursts_open(c: Chain) -> void:
	c.free = true
	c.mesh.show()
	c.shackle.show()
	for i in PIECES + 1:
		var u := pow(float(i) / PIECES, 2)
		c.speed[i] = (-c.out * rng.randf_range(2.5, 4.5) + Vector3.UP * rng.randf_range(3, 5) + c.side * rng.randf_range(-1.5, 1.5)) * u
	hook_speed -= c.out * 0.5
	if is_instance_valid(floor_of):
		floor_of.lets_go_of(c.k)
	var foot := c.at[PIECES]
	sound("shackle_burst", rng.randf_range(0.8, 0.95), 0, foot)
	sound("chain_out", rng.randf_range(0.6, 0.8), 2, foot)
	if silent:
		return
	arena.player.shake = maxf(arena.player.shake, clampf(1.3 - arena.player.position.distance_to(foot) / 30, 0.3, 1.0))
	arena.only_here(func() -> void:
		for n in 2:
			var sparks = arena.burst(foot + Vector3.UP * n * 0.4, Color("ffd070"), 60, 0.06)
			sparks.shine = 4.0
			sparks.fastest = 15.0
			sparks.direction = Vector3.UP - c.out * 0.4
			sparks.spread = 80
		dust(foot, 40, 0.22))

func dust(at: Vector3, many: int, big: float) -> void:
	var cloud = arena.burst(at, Color("8a8072"), many, big)
	cloud.direction = Vector3.UP
	cloud.spread = 80
	cloud.fastest = 5.0
	cloud.life = 1.3
	cloud.damping = 3
	cloud.shrinks = true

# The end of a chain scrapes over the floor.
func drags(c: Chain, at: Vector3, v: Vector3) -> void:
	var now := Engine.get_physics_frames() + c.k * 7
	if silent:
		return
	if now % 26 == 0:
		sound("scrape", 0.7, 0, at)
	if now % 3 == 0:
		arena.only_here(func() -> void:
			var sparks = arena.burst(at, Color("ffb050"), 9, 0.045)
			sparks.shine = 3.0
			sparks.direction = Vector3.UP * 0.7 - v.normalized()
			sparks.fastest = 6.0
			if now % 9 == 0:
				dust(at, 8, 0.16))

func motor(hard: float, louder: float) -> void:
	if not silent and not arena.over:
		arena.sounds.engine(self, "winch", lerpf(0.55, 1.08, hard), louder, arena.player.position + Vector3.UP * 14)

# at: where, or up there at the arm.
func sound(what: String, pitch := 1.0, louder := 0.0, at: Vector3 = Vector3.INF) -> void:
	if not silent and not arena.over:
		arena.play(what, at if at.is_finite() else arena.player.position + arena.player.position.direction_to(hook) * 14, pitch, louder)
