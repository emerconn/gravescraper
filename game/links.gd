extends Node3D
# Loose chains on the hook of a crane: a chain that broke in the fight (crane.gd), and all four once the floor has landed (winch.gd). A chain is a row of links, and where two links
# meet there is a point. Every step works out the points of all chains here, sixty times a second:
#   falls         from the hook down, each point is put back to the right distance from the point above, once, and the point above feels nine tenths of that. So no chain stretches
#   lies          on the floor, on crates and piles, against the sides of everything solid, round posts and people
#   pushes_apart  no two links are ever in the same place, so on the floor a chain piles up in loops. Neighbours don't count
#   sleeps        a chain that lies still is only a picture, and costs nothing until something pulls, hits or shoots the chain, or the floor leans another way
# crane.gd and winch.gd say where the hook is, and which way is down.

const Arena := preload("res://game/arena.gd")
const Look := preload("res://game/crane_look.gd")
const STEP := 1.0 / 60
const FALL := 14.0 # m/s²
const LEAST := 0.46 # metres between two points that aren't neighbours: a link is half a metre wide, and lies on the narrow side or stands
const TORN := 1.5 # lengths of a link from one point to the next, at most: a link that gets stuck behind a crate gives way then, or the chain has a gap
const BENDS := 0.72 # and between a point and the next but one: a chain bends round a corner, and never folds up
const NEAR := 0.3 # and that much further away two points are kept in mind for the next steps
const SEARCH := 5 # steps until all points are looked through for points that are near each other
const ROUNDS := 3
const WIDE := 0.92 # metres from the middle of the ring to the corner where a chain hangs
const SHOVE := 0.03 # metres, the most that two points push each other apart in one round
const LIES := 0.23 # how high over the floor the middle of a link lies: every other link stands upright, half a metre high, and holds the flat links up
const AWAY := 0.32 # metres from the middle of a link to the side of something solid: half a link, and a little because a link cuts across a corner
const GRID := 0.2 # metres, how finely the chains know what stands on the floor
const REACH := 14.0 # metres around the hook
const LOOKS := 60 # steps until the chains look at the floor again while the chains move, because crates break and piles slide away
const CALM := 0.0035 # metres a step
const RESTS := 25 # steps as calm as that, and the chains sleep
const TIRES := [2.5, 7.0] # seconds until a chain that nobody touches swings out, and until the chain hardly moves at all any more, or a pile would tremble for good
const TILT := 0.045 # radians that down may turn while the chains sleep. The floor on the crane is never quite level

class Chain:
	var k := 0
	var yours := false
	var first := 0 # the first of this chain's points, at the hook
	var links := 0
	var piece := 1.0 # metres from point to point
	var side := Vector3.RIGHT # across the chain, so the links never turn over
	var out := Vector3.ZERO # which corner of the ring
	var spread := 0.0 # 0-1, from the middle of the ring to the ring's corner
	var free := false
	var opens := 0.0
	var mesh: MultiMeshInstance3D
	var shackle: Node3D # or null, if the chain broke in the fight

var rang := Vector3.ZERO
var strike := Vector3.ZERO
var hardest := 0.0
var arena: Node3D
var chains: Array[Chain] = []
var at := PackedVector3Array() # the points of all chains
var was := PackedVector3Array() # a step ago
var speed := PackedVector3Array()
var near := PackedInt32Array() # pairs of points
var steps := 0
var asleep := false
var still := 0 # steps in which hardly anything moved
var alone := 0.0 # seconds since something touched the chains
var slept := Vector3.DOWN # which way was down then
var ground := 0.0
var deck := Rect2()
var sides := {} # [post, chain]: on which side of the post the whole chain passes, and the last step in which a link touched the post
var falling: Chain # whose links are moving right now
var posts := {} # what stands on that floor, by the metre: how high
var high := PackedFloat32Array() # how high something solid stands in each square of GRID, from `corner` on
var corner := Vector2.INF
var looked := 0 # steps until the next look
var solids: Array[Rect2] = [] # floors that the chains hang beside, once the chains are clear of the floors
var ring := Vector3.ZERO # the hook
var turn := 0.0 # how the arm has turned the hook
var turn_was := 0.0

# --- For crane.gd and winch.gd ---

# What the chains can lie on: a floor of the crane (crane.gd), whose points are measured from here.
func knows(crane: Node3D, from: float) -> void:
	arena = crane.arena
	ground = from
	deck = crane.deck
	for p: Vector3 in crane.posts:
		posts[Vector2i(roundi(p.x), roundi(p.z))] = from + 3.8
	for s: Dictionary in crane.tarps: # a sheet between two posts
		for k in 5:
			var p: Vector3 = s.node.transform * Vector3(k - 2, 0, 0)
			posts[Vector2i(roundi(p.x), roundi(p.z))] = from + 3.5

# Everything solid around the hook, as the physics know the things: crates, piles, containers, stands. Each thing is wider by half a link, so the chains only have to ask about
# points. A pile was once one block for each cell with no room around, and links lay a quarter of a metre deep in the girders (the user, 2026-12-29).
# from: where the point 0 of all this is in the world.
func looks_at_floor(from: Vector3) -> void:
	var many := int(REACH * 2 / GRID)
	looked = LOOKS
	corner = Vector2(ring.x, ring.z) - Vector2.ONE * REACH
	high.resize(many * many)
	high.fill(0.0)
	var asks := PhysicsShapeQueryParameters3D.new()
	asks.shape = BoxShape3D.new()
	asks.shape.size = Vector3(REACH * 2, 1.9, REACH * 2)
	asks.transform.origin = from + Vector3(ring.x, ground + 1.02, ring.z)
	asks.collision_mask = Arena.SOLID
	for hit: Dictionary in arena.get_world_3d().direct_space_state.intersect_shape(asks, 512):
		var on := hit.collider.shape_owner_get_owner(hit.collider.shape_find_owner(hit.shape)) as CollisionShape3D
		if not on:
			continue
		var place := on.global_transform.translated(-from)
		if place.basis.y.y < 0.95: # the chains that still hold
			continue
		var half: Vector3 = on.shape.size / 2 if on.shape is BoxShape3D else on.shape.get_debug_mesh().get_aabb().size / 2
		var far := place.basis.x.abs() * half.x + place.basis.y.abs() * half.y + place.basis.z.abs() * half.z
		var top := place.origin.y + far.y - ground
		if top > 2.5 and maxf(far.x, far.z) < 0.35 and Vector2i(roundi(place.origin.x), roundi(place.origin.z)) in posts:
			continue
		var straight := absf(place.basis.x.x) > 0.999 or absf(place.basis.x.z) > 0.999
		var back := place.affine_inverse()
		var least := Vector2i(((Vector2(place.origin.x - far.x - AWAY, place.origin.z - far.z - AWAY) - corner) / GRID).floor()).maxi(0)
		var most := Vector2i(((Vector2(place.origin.x + far.x + AWAY, place.origin.z + far.z + AWAY) - corner) / GRID).floor()).mini(many - 1)
		for z in range(least.y, most.y + 1):
			for x in range(least.x, most.x + 1):
				var i := z * many + x
				if high[i] < top:
					if not straight:
						var there := (back * Vector3(corner.x + (x + 0.5) * GRID, place.origin.y, corner.y + (z + 0.5) * GRID)).abs() - half
						if there.x > AWAY or there.z > AWAY:
							continue
					high[i] = top

# How high something solid stands there, over the floor.
func stands(where: Vector3) -> float:
	var many := int(REACH * 2 / GRID)
	var x := floori((where.x - corner.x) / GRID)
	var z := floori((where.z - corner.y) / GRID)
	return high[z * many + x] if x >= 0 and z >= 0 and x < many and z < many else 0.0

# line: from the foot of the chain to the ring. whole: with the shackle, or else the chain broke, and a piece is missing.
func add(k: int, yours: bool, line: Vector3, whole: bool) -> Chain:
	var c := Chain.new()
	c.k = k
	c.yours = yours
	c.free = not whole
	c.first = at.size()
	c.links = int(line.length() * (1.0 if whole else 0.92) / Look.LINK)
	c.piece = line.length() * (1.0 if whole else 0.92) / c.links
	c.out = -(line * Vector3(1, 0, 1)).normalized()
	c.side = c.out.cross(Vector3.UP)
	for i in c.links + 1:
		at.append(ring - line.normalized() * c.piece * i)
		speed.append(Vector3.ZERO)
	was = at.duplicate()
	var copies := Arena.many_of(Look.link_mesh(yours), c.links, "colors") # like every other block, or the engine would compile one more shader in the middle of the scene
	for i in c.links:
		copies.set_instance_color(i, Color.WHITE)
	c.mesh = MultiMeshInstance3D.new()
	c.mesh.multimesh = copies
	c.mesh.material_override = Arena.glow(Look.HOT, 0.4) if yours else Look.paint("6f767a", 0.8)
	c.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	c.mesh.visible = c.free
	add_child(c.mesh)
	if whole:
		c.shackle = Node3D.new()
		Look.draw(c.shackle, Look.shackle())
		c.shackle.visible = false
		add_child(c.shackle)
	chains.append(c)
	wakes()
	return c

func lets_go(c: Chain) -> void:
	c.free = true
	c.mesh.show()
	if c.shackle:
		c.shackle.show()
	wakes()

func has_loose() -> bool:
	return chains.any(func(c: Chain) -> bool: return c.free)

func foot(c: Chain) -> int:
	return c.first + c.links

# Whether a player walks into a chain that hangs there.
func is_met(who: Vector3) -> bool:
	for i in at.size():
		if absf(at[i].y - who.y - 1.25) < 0.7 and Vector2(at[i].x - who.x, at[i].z - who.z).length_squared() < 0.7:
			return true
	return false

func wakes() -> void:
	if asleep or alone == 0:
		looked = 0
	asleep = false
	still = 0
	alone = 0.0

# The chains are measured from somewhere else from now on.
func moves(by: Vector3) -> void:
	for all: PackedVector3Array in [at, was]:
		for i in all.size():
			all[i] += by
	ring += by
	ground += by.y
	for p: Vector2i in posts:
		posts[p] += by.y

# A shot goes past, or right through: the links swing away, and the chain rings. True if there was a chain.
func hit(from: Vector3, to: Vector3, hard: float) -> bool:
	var best := -1
	var least := 0.35 * 0.35
	for c in chains:
		for i in range(c.first + 1, foot(c) + 1) if c.free else []:
			var far := at[i].distance_squared_to(Geometry3D.get_closest_point_to_segment(at[i], from, to))
			if far < least:
				least = far
				best = i
	if best < 0:
		return false
	rang = at[best]
	pushes(at[best], 1.1, from.direction_to(to) * hard)
	return true

# A blast, or a blow.
func shock(where: Vector3, reach: float, hard: float) -> void:
	for c in chains:
		for i in range(c.first + 1, foot(c) + 1) if c.free else []:
			var off := at[i] - where
			if off.length() < reach:
				speed[i] += (off.normalized() + Vector3.UP * 0.4) * hard * (1 - off.length() / reach)
				if asleep:
					wakes()

func pushes(where: Vector3, reach: float, by: Vector3) -> void:
	wakes()
	for c in chains:
		for i in range(c.first + 1, foot(c) + 1) if c.free else []:
			var far := at[i].distance_to(where)
			if far < reach:
				speed[i] += by * (1 - far / reach)

# --- Every step ---

# down: which way everything falls, and how hard, with the wind. lost: the share of the speed that is gone after a second. carried: how fast the hook is carried along.
# block: how the hook is turned. from: where the point 0 of all this is in the world.
func step(down: Vector3, lost: float, carried := Vector3.ZERO, block := Basis.IDENTITY, from := Vector3.ZERO) -> void:
	hardest = 0.0
	if asleep:
		return
	steps += 1
	alone += STEP
	looked -= 1
	if looked < 0 or absf(ring.x - corner.x - REACH) > 5 or absf(ring.z - corner.y - REACH) > 5:
		looks_at_floor(from)
	was = at.duplicate()
	var people := PackedVector3Array()
	for who: Node3D in [arena.player] + (arena.coop.mates.values() if arena.coop else []) + arena.get_tree().get_nodes_in_group("enemies"):
		var there := who.global_position - from
		if absf(there.y - ground) < 3 and there.distance_squared_to(Vector3(ring.x, there.y, ring.z)) < 144:
			people.append(there)
	lost = lost + clampf((alone - TIRES[0]) * 0.3, 0, 1.0)
	var rubs := lerpf(0.9, 0.5, clampf((alone - TIRES[0]) / 3, 0, 1)) # steel on planks
	for c in chains:
		if c.free:
			c.spread = minf(c.spread + STEP * 1.6, 1.0)
			at[c.first] = ring + block * c.out * WIDE * c.spread
			falls(c, down * STEP * STEP, lost * STEP, carried, people, rubs)
	if steps % SEARCH == 1:
		looks_for_near()
	for i in ROUNDS:
		pushes_apart()
	var most := 0.0
	var slow := lerpf(0.3, CALM * 0.6, clampf((alone - TIRES[1]) / 1.5, 0, 1)) if alone > TIRES[1] else INF # a chain that hangs over a crate would slip back and up again for good
	for i in at.size():
		var far := at[i].distance_to(was[i])
		if far > slow:
			at[i] = was[i].lerp(at[i], slow / far)
			far = slow
		most = maxf(most, far)
	still = still + 1 if most < CALM else 0

func sleeps(down: Vector3) -> void:
	asleep = true
	slept = down
	was = at.duplicate()
	show_at(1.0)

func falls(c: Chain, fall: Vector3, lost: float, carried: Vector3, people: PackedVector3Array, rubs: float) -> void:
	var above := at[c.first]
	var piece := c.piece
	falling = c
	for i in range(c.first + 1, c.first + c.links + 1):
		var old := was[i]
		var to := old + speed[i].lerp(carried, lost) * STEP + fall
		var off := to - above
		var far := off.length()
		var held := to
		if far > piece:
			held = above + off * (piece / far)
			if i > c.first + 1:
				speed[i - 1] = (speed[i - 1] - (held - to) * (0.9 / STEP)).limit_length(24)
		elif far < piece * 0.75 and far > 0.01:
			held = above + off * (piece * 0.75 / far)
		var keeps := 1.0
		if solids:
			held = beside(held)
		elif held.y < ground + 4.0:
			var on := above + (lies(held, old, far - piece * 1.02, people) - above).limit_length(piece * TORN)
			if on.y > held.y:
				keeps = rubs
			held = on
		at[i] = held
		speed[i] = (held - old) * (keeps / STEP)
		above = held

# On the floor, on a crate, against a wall, past the posts, and round everybody who stands there. pull: how many metres the chain above is ahead.
func lies(to: Vector3, old: Vector3, pull: float, people: PackedVector3Array) -> Vector3:
	var post := Vector2i(roundi(to.x), roundi(to.z))
	if to.y < posts.get(post, -INF):
		to = passes(to, old, post)
	for p in people:
		if to.y > p.y + 0.55 and to.y < p.y + 2.0: # people step over a chain that lies there
			to = goes_round(to, p, 0.75)
	if not deck.has_point(Vector2(to.x, to.z)):
		return to
	var on := ground + LIES + stands(to)
	if to.y >= on:
		return to
	if old.y > on and old.y - to.y > maxf(2.6 * STEP, hardest):
		hardest = old.y - to.y
		strike = Vector3(to.x, on, to.z)
	if old.y > on - 0.3:
		return Vector3(to.x, on, to.z)
	if pull > 0: # up the side of a crate, the faster the harder the pull, and not all at once
		return beside_things(Vector3(to.x, maxf(old.y + clampf(pull, 0.14, 0.3), ground + LIES), to.z), old)
	return beside_things(Vector3(to.x, maxf(to.y, ground + LIES), to.z), old)

# Something solid is in the way: along the side, or not at all.
func beside_things(to: Vector3, old: Vector3) -> Vector3:
	for there: Vector3 in [to, Vector3(to.x, to.y, old.z), Vector3(old.x, to.y, to.z)]:
		if there.y >= ground + LIES + stands(there):
			return there
	return Vector3(old.x, to.y, old.z)

# All links of a chain pass a post on the same side: where the first link touched the post. When each link went round on the nearest side, one link went left and the next
# right, and the chain was threaded round the post and hung there (the user, 2026-12-30: "sticks and hugs").
func passes(to: Vector3, old: Vector3, post: Vector2i) -> Vector3:
	const WIDE_POST := 0.4
	var off := Vector2(to.x - post.x, to.z - post.y)
	if off.length() >= WIDE_POST:
		return to
	var key := [post, falling]
	if key not in sides or steps - sides[key][1] > 40:
		var came := Vector2(old.x - post.x, old.z - post.y)
		sides[key] = [came.normalized() if came.length() > 0.05 else Vector2.RIGHT, steps]
	sides[key][1] = steps
	var out: Vector2 = sides[key][0]
	var by := off.dot(out.orthogonal())
	var there := out.orthogonal() * by + out * sqrt(maxf(WIDE_POST * WIDE_POST - by * by, 0))
	off += (there - off).limit_length(0.14) # a link that hung on the other side comes over within a few steps
	return Vector3(post.x + off.x, to.y, post.y + off.y)

func goes_round(to: Vector3, what: Vector3, wide: float) -> Vector3:
	var off := Vector2(to.x - what.x, to.z - what.z)
	var far := off.length()
	if far < wide:
		off = off / far * wide if far > 0.01 else Vector2(wide, 0)
		return Vector3(what.x + off.x, to.y, what.z + off.y)
	return to

# Along the edge of a floor, never through the floor.
func beside(to: Vector3) -> Vector3:
	var here := Vector2(to.x, to.z)
	for r in solids:
		if r.has_point(here):
			var ways := [here.x - r.position.x, r.end.x - here.x, here.y - r.position.y, r.end.y - here.y]
			var k: int = ways.find(ways.min())
			to = to.move_toward(to + [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][k] * (ways[k] + 0.5), 0.12)
	return to

# All pairs of points that are close enough to meet soon. The points are sorted along one slanted line, so each point only has to look at the next few.
func looks_for_near() -> void:
	near.clear()
	var order := PackedInt64Array()
	for c in chains:
		for i in range(c.first + 1, c.first + c.links + 1) if c.free else []:
			order.append(int((at[i].x * 0.42 + at[i].y * 0.8 + at[i].z * 0.43 + 4096.0) * 1000.0) * 4096 + i)
	order.sort()
	var reach := int((LEAST + NEAR) * 1000.0) * 4096
	for n in order.size():
		var i := order[n] & 4095
		for m in range(n + 1, order.size()):
			if order[m] - order[n] > reach:
				break
			var j := order[m] & 4095
			if absi(i - j) > 1 and at[i].distance_squared_to(at[j]) < (LEAST + NEAR) * (LEAST + NEAR):
				near.append(i)
				near.append(j)

func pushes_apart() -> void:
	for n in range(0, near.size(), 2):
		var i := near[n]
		var j := near[n + 1]
		var off := at[j] - at[i]
		var far := off.length_squared()
		var least := LEAST if absi(j - i) > 2 else BENDS
		if far >= least * least:
			continue
		far = sqrt(far)
		off = off / far if far > 0.001 else Vector3(0.6, 0.3 if i < j else -0.3, 0.74)
		var push := off * minf((least - far) * 0.5, SHOVE)
		at[i] = on_floor(at[i] - push, at[i])
		at[j] = on_floor(at[j] + push, at[j])
		var both := (speed[i] + speed[j]) * 0.5
		speed[i] = speed[i].lerp(both, 0.25) - push * (0.35 / STEP) # links rub against each other, and don't bounce
		speed[j] = speed[j].lerp(both, 0.25) + push * (0.35 / STEP)

func on_floor(to: Vector3, old: Vector3) -> Vector3:
	if to.y < ground + 4.0 and to.y > ground - 0.5 and not solids and deck.has_point(Vector2(to.x, to.z)):
		return beside_things(Vector3(to.x, maxf(to.y, ground + LIES), to.z), old)
	return to

# --- What the player sees ---

# f: how far between the last step and this one.
func show_at(f: float) -> void:
	var turned := lerpf(turn_was, turn, f)
	for c in chains:
		if not c.free:
			continue
		var copies := c.mesh.multimesh
		var x := c.side.rotated(Vector3.UP, turned)
		var way := Vector3.DOWN
		var a := was[c.first].lerp(at[c.first], f)
		for i in c.links:
			var b := was[c.first + i + 1].lerp(at[c.first + i + 1], f)
			way = a.direction_to(b)
			var across := x - way * x.dot(way) # the links turn as little as possible from one to the next
			if across.length_squared() > 0.01:
				x = across.normalized()
			else:
				x = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			var y := way.cross(x)
			copies.set_instance_transform(i, Transform3D(Basis(y, -x, way) if i % 2 else Basis(x, y, way), (a + b) * 0.5))
			a = b
		if c.shackle:
			c.shackle.transform = Transform3D(Basis(x, x.cross(way), -way), a)

# A whole loop hitting the deck earns one clatter, from the fastest link.
func clank(from: Vector3) -> void:
	if hardest <= 0 or arena.over or Time.get_ticks_msec() - arena.heard.get("link_pile", -500) < 139:
		return
	var force := smoothstep(2.6, 13, hardest / STEP)
	arena.play("link_pile", strike + from, 1.19 - force * 0.43, force * 10 - 6)
