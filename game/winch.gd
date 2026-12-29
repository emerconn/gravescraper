extends Node3D
# What hangs on the crane once the crane's floor is back on the tower (crane.gd, mast.gd): the block with the hook, four chains with the shackles, and the
# work lamp. A short scene that every friend's machine works out alone, from the moment the floor lands:
#   the shackles burst open at the corners, one after the other, and the chains fall slack
#   the drum pulls up block and chains, slowly at first. The cable is always tight between the arm and the block
#   the arm turns and carries the load away from the tower, and the load lags behind and swings out
#   beside the tower the drum lets the load down a little, so a player on the crane's floor sees the ends hang there as well
#   the load swings to rest, and from then on nothing is worked out any more. The load only hangs there, until the crane goes
# Everything is measured in the city's metres, like the crane, sixty times a second, and shown in between. How chains move is in links.gd.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Look := preload("res://game/crane_look.gd")
const Links := preload("res://game/links.gd")
const Mast := preload("res://game/mast.gd")
const STEP := Links.STEP
const FALL := Links.FALL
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

var arena: Node3D
var mast: Mast
var floor_of: Variant # the crane's floor, as long as the floor is there
var steps := 0
var t := 0.0
var still := false # nothing moves any more, and nothing is worked out
var cleared := false # the chains are clear of where the next floor comes down
var silent := false # hurrying after friends who are further on
var links: Links # the chains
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
		links = Links.new()
		links.arena = arena
		add_child(links)
		put_at_rest()
	hook_was = hook
	bob_was = bob
	links.was = links.at.duplicate()
	show_at(1.0)
	if not crane:
		rests()

# --- What the winch gets from the crane's floor ---

func takes_over(crane: Node3D) -> void:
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
	links = crane.links # with what broke in the fight
	links.reparent(self, false)
	links.moves(Vector3.UP * ground)
	links.ring = hook
	for k in 4:
		if not links.chains.any(func(c: Links.Chain) -> bool: return c.k == k):
			links.add(k, crane.chains[k].yours, crane.chains[k].line, true).opens = opens[k]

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
		links.ring = hook
		var c := links.add(k, k % 2 == first, Vector3.UP * (Mast.HOOK - FOOT) - way * Vector3(half.x, 0, half.y), true)
		links.lets_go(c)
		for i in c.links + 1:
			links.at[c.first + i] = hook + Basis(Vector3.UP, angle) * c.out * Links.WIDE + Vector3.DOWN * c.piece * i
	cleared = true

# Where the cable comes from the arm, when the arm has turned that far.
func trolley(turned: float) -> Vector3:
	return mast.arm.position + Vector3(0, 0, -mast.reach).rotated(Vector3.UP, from_way + turned)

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
	for c in links.chains:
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
	for c in links.chains:
		var a := links.at[c.first]
		var b := links.at[c.first + 2]
		if c.free and a.distance_to(b) > c.piece * 1.9:
			pull += a.direction_to(b) / links.chains.size()
	var to := hook + (hook_speed.lerp(carried, loss * STEP) + (Vector3.DOWN * FALL + pull * FALL * HEAVY + wind) * STEP) * STEP
	hook = from + from.direction_to(to) * long
	hook_speed = (hook - hook_was) / STEP
	var block := tilt(from, hook, angle)
	if steps % 30 == 1: # the player may still choose another
		next = Rect2(Floors.area(arena.tower_seed, mast.number + 1).grow(-1))
		next = Rect2(next.position * Arena.CELL, next.size * Arena.CELL)
	links.ring_was = links.ring
	links.ring = hook
	links.turn_was = angle_was
	links.turn = angle
	links.alone = 0.0 # nothing gets tired up here
	links.solids.assign([next, links.deck] if cleared else [])
	links.step(Vector3.DOWN * FALL + wind, loss, carried, block)
	for c in links.chains if not cleared else []:
		var end := links.foot(c)
		if c.free and links.at[end].y < ground + 0.3 and links.speed[end].length() > 1.2:
			drags(c, links.at[end], links.speed[end])
	to = bob + (bob_speed.lerp(carried, loss * STEP) + (Vector3.DOWN * FALL + wind) * STEP) * STEP
	bob = hook + hook.direction_to(to) * LAMP
	bob_speed = (bob - bob_was) / STEP
	keeps_off_lamp()
	if not cleared and turning > 0 and next.has_area():
		cleared = [next.grow(1.5), links.deck.grow(1.0)].all(func(room: Rect2) -> bool:
			return links.chains.all(func(c: Links.Chain) -> bool: return [c.first, links.foot(c)].all(func(i: int) -> bool: return not room.has_point(Vector2(links.at[i].x, links.at[i].z)))))
	if over > 3 and (over > PATIENCE or long == Mast.SHORT + Mast.BLOCK + DOWN and calm()):
		cleared = true
		rests()

func calm() -> bool:
	return hook_speed.length() < CALM and bob_speed.length() < CALM and range(links.at.size()).all(func(i: int) -> bool: return links.at[i].distance_to(links.was[i]) < CALM * STEP)

# From here on the load is only a thing that hangs there: no lamp has to draw a shadow again, and no script runs.
func rests() -> void:
	still = true
	links.sleeps(Vector3.DOWN)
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

# The lamp hangs between the chains, and no chain hangs in the lamp.
func keeps_off_lamp() -> void:
	for c in links.chains:
		if c.free:
			for i in range(c.first + int(LAMP / c.piece) - 4, c.first + int(LAMP / c.piece) + 4):
				if absf(links.at[i].y - bob.y - 0.2) < 0.9:
					links.at[i] = links.at[i].lerp(links.goes_round(links.at[i], bob, 0.95), 0.3)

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
	links.show_at(f)

# A shackle under two hundred tons, and the load is gone from one moment to the next.
func bursts_open(c: Links.Chain) -> void:
	links.lets_go(c)
	for i in c.links + 1:
		var u := pow(float(i) / c.links, 2)
		links.speed[c.first + i] = (-c.out * rng.randf_range(2.5, 4.5) + Vector3.UP * rng.randf_range(3, 5) + c.side * rng.randf_range(-1.5, 1.5)) * u
	hook_speed -= c.out * 0.5
	if is_instance_valid(floor_of):
		floor_of.lets_go_of(c.k)
	var foot := links.at[links.foot(c)]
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
func drags(c: Links.Chain, at: Vector3, v: Vector3) -> void:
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
