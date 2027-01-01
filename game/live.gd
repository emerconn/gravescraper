extends Node
# What the dead audience of LIVE ON AIR thinks of the player (issue 84; studio.gd builds the studio and moves the dead). Nothing here is a number on the display: the needle on
# the screens goes up for style and down for boredom, and the audience claps, boos, and throws. Style is counted from what happens anyway. What the audience has
# just seen is worth little the next time. All players share one audience: each game judges the player's own kills, and tells the friends the verdict.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Guns := preload("res://game/guns.gd")
# How an enemy can die: [what the screens say, how much the audience likes that]. `ways_of` finds out which are true. One kill can be several.
const WAYS := {
	crowd = ["FED TO THE FRONT ROW", 12.0], # thrown to the audience, which eats the enemy
	over = ["OUT OF THE WINDOW", 9.0],
	many = ["%d AT ONCE", 9.0],
	sled = ["RIDING THE DEAD", 8.0], # on a body that slides (sled.gd)
	rodeo = ["RODEO", 8.0], # on the back of a brute (ride.gd)
	thrown = ["A FLYING LESSON", 7.0],
	hand = ["BARE HANDS", 6.0],
	air = ["IN MID AIR", 6.0],
	brink = ["HALF DEAD", 5.0],
	dance = ["WHAT A STEP", 5.0],
	far = ["FROM THE CHEAP SEATS", 5.0],
	fire = ["HOT STUFF", 4.0],
	blast = ["BOOM", 4.0],
	head = ["HEAD OFF", 3.5],
	face = ["RIGHT IN THE FACE", 3.0],
	star = ["CENTRE STAGE", 2.0],
	plain = ["A BULLET", 1.5],
}
const MEMORY := 8 # ways the audience remembers,
const FRESH := 0.5 # and what a way is still worth for each time the audience remembers
const FULL := 46.0 # so much style takes the needle from one end to the other
const CALM := 0.35 # where the needle stands at first
const TIRES := 0.02 # a second, while enemies are there
const GIFT := 24.0 # style until the audience throws something, and a little more each time
const DULL := 20.0 # seconds without a kill until the audience boos
const FLIES := 0.7 # seconds that a player who is thrown out of the seats is in the air
const AT_ONCE := 0.35 # seconds between the first and the last enemy who die at once
const GUNS := ["smg", "sawed_off", "revolver", "rifle", "nail_gun", "crossbow", "minigun"] # that a spectator has under the seat

var arena: Node3D
var studio: Node3D
var dark := false # the player has come back to this floor: no show, but the seats are still no place for the player
var on := false # on air
var ran := false # the show has begun
var over := -1.0 # seconds since the show ended
var t := 0.0
var counts := 0 # of 3, 2, 1
var mood := CALM # where the needle stands, from BOO to ROAR
var claps := 0.0 # how much the audience claps, shakes fists, or stands up, 0-1
var boos := 0.0
var cheers := 0.0
var clapping := 0.0 # and for how many seconds more
var booing := 0.0
var cheering := 0.0
var recent: Array[String] = []
var pot := 0.0 # all the style so far
var next := GIFT
var given := 0
var fell: Array[float] = [] # when the last enemies died
var head_at := -9 # the step in which the player took a head
var dull := 0.0
var insulted := 0
var palms := 0.0
var thrown := 0 # how often the audience has just thrown the player out,
var away := 9.0 # and seconds since the player was in the seats
var carried := Vector3.INF # where the hands carry a player who can't stand
var tossed := {} # what the audience has thrown: number, and the thing

func _physics_process(delta: float) -> void:
	if arena.studio != studio or arena.over:
		arena.hush(studio.get_node_or_null("motor_tape_hum"))
		return
	t += delta
	guards(delta)
	if dark or not studio.crowd:
		arena.hush(studio.get_node_or_null("motor_tape_hum"))
		return
	arena.sounds.engine(studio, "tape_hum", 1.0, -4 if on else 0, studio.to_global(studio.middle) + Vector3.UP * 3)
	if not ran:
		if t > 2.0 and (in_hall(arena.player.global_position) or t > 45):
			starts()
			tell(["starts"])
		return
	if counts < 4 and t > counts * 0.8:
		counts += 1
		says(["3", "2", "1", "LIVE"][counts - 1])
		arena.play("show_clock" if counts < 4 else "show_light", studio.to_global(studio.middle))
		if counts == 4:
			on = true
			clapping = 3.5
	clapping -= delta
	booing -= delta
	cheering -= delta
	claps = move_toward(claps, float(clapping > 0), delta * 4)
	boos = move_toward(boos, float(booing > 0), delta * 4)
	cheers = move_toward(cheers, float(cheering > 0), delta * 3)
	for s: Node3D in studio.signs:
		s.visible = clapping > 0 and on
	for s: Dictionary in studio.screens:
		s.air.visible = on
	sounds(delta)
	if over >= 0:
		over += delta
		if over > 9 and on:
			on = false
			says("OFF AIR")
	elif on and arena.is_cleared():
		wraps()
	elif on:
		tires(delta)

func starts() -> void:
	ran = true
	t = 0.0

# The floor is cleared: the audience claps, and a good player gets one more present.
func wraps() -> void:
	over = 0.0
	clapping = 6.0
	booing = 0.0
	cheering = 4.0 if mood > 0.5 else 0.0
	says("THAT WAS THE SHOW")
	if mood > 0.4:
		rewards()

# An audience wants to see something, and boos a player who only walks around.
func tires(delta: float) -> void:
	if arena.alive <= 0:
		return
	mood = maxf(mood - TIRES * delta, 0)
	dull += delta
	if dull > DULL and mood < 0.2 and in_hall(arena.player.global_position):
		dull = DULL - 8
		booing = 3.0
		clapping = 0.0
		says("BOO")
		bones(3)

# --- Style ---

# Dead by this player's hand.
func died(e: Node3D) -> void:
	if on and over < 0 and not arena.city.kaboom.sweeping():
		judges(ways_of(e))

# An enemy falls off the tower, and nobody gets to see the end.
func went_over(e: Node3D) -> void:
	if on and over < 0 and not arena.quiet and not e.unpaid and not e.has_meta("seen_off"):
		e.set_meta("seen_off", true)
		judges(["over"])

func ways_of(e: Node3D) -> Array:
	var p = arena.player
	var ways := []
	var far: float = e.global_position.distance_to(p.global_position)
	var shot: bool = p.limbs.quiet < 0.35
	fell = fell.filter(func(then: float) -> bool: return t - then < AT_ONCE)
	fell.append(t)
	if e.has_meta("crowd"):
		ways.append("crowd")
	elif not e.parts.is_empty() and not e.blown and not shot:
		ways.append("thrown")
	elif not shot and far < 3.4 and not e.blown and not e.torch:
		ways.append("hand")
	if fell.size() > 2:
		ways.append("many")
	if p.holds.has("sled"):
		ways.append("sled")
	if p.holds.has("ride"):
		ways.append("rodeo")
	if Engine.get_physics_frames() - head_at < 2:
		ways.append("head")
	if e.blown:
		ways.append("blast")
	if e.torch:
		ways.append("fire")
	if p.in_air > 0.12 and not p.edge.how:
		ways.append("air")
	if p.health < 30 and not p.god:
		ways.append("brink")
	if p.dodged < 0.8:
		ways.append("dance")
	if far > 20 and shot:
		ways.append("far")
	elif far < 2.6 and shot:
		ways.append("face")
	if (e.global_position - studio.to_global(studio.middle)).length() < Floors.STAGE * Arena.CELL:
		ways.append("star")
	return ways if ways else ["plain"]

func judges(ways: Array) -> void:
	var best := ""
	var most := -1.0
	var sum := 0.0
	for w: String in ways:
		var worth: float = WAYS[w][1] * pow(FRESH, recent.count(w))
		sum += worth
		if worth > most:
			most = worth
			best = w
	recent.append_array(ways)
	while recent.size() > MEMORY:
		recent.pop_front()
	var seen := recent.count(best)
	gains(best, sum, fell.size(), seen, true)
	tell(["kill", best, sum, fell.size(), seen])

func gains(best: String, sum: float, many: int, seen: int, mine: bool) -> void:
	dull = 0.0
	mood = minf(mood + sum / FULL, 1)
	pot += sum
	says(["AGAIN?", "SEEN THAT", "YAWN"][mini(seen - 3, 2)] if seen > 2 else WAYS[best][0] % many if best == "many" else WAYS[best][0])
	if sum > 4 or seen < 3:
		clapping = maxf(clapping, 0.7 + sum * 0.13)
		booing = 0.0
	if sum > 13 or mood > 0.9 and cheering < -4:
		cheering = 2.4
		arena.play("show_rise", studio.to_global(studio.spot(0, 13, 1.5)))
	if pot >= next:
		given += 1
		next = pot + GIFT + 5 * given
		if mine: # the player who did the trick
			rewards()

func says(what: String) -> void:
	for s: Dictionary in studio.screens:
		s.says.text = what

# --- What flies from the seats ---

func rewards() -> void:
	var p = arena.player
	var what := ""
	if arena.hud.runs_low() > 0.5:
		what = "ammo"
	elif mood > 0.75 and given % 3 == 0:
		what = "gun"
	else:
		what = ["hands", "ammo", "arm", "gun", "axe"][given % 5]
	var item: String = GUNS.filter(func(id: String) -> bool: return id in Guns.ALL and not p.loadout.owned(id)).pick_random() if what == "gun" else ""
	throws(what, near_by(), item)

# A free place on the floor a few steps before the player, on the way to the seats.
func near_by() -> Vector3:
	var p = arena.player
	var to: Vector3 = (studio.to_global(studio.spot(0, 9)) - p.global_position) * Vector3(1, 0, 1)
	for k in 14:
		var at: Vector3 = p.global_position + to.normalized().rotated(Vector3.UP, (k + 1) / 2 * 0.45 * (1 if k % 2 else -1)) * (3.2 - 0.1 * k)
		if arena.map.get(arena.cell_of(at), " ") in ".SH" and not is_seat(at, -0.7):
			return Vector3(at.x, studio.global_position.y, at.z)
	return Vector3(p.global_position.x, studio.global_position.y, p.global_position.z)

func throws(what: String, to: Vector3, item := "") -> void:
	var from: int = seated().pick_random()
	var id := randi()
	flies(what, from, to, item, id, true)
	tell(["throws", what, from, to, item, id])

func flies(what: String, from: int, to: Vector3, item: String, id: int, mine: bool) -> void:
	var thing := Tossed.new()
	thing.live = self
	thing.arena = arena
	thing.what = what
	thing.item = item
	thing.id = id
	thing.mine = mine
	thing.from = studio.to_global(studio.seats[from].at) + Vector3.UP * 1.7
	thing.to = to
	tossed[id] = thing
	arena.game.add_child(thing)

# Bones for a player who bores or shoots the audience: where the player stands now, so a step to the side is enough.
func bones(many: int) -> void:
	for k in many:
		var p = arena.player
		throws("bone", Vector3(p.global_position.x + randf_range(-0.5, 0.5) * k, studio.global_position.y, p.global_position.z + randf_range(-0.5, 0.5) * k))

# The places of everybody who still sits there.
func seated() -> Array:
	var all: Array = range(studio.seats.size()).filter(func(i: int) -> bool: return studio.seats[i].gone < 0 and not studio.seats[i].host)
	return all if all else [0]

# --- The seats are no place for anybody else ---

func in_hall(at: Vector3) -> bool:
	var off: Vector3 = studio.to_local(at) - studio.middle
	return off.dot(studio.way) > -10 and off.length() < 19 and absf(off.y) < 5

# Whether a place is behind the rope.
func is_seat(at: Vector3, deep := 0.1) -> bool:
	var off: Vector3 = (studio.to_local(at) - studio.middle) * Vector3(1, 0, 1)
	return off.length() > studio.ROPE + deep and off.length() < 19 and off.angle_to(studio.way) < Floors.ARC

# A free cell in the lane between the stage and the rope, as near as possible to a place in the seats.
func lane(at: Vector3) -> Vector3:
	var middle: Vector3 = studio.to_global(studio.middle)
	var out := ((at - middle) * Vector3(1, 0, 1)).normalized()
	for k in 26:
		var there := middle + out.rotated(Vector3.UP, (k + 1) / 2 * 0.15 * (1 if k % 2 else -1)) * 8.6
		if arena.map.get(arena.cell_of(there), " ") in ".SH" and not arena.grid.is_point_solid(arena.cell_of(there)) and not is_seat(there, -0.9):
			return there
	return middle

# An enemy who lands among the audience is eaten. The player is thrown out again: nobody who walks gets over the rope, so a player would be stuck in the seats.
func guards(delta: float) -> void:
	var p = arena.player
	var here: bool = is_seat(p.global_position) and absf(p.global_position.y - studio.global_position.y) < 5
	away = 0.0 if here else away + delta
	if away > 3:
		thrown = 0
	if carried != Vector3.INF:
		carries(delta)
	elif here and not p.suit and not p.flight.how and not p.last.how and not p.edge.how:
		throws_out()
	if Engine.get_physics_frames() % 6:
		return
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var at: Vector3 = e.parts[0].global_position if e.parts else e.global_position
		if e.boss or e.giant or not is_seat(at) or absf(at.y - studio.global_position.y) > 3.2 or e.rising > 0:
			e.remove_meta("crowd")
			continue
		e.set_meta("crowd", e.get_meta("crowd", 0.0) + delta * 6)
		if e.get_meta("crowd") > 0.35 and arena.is_ours(e):
			eats(e, at)

# Many cold hands, and nothing thrown feels the wall over the rope. The throw is as fast as the way needs. A player who still lands in the seats is thrown once more, and then
# the hands put the player down in the lane, or that could go on for ever.
func throws_out() -> void:
	var p = arena.player
	var from: Vector3 = p.global_position
	var to := lane(from)
	thrown += 1
	arena.play("show_push")
	says("OFF THE SEATS")
	if thrown > 2:
		p.global_position = to + Vector3.UP * 0.05
		p.velocity = Vector3.ZERO
		thrown = 0
	elif p.flight.begins("leaps"):
		p.velocity = (to - from) * Vector3(1, 0, 1) / FLIES + Vector3.UP * (p.flight.GRAVITY * FLIES / 2 - (from.y - to.y) / FLIES)
		p.rattle(0.9)
	else: # something stronger has the player: on the back after a KABOOM, or with no health left until a friend comes
		carried = to
		p.collision_mask &= ~Arena.FENCE

# Over the heads and down into the lane.
func carries(delta: float) -> void:
	var p = arena.player
	var flat: Vector3 = (p.global_position * Vector3(1, 0, 1)).move_toward(carried * Vector3(1, 0, 1), delta * 4)
	if p.flight.how or p.last.how or p.suit or flat.distance_to(carried * Vector3(1, 0, 1)) < 0.1:
		carried = Vector3.INF
		if not p.flight.how and not p.last.how:
			p.collision_mask = p.MEETS
		return
	p.global_position = Vector3(flat.x, studio.global_position.y + studio.step_at(flat) + 0.05, flat.z)
	p.velocity = Vector3.ZERO

func eats(e: Node3D, at: Vector3) -> void:
	for k in 4:
		arena.spray(at + Vector3.UP * 0.4, Vector3(randf_range(-1, 1), 1.2, randf_range(-1, 1)).normalized(), 2.4)
	arena.play_for_all("row_feast", at)
	arena.slay(e)
	if e.pieces.size() >= e.own and not e.burst:
		arena.later.append([e.get_instance_id(), "blow_apart", [0.9]])

# --- And the audience is no target ---

# A shot of this player has ended there.
func shot(to: Vector3) -> void:
	var eye: Vector3 = arena.player.camera.global_position
	if not in_hall(eye) or not is_seat(to, -0.3) and not in_hall(to):
		return
	var best := -1
	var least := INF
	var head := false
	for i: int in studio.seats.size():
		var s: Dictionary = studio.seats[i]
		if s.gone >= 0:
			continue
		var base: Vector3 = studio.to_global(s.at)
		for part: Array in [[1.32, 0.2, true], [0.95, 0.27, false]]:
			var here: Vector3 = base + Vector3.UP * (part[0] + 0.2 * float(s.host))
			var on_line := Geometry3D.get_closest_point_to_segment(here, eye, to)
			if on_line.distance_to(here) < part[1] and eye.distance_to(here) < least:
				least = eye.distance_to(here)
				best = i
				head = part[2]
	if best >= 0:
		hits(best, head, true)
		tell(["shot", best, head])

func blasted(at: Vector3, reach: float) -> void:
	var many := 0
	for i: int in studio.seats.size():
		if many < 9 and studio.seats[i].gone < 0 and studio.to_global(studio.seats[i].at).distance_to(at) < reach:
			many += 1
			hits(i, randf() < 0.4, not arena.quiet)

# mine: this player did that, and this player gets the bones.
func hits(i: int, head: bool, mine: bool) -> void:
	var s: Dictionary = studio.seats[i]
	if s.gone >= 0:
		return
	s.gone = 0.0
	s.head = head
	var at: Vector3 = studio.to_global(s.at) + Vector3.UP * (1.32 if head else 0.95)
	arena.only_here(arena.spray.bind(at, (at - arena.player.camera.global_position).normalized() + Vector3.UP * 0.5, 1.7))
	arena.play("seat_wound", at, 1.27 if head else 0.94)
	palms = 1.0 # the audience takes a breath before the boos
	arena.play("row_shock", at)
	mood = maxf(mood - 0.13, 0)
	clapping = 0.0
	cheering = 0.0
	booing = 2.8
	says("NOT THE HOST" if s.host else "NOT THE AUDIENCE")
	insulted += int(mine)
	if mine and on:
		bones(2 + mini(insulted, 3))

# --- What the audience sounds like: many single palms ---

func sounds(delta: float) -> void:
	if claps < 0.2 and boos < 0.2:
		return
	palms -= delta
	while palms < 0:
		palms += randf_range(0.028, 0.082) if claps > 0.2 else randf_range(0.19, 0.29)
		var s: Dictionary = studio.seats[randi() % studio.seats.size()]
		if s.gone >= 0:
			continue
		if claps > 0.2:
			arena.play("dead_palm", studio.to_global(s.at) + Vector3.UP, randf_range(0.69, 1.34), -7 + 5 * claps)
		else:
			arena.play("dead_boo", studio.to_global(s.at) + Vector3.UP, randf_range(0.73, 1.28))

# --- Friends ---

func tell(v: Array) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("show", v)

func hear(v: Array) -> void:
	if not v or not v[0] is String or not studio.crowd:
		return
	var said := v.slice(1)
	var is_seat_number := func(i: int) -> bool: return i >= 0 and i < studio.seats.size()
	match v[0]:
		"starts":
			if not ran:
				starts()
		"kill":
			if arena.Coop.fits(said, [TYPE_STRING, TYPE_FLOAT, TYPE_INT, TYPE_INT]) and said[0] in WAYS and said[1] >= 0 and said[1] < 99:
				gains(said[0], said[1], clampi(said[2], 1, 99), clampi(said[3], 0, 99), false)
		"throws":
			if arena.Coop.fits(said, [TYPE_STRING, TYPE_INT, TYPE_VECTOR3, TYPE_STRING, TYPE_INT]) and is_seat_number.call(said[1]) and said[0] in Tossed.KINDS and (said[0] != "gun" or said[3] in Guns.ALL) and not tossed.has(said[4]):
				flies(said[0], said[1], said[2], said[3], said[4], false)
		"took":
			if arena.Coop.fits(said, [TYPE_INT, TYPE_STRING, TYPE_INT]) and is_instance_valid(tossed.get(said[0])):
				tossed[said[0]].becomes({} if said[1] not in Guns.ALL else Guns.make(said[1], clampi(said[2], 0, Guns.MAX_LEVEL)))
		"shot":
			if arena.Coop.fits(said, [TYPE_INT, TYPE_BOOL]) and is_seat_number.call(said[0]):
				hits(said[0], said[1], false)

# For a friend who comes in the middle of the show.
func state() -> Array:
	return [ran, on, mood, pot, next, given, PackedInt32Array(range(studio.seats.size()).filter(func(i: int) -> bool: return studio.seats[i].gone >= 0))]

func joins(v: Variant) -> void:
	if not v is Array or not arena.Coop.fits(v, [TYPE_BOOL, TYPE_BOOL, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_PACKED_INT32_ARRAY]):
		return
	ran = v[0]
	on = v[1]
	counts = 4 if on else counts
	mood = clampf(v[2], 0, 1)
	pot = v[3]
	next = v[4]
	given = v[5]
	for i: int in v[6]:
		if i >= 0 and i < studio.seats.size():
			studio.seats[i].gone = 0.0
			studio.seats[i].head = false

# --- What the audience throws ---

# Flies in an arc from a seat to the player. Bullets, axe and arm become what the game has anyway. A gun lies there until a player takes the gun with F, a pair of
# hands creeps after the player and claps, and pays the player who lets the hands clap a palm. A bone hurts a player who stands where the bone comes down.
class Tossed extends Node3D:
	const KINDS := {ammo = 1.25, axe = 1.3, arm = 1.25, gun = 1.35, hands = 1.3, bone = 0.95} # seconds in the air
	const PAYS := 40 # for each floor
	const HURTS := 6
	const STAYS := 60.0 # seconds

	var live: Node
	var arena: Node3D
	var what := ""
	var item := "" # which gun
	var gun := {}
	var id := 0
	var mine := false # this game says what comes of the thing
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var t := 0.0
	var lies := false
	var look := Node3D.new()
	var palms: Array[Node3D] = []
	var spin := Vector3(randf_range(-7, 7), randf_range(-4, 4), randf_range(-7, 7))

	func _ready() -> void:
		position = from
		add_child(look)
		match what:
			"gun": becomes(Guns.make(item))
			"hands":
				for side: float in [-1.0, 1.0]:
					var palm := Node3D.new()
					var parts := []
					for b: Array in [[Vector3(0, 0, -0.08), Vector3(0.05, 0.15, 0.19), "8c8f7c"], [Vector3(0, 0, 0.09), Vector3(0.08, 0.09, 0.16), "8c8f7c"], [Vector3(0, 0, 0.18), Vector3(0.09, 0.1, 0.05), "6a1512"], [Vector3(0, 0, 0.215), Vector3(0.035, 0.035, 0.05), "d8cfb4"]]:
						parts.append([Transform3D(Basis(), b[0]), b[1], Arena.matte(Color(b[2]))])
					Arena.batch(palm, parts)
					palm.position.x = side * 0.1
					look.add_child(palm)
					palms.append(palm)
			"bone", "arm":
				for b: Array in [[Vector3.ZERO, Vector3(0.06, 0.06, 0.4), "d8cfb4"], [Vector3(0.03, 0, 0.21), Vector3(0.07, 0.08, 0.07), "c9bd9a"], [Vector3(-0.03, 0, 0.21), Vector3(0.07, 0.08, 0.07), "d8cfb4"], [Vector3(0.03, 0, -0.21), Vector3(0.07, 0.08, 0.07), "d8cfb4"], [Vector3(-0.03, 0, -0.21), Vector3(0.07, 0.08, 0.07), "c9bd9a"]]:
					look.add_child(Arena.mesh_box(b[1], Arena.matte(Color(b[2] if what == "bone" else "7f7a68")), b[0]))
			"ammo": look.add_child(Arena.mesh_box(Vector3(0.2, 0.24, 0.34), Arena.matte(Color("4a5838"))))
			"axe":
				look.add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.9), Arena.matte(Color("6a4a2a"))))
				look.add_child(Arena.mesh_box(Vector3(0.05, 0.3, 0.24), Arena.matte(Color("8a9096")), Vector3(0, 0.1, -0.36)))
		Arena.shadeless(look)
		arena.sounds.passing("row_toss", self, from, 1.24 if what == "bone" else 0.92)

	# From now on this gun lies here, or nothing.
	func becomes(g: Dictionary) -> void:
		gun = g
		for old: Node in look.get_children():
			old.queue_free()
		if not g:
			leaves()
			return
		var model := Guns.model(g.id, g.level, false, g.get("fit", ""))
		var size := Guns.extent(model)
		model.scale = Vector3.ONE * minf(1.1 / maxf(size.size.z, size.size.x), 1.6)
		model.position = -size.get_center() * model.scale.x
		look.add_child(model)
		Arena.shadeless(look)

	func _physics_process(delta: float) -> void:
		if not is_instance_valid(arena) or not is_instance_valid(live): # the game is over, and this thing still lies there
			queue_free()
			return
		t += delta
		if lies:
			rests(delta)
			return
		var u: float = t / KINDS[what]
		position = from.lerp(to, minf(u, 1)) + Vector3.UP * 4 * minf(1.5, 3.55 - (from.y - to.y)) * u * (1 - u)
		look.rotation += spin * delta
		if u >= 1:
			lands()

	func lands() -> void:
		position = to
		match what:
			"bone":
				arena.play("bone_splits", to, randf_range(0.9, 1.2))
				arena.only_here(arena.burst.bind(to + Vector3.UP * 0.1, Color("d8cfb4"), 14, 0.05))
				var off: Vector3 = arena.player.global_position - to
				if absf(off.y) < 1.6 and Vector2(off.x, off.z).length() < 0.6:
					arena.player.hurt(HURTS, to + (from - to).normalized())
				leaves()
			"ammo", "axe":
				if mine:
					arena.carriers.lays(what, Transform3D(Basis(Vector3.UP, randf() * TAU), to + Vector3.UP * (0.3 if what == "ammo" else 1.0)), Vector3.UP if what == "ammo" else Vector3.DOWN)
				leaves()
			"arm":
				arena.Graft.out_of_nothing(arena, "walker", to + Vector3.UP * 0.4).angular_velocity = spin # or the arm stands on the stump
				leaves()
			_:
				lies = true
				t = 0.0
				look.rotation = Vector3(0, randf() * TAU, PI / 2 if what == "gun" else 0.0)
				look.position.y = 0.09 if what == "gun" else 0.1
				arena.play("show_skid" if what == "gun" else "show_drop", to)
				if what == "gun":
					add_child(Arena.lamp_of(Color("ffd48a"), 2.6, 1.0, Vector3.UP * 0.6))

	func rests(delta: float) -> void:
		if arena.studio != live.studio or t > STAYS and what == "hands":
			leaves()
			return
		if what != "hands":
			return
		var beat := sin(t * 16) # the hands clap, and hop a little nearer with every clap
		for i in 2:
			palms[i].position.x = (0.035 + 0.12 * maxf(beat, 0)) * (1 if i else -1)
		look.position.y = 0.1 + 0.09 * maxf(beat, 0)
		if beat < 0 and sin((t - delta) * 16) >= 0:
			arena.play("hop_clap", global_position, randf_range(0.91, 1.17))
		var off: Vector3 = (arena.player.global_position - global_position) * Vector3(1, 0, 1)
		if off.length() > 0.1:
			look.rotation.y = lerp_angle(look.rotation.y, atan2(-off.x, -off.z), 1 - exp(-delta * 5))
		var on: Vector3 = global_position + off.normalized() * delta * 0.9 * maxf(beat, 0) * 2
		if arena.map.get(arena.cell_of(on), " ") in ".SH" and not live.is_seat(on, 0.0):
			global_position = on
		if off.length() < 0.9 and absf(arena.player.global_position.y - global_position.y) < 1.2 and not arena.player.down: # five for a job well done
			arena.earn(PAYS * arena.wave, true)
			arena.play("cold_five", global_position)
			arena.burst(global_position + Vector3.UP * 0.4, Color("ffd48a"), 26)
			live.tell(["took", id, "", 0])
			leaves()

	# The player takes the gun with F. With both hands full, the gun in the player's hands stays here.
	func taken() -> void:
		var p = arena.player
		var had := {}
		var same: Dictionary = p.loadout.owned(gun.id)
		if same: # the player carries that gun already: only the rounds
			p.loadout.fill(same)
		elif p.guns.size() < p.loadout.SLOTS:
			p.guns.append(gun)
			p.loadout.equip(p.guns.size() - 1)
		else:
			had = p.weapon()
			p.guns[p.slot] = gun
			p.loadout.equip(p.slot)
		if not same and not gun.has("seen"):
			p.loadout.stock(gun)
			p.loadout.fill(gun)
			gun.seen = true
		arena.play("buy_gun")
		live.tell(["took", id, had.get("id", ""), had.get("level", 0)])
		if had:
			had.seen = true
		becomes(had)

	func leaves() -> void:
		if is_instance_valid(live): # the studio may be gone before the last bone comes down
			live.tossed.erase(id)
		queue_free()
