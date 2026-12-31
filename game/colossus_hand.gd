extends Node3D
# The giant's hand on the player's floor (colossus.gd): as big as a room, and blind. The hand comes over the edge, feels around with the fingers, listens, and snaps
# shut where the noise is. Everybody in the dark under the open hand is taken: enemies are crushed, a player is squeezed until the hand has been hurt enough.
# Each finger stands so much and comes off. With three fingers gone the hand draws back for good, and the giant falls (colossus.gd). No floor waits for the hand.
# The player who leads picks what the hand does next and where (`picks`), and every machine moves the hand by the clock from there. The body of the hand is no enemy:
# whatever meets the hand asks `shot`, `shock` and `beaten` through the worm (worm.gd), which is made of flesh that is no enemy, too.

const Arena := preload("res://game/arena.gd")
const Giants := preload("res://game/giants.gd")
const Wreck := preload("res://game/wreck.gd")
const PARTS := { # metres, and how many blocks
	palm = [Vector3(10.0, 3.0, 10.4), Vector3i(29, 9, 30)], wrist = [Vector3(7.6, 4.6, 13.0), Vector3i(20, 12, 34)], root = [Vector3(2.4, 2.4, 5.0), Vector3i(7, 7, 14)], middle = [Vector3(2.2, 2.2, 4.4), Vector3i(7, 7, 13)], tip = [Vector3(2.0, 2.0, 3.8), Vector3i(7, 7, 12)]}
const LONG := [0.9, 1.0, 0.94, 0.76, 0.86] # how long each finger is, the thumb last
const REACH := 15.0 # metres in from the edge
const GRIP := 4.2 # metres around the middle of the fist
const FINGER := 1250 # what a finger stands, times what enemies stand on that floor
const ENOUGH := 3 # fingers
const FREE := 0.3 # share of a finger that gets the player out of the fist
const STAYS := 62.0 # seconds, and then the hand has had enough
const TIMES := {comes = 4.6, feels = 3.0, hears = 1.5, takes = 1.9, holds = 4.2, flinches = 2.2, leaves = 4.2}
const SQUEEZE := {every = 1.0, hurts = 13}
const DEEP := {high = 7.0, low = 1.25} # metres over the floor

var arena: Node3D
var giant: Node3D
var site := {} # {at: the middle of the edge there, out: away from the floor}
var act := "comes"
var t := 0.0
var age := 0.0
var at := Vector3.ZERO # the middle of the palm, where the palm is going, and how fast
var to := Vector3.ZERO
var speed := Vector3.ZERO
var stiff := 20.0
var turn := Quaternion()
var to_turn := Quaternion()
var curl := 0.4
var to_curl := 0.4
var goal := Vector3.ZERO # on the floor
var worn := PackedFloat32Array([0, 0, 0, 0, 0]) # how much of each finger is gone, 1 for all
var off := [false, false, false, false, false]
var joints: Array[Node3D] = [] # palm, wrist, and three (the thumb two) for each finger
var shapes: Array = [] # [body, joint, the shape's middle]
var shade: MeshInstance3D
var has_you := false
var had := 0.0 # what all fingers had taken when the fist shut
var beaten_off := false
var skin: Material
var clock := 0.0

static func block(p: Vector3, _c: Vector3i, rng: RandomNumberGenerator, part: String) -> Variant:
	var x := absf(p.x)
	var crust: Color = Color("3a372e").lerp(Color("4b483b"), 0.5 + 0.5 * Giants.lump(p * 1.4, 4.0)) # as the rest of the giant (colossus.gd), seen from near
	if Giants.lump(p * 2.3, 7.0) < -0.35:
		crust = crust.lerp(Color("2c1a15"), 0.7)
	if rng.randf() < 0.03:
		crust = Color("2f3a22") # moss
	match part:
		"palm": # the back of the hand is up, the fingers go forwards
			if x > 0.86 and absf(p.z) > 0.8 or absf(p.y) > 0.7 and (x > 0.9 or absf(p.z) > 0.92):
				return null
			if p.y > 0.55 and p.z < 0.4 and absf(fposmod(p.x * 2, 1.0) - 0.5) < 0.13: # sinews
				return crust * 1.35
			return crust * 0.75 if p.y < -0.5 else crust
		"wrist":
			return null if Vector2(p.x, p.y).length() > 1.1 - 0.12 * cos(p.z * 3) else Color("6b6450") * 0.8 if p.y > 0.55 and x < 0.2 and absf(p.z) < 0.7 else crust
	if Vector2(p.x, p.y).length() > (1.22 if absf(p.z) > 0.7 else 1.02): # bones covered with skin, thick at the joints
		return null
	if part == "tip" and p.y > 0.35 and p.z < 0.15: # a nail like the lid of a coffin
		return Color("1c130c") if x < 0.75 else null
	if part == "tip" and p.z < -0.8 and p.length() > 1.3:
		return null
	return crust * (1.15 if absf(p.z) > 0.75 else 0.95)

static func part(name: String) -> Dictionary:
	return Giants.sculpt("giant_" + name, PARTS[name][0], PARTS[name][1], block.bind(name), {stuff = 0, root = Vector3.BACK})

# A straight piece of the edge on that side of the floor with nothing further out, as near to the middle of the tower as possible, or nothing. The same for all friends.
static func find(map: Dictionary, side: Vector3) -> Dictionary:
	var way := Vector2i(roundi(side.x), roundi(side.z))
	var along := Vector2i(absi(way.y), absi(way.x))
	var best := {}
	var least := INF
	for c: Vector2i in map:
		if not range(-2, 3).all(func(n: int) -> bool: return map.get(c + along * n, " ") in ".cSH" and map.get(c + along * n - way, " ") != " " and range(1, 9).all(func(k: int) -> bool: return map.get(c + along * n + way * k, " ") == " ")):
			continue
		var here := Vector3(c.x + 0.5, 0, c.y + 0.5) * Arena.CELL
		var far := absf((here - Vector3(Arena.COLS, 0, Arena.ROWS) * Arena.CELL / 2).dot(Vector3(along.x, 0, along.y)))
		if far < least:
			least = far
			best = {at = here + side * Arena.CELL / 2, out = side}
	return best

func _init(from: Node3D, where: Dictionary) -> void:
	giant = from
	arena = from.arena
	site = where.duplicate()
	site.at += Vector3.UP * arena.floor_y(giant.number)
	name = "giant_hand"

func _ready() -> void:
	skin = Arena.flesh.duplicate()
	add_joint("palm", Vector3.ZERO)
	add_joint("wrist", Vector3(0, 0, PARTS.wrist[0].z / 2 - 1.5))
	for n in 5:
		for name_of: String in ["root", "middle", "tip"]:
			add_joint(name_of, Vector3(0, 0, -PARTS[name_of][0].z / 2 * LONG[n]), LONG[n])
	var eyes := Arena.lamp_of(Color("ffb04a"), 26.0, 2.2, spot(-5, 0, 10)) # the giant looks at what the hand does, and the lamps in the skull light the hand up
	eyes.add_to_group("bare")
	add_child(eyes)
	at = spot(-9, 0, -16)
	to = at
	turn = facing(0.6)
	to_turn = turn
	place()

func add_joint(name_of: String, offset: Vector3, long := 1.0) -> void:
	var joint := Node3D.new()
	add_child(joint)
	var m := Arena.shown(part(name_of).mesh, skin, offset)
	m.scale.z = long
	joint.add_child(m)
	Arena.show_in_the_dark(joint)
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = Arena.ENEMY
	b.collision_mask = 0
	b.set_meta("giant", self)
	b.add_child(Arena.box_shape(PARTS[name_of][0] * Vector3(0.95, 0.95, long)))
	add_child(b)
	shapes.append([b, joint, offset])
	joints.append(joint)

# A place on the floor: how far in from the edge, how far to the side, how high.
func spot(deep: float, aside: float, high: float) -> Vector3:
	return site.at - site.out * deep + site.out.cross(Vector3.UP) * aside + Vector3.UP * high

func deep_of(where: Vector3) -> float:
	return (where - site.at).dot(-site.out)

func aside_of(where: Vector3) -> float:
	return (where - site.at).dot(site.out.cross(Vector3.UP))

# The fingers point into the floor, and so far down (less than 0: up).
func facing(down: float, aside := 0.0) -> Quaternion:
	return (Basis.looking_at(-site.out) * Basis(Vector3.UP, aside) * Basis(Vector3.RIGHT, -down)).get_rotation_quaternion()

func wrist() -> Vector3:
	return joints[1].global_transform * Vector3(0, 0, PARTS.wrist[0].z - 2.5)

# --- Where every part is ---

func moves(delta: float) -> void:
	clock += delta
	for i in 2: # as the Climber's hands: heavy, so nothing gets there at once
		speed += ((to - at) * stiff - speed * 1.8 * sqrt(stiff)) * delta / 2
		at += speed * delta / 2
	turn = turn.slerp(to_turn, 1 - exp(-delta * sqrt(stiff) * 1.4))
	curl = lerpf(curl, to_curl, 1 - exp(-delta * sqrt(stiff) * 1.5))
	place()

func place() -> void:
	var palm := Basis(turn)
	joints[0].transform = Transform3D(palm, at)
	var elbow: Vector3 = giant.elbow() if giant.joints.has("upper1") else at + site.out * 60
	var back := at + palm.z * 4.6
	var way := (back - elbow).normalized().slerp(-palm.z, 0.35)
	joints[1].transform = Transform3D(Basis.looking_at(way), back)
	for n in 5:
		var thumb := n == 4
		var feels := (0.16 if act == "feels" else 0.05) * sin(clock * (5.2 if act == "feels" else 1.7) + n * 1.9) # the fingers walk over the floor
		var bent := curl * (1.0 if not thumb else 0.6) + feels
		var aside := (1.5 - n) * 0.13 * (1.4 - curl) if not thumb else 0.85
		var from := at + palm * (Vector3((n - 1.5) * 2.5, 0.0, -4.7 + 0.35 * absf(n - 1.4)) if not thumb else Vector3(-4.6, -0.4, 1.8))
		var bone := palm * Basis(Vector3.UP, aside)
		for k in 3:
			bone = bone * Basis(Vector3.RIGHT, -bent * [0.85, 1.0, 0.8][k])
			var joint := joints[2 + n * 3 + k]
			joint.transform = Transform3D(bone, from)
			from -= bone.z * (PARTS[["root", "middle", "tip"][k]][0].z * LONG[n] - 0.5)
	for s: Array in shapes:
		s[0].global_transform = s[1].global_transform * Transform3D(Basis(), s[2])

func aims(where: Vector3, down: float, how_curled: float, how_stiff := 20.0, aside := 0.0) -> void:
	to = where
	to_turn = facing(down, aside)
	to_curl = how_curled
	stiff = how_stiff

# --- What the hand does ---

func begin(what: String, where := goal) -> void:
	act = what
	t = 0.0
	goal = where
	if what != "hears":
		Arena.rid(shade)
	else:
		shows_shade()

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# The leader says what comes next, and every machine shows that.
func picks(what: String, where := goal) -> void:
	if not leads():
		return
	if arena.coop:
		arena.coop.net.tell("giant_hand", [what, where])
	begin(what, where)

func passes(when: float, before: float) -> bool:
	return before < when and t >= when

func _physics_process(delta: float) -> void:
	var before := t
	t += delta
	age += delta
	match act:
		"comes": comes(before)
		"feels": feels()
		"hears": hears(before)
		"takes": takes(before)
		"holds": holds(before)
		"flinches": flinches(before)
		"leaves": leaves(before)
	moves(delta)
	if act in ["feels", "comes", "leaves"] or act == "takes" and t < 0.3:
		sweeps_aside()
	if Engine.get_physics_frames() % 10 == 0:
		breaks_in()

# Up over the edge with the fingers first, and down on the parapet, which gives.
func comes(before: float) -> void:
	if t < 1.5:
		aims(spot(-5, 0, lerpf(-9, 6, smoothstep(0, 1.5, t))), -0.7, 0.15, 24)
	elif t < 2.1: # the fingers hang over the edge for a moment, and drip
		aims(spot(-1.5, 0, 6.5), -0.2, 0.3, 24)
	else:
		aims(spot(1.5, 0, 2.0), 0.0, 0.55, 90 if t < 2.6 else 24)
	if passes(2.35, before):
		arena.only_here(func() -> void: breaks_edge(true))
		thud(spot(1, 0, 0), 1.0)
		arena.play("handhold", spot(1, 0, 1), 0.62, 5)
	if t > TIMES.comes and leads():
		picks("feels", wanders())

# The parapet, the windows and the ceiling over the edge are gone, so wide as the hand is.
func breaks_edge(flies: bool) -> void:
	Wreck.gap(arena, site.at + site.out * 0.3, 9.0, flies)
	if arena.shell:
		for x in range(-4, 5):
			for y: float in [1.8, 2.8]:
				arena.pierce(spot(-2, x, y), spot(2, x, y))
	breaks_in()

# Whatever is over the floor where the hand and the wrist are: panels of the ceiling, crates under the palm.
func breaks_in() -> void:
	if act == "leaves" and t > 2.0:
		return
	var here: Vector2i = arena.cell_at(at)
	for k in 49:
		var c := here + Vector2i(k % 7 - 3, k / 7 - 3)
		var middle: Vector3 = arena.cell_center(c.x, c.y)
		var near := Vector2(middle.x - at.x, middle.z - at.z).length()
		if arena.shell and near < 6.0 and c in arena.shell.covered and at.y + 1.5 > arena.shell.top():
			arena.only_here(arena.shell.drop.bind(c, Vector3.DOWN, false))
		if near < 3.6 and at.y < site.at.y + 1.8 and arena.map.get(c) == "c" and not arena.quiet:
			arena.smash(c, -site.out)

# Somewhere near the noise, and never exactly there: the hand is blind.
func wanders() -> Vector3:
	var prey := noise()
	return within(prey + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)))

# As far in and to the side as the arm gets. On a wall the hand rests on top.
func within(where: Vector3) -> Vector3:
	var on := spot(clampf(deep_of(where), 4.0, REACH), clampf(aside_of(where), -9, 9), 0)
	var c: Vector2i = arena.cell_of(on)
	return on + Vector3.UP * (Arena.WALL_H if arena.map.get(c) == "#" else 0.0)

# Who can be heard: a player who can still walk away, or else the thickest crowd.
func noise() -> Vector3:
	var all: Array = []
	for p: Node3D in [arena.player] + (arena.coop.mates.values() if arena.coop else []):
		if deep_of(p.global_position) < REACH + 3 and absf(aside_of(p.global_position)) < 13 and (p != arena.player or not is_helpless()):
			all.append(p.global_position)
	var crowd: Array = arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return takes_in(e) and deep_of(e.position) < REACH + 1 and deep_of(e.position) > 1 and absf(aside_of(e.position)) < 11)
	var best := spot(randf_range(5, REACH), randf_range(-8, 8), 0)
	var most := 1
	for e: Node3D in crowd:
		var many := crowd.filter(func(o: Node3D) -> bool: return o.position.distance_to(e.position) < GRIP).size()
		if many > most:
			most = many
			best = e.position
	if all and (most < 3 or randf() < 0.55):
		return all.pick_random()
	return best

func is_helpless() -> bool:
	var p = arena.player
	return p.fall.helpless() or p.down or p.edge.how != "" or p.last.how != "" or p.dragged != Vector3.ZERO

# The fingers walk over the floor, and the hand slides after the fingers.
func feels() -> void:
	aims(goal + Vector3.UP * (DEEP.low + 0.25 * absf(sin(clock * 5.2))), 0.12, 0.42, 5.0, clampf(-aside_of(goal) * 0.03, -0.3, 0.3))
	if int(clock * 3.3) != int((clock - 1.0 / 60) * 3.3):
		var tip: Vector3 = joints[4 + 3 * (int(clock * 3.3) % 4)].global_position
		arena.play("finger_drag", tip, randf_range(0.55, 0.7), -2)
		arena.play("palm_stone", tip, randf_range(1.1, 1.35), -12)
		arena.player.rattle(0.12)
	if t > TIMES.feels and leads():
		if age > STAYS or arena.next:
			picks("leaves")
		else:
			picks("hears", within(noise()))

# Up, and open over the noise. The floor gets dark under the hand, and the dark goes along with the player until the last moment.
func hears(before: float) -> void:
	if leads() and t < TIMES.hears - 0.45 and int(before * 5) != int(t * 5):
		var there := noise()
		if there.distance_to(goal) < 6:
			goal = within(goal.lerp(there, 0.5))
			if arena.coop:
				arena.coop.net.tell("giant_hand", ["goal", goal])
	if is_instance_valid(shade):
		shade.position = Vector3(goal.x, site.at.y + 0.04, goal.z)
	if t < TIMES.hears:
		aims(goal + Vector3.UP * DEEP.high + Vector3(randfn(0, 0.06), randfn(0, 0.06), randfn(0, 0.06)), 0.25, 0.08, 26)
	else: # down, and shut
		aims(goal + Vector3.UP * 1.9, 0.1, 0.9, 520)
	if passes(0.2, before):
		arena.play("arm_wind", at, 0.6, 2)
	if t > TIMES.hears + 0.2:
		grips()

# --- The fist ---

func takes_in(e: Node3D) -> bool:
	return e.health > 0 and e.rising <= 0 and not e.boss and not e.giant and not e.is_queued_for_deletion() and not arena.player.holds.keeps(e)

# The hand shuts. Every machine looks after the enemies and the player of that machine.
func grips() -> void:
	thud(goal, 1.4)
	arena.play("palm_stone", goal, 0.62, 5)
	begin("takes")
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and takes_in(e) and ((e.position - goal) * Vector3(1, 0, 1)).length() < GRIP:
			if e.brings: # nobody loses what an enemy brings
				arena.hurl(e, ((e.position - goal) * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.4, 14)
				continue
			for k in 2:
				arena.spray(e.position + Vector3.UP * (0.6 + 0.6 * k), Vector3.UP + scattered(0.9), 2.6)
			arena.later.append([arena.get_instance_id(), "slay", [e]])
	var me = arena.player
	if ((me.position - goal) * Vector3(1, 0, 1)).length() > GRIP - 0.4 or absf(me.position.y - goal.y) > 2.5 or me.dodged < me.DODGE.safe or me.down or me.fall.spared() or me.safe > 0 or arena.over:
		return
	if me.suit: # too hard a nut
		me.hurt(SQUEEZE.hurts * 3, at)
		return
	if me.holds.take("fist", self):
		has_you = true
		had = taken()
		me.shake = 1.6
		arena.play("jaw", null, 0.6)
		tells("holds", goal)

static func scattered(much: float) -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * much

# How much all fingers together have taken.
func taken() -> float:
	return worn[0] + worn[1] + worn[2] + worn[3] + worn[4]

# What this machine knows best, also when a friend leads.
func tells(what: String, where := goal) -> void:
	if arena.coop:
		arena.coop.net.tell("giant_hand", [what, where])
	begin(what, where)

# Up with whatever was there, and open again: what falls out is not alive any more.
func takes(before: float) -> void:
	if t < 0.35:
		aims(goal + Vector3.UP * 1.9, 0.1, 1.25, 200)
	elif t < 1.35:
		aims(goal + Vector3.UP * 5.5 + site.out * 1.5, -0.1, 1.45, 22)
	else:
		aims(goal + Vector3.UP * 4.5, 0.2, 0.2, 30)
	if passes(0.8, before): # the blood comes out between the fingers
		for n in 4:
			arena.gush.pour(joints[3 + n * 3].global_position, Vector3.DOWN + scattered(0.3), 1.6, "jet", Vector3.ZERO)
		arena.play("meat", at, 0.6, 3)
	if t > TIMES.takes and leads():
		picks("feels", wanders())

# The player is in the fist, up at the edge before the giant's face, and gets squeezed.
func holds(before: float) -> void:
	aims(spot(2.5, aside_of(goal) * 0.6, 6.4 + 0.2 * sin(t * 3)), -0.25, 1.35 + 0.08 * sin(t * 9), 20)
	if not has_you:
		if t > TIMES.holds + 0.6 and leads():
			picks("feels", wanders())
		return
	var me = arena.player
	var palm: Vector3 = at + Basis(turn) * Vector3(0, -2.2, -2.6)
	me.dragged = ((palm + Vector3.DOWN * 0.9 - me.position) * 9).limit_length(16)
	if me.dragged.length() < 0.05:
		me.dragged = Vector3.UP * 0.05
	me.rattle(0.25)
	if int(t / SQUEEZE.every) != int(before / SQUEEZE.every) and t < TIMES.holds:
		me.hurt(SQUEEZE.hurts, at)
		me.rattle(1.0)
		arena.play("bent_girder", at, 1.3, -6)
	if taken() - had > FREE or me.down or arena.over or t > TIMES.holds:
		let_go()
		me.velocity = -site.out * 8 + Vector3.UP * 3
		tells("flinches" if taken() - had > FREE else "takes", within(at))

# On the paper tag, while the hand has the player (holds.gd).
func says() -> String:
	return "SHOOT THE FINGERS"

func let_go() -> void:
	has_you = false
	arena.player.holds.end("fist")

func _exit_tree() -> void:
	if has_you and is_instance_valid(arena.player):
		let_go()

# That hurt: up and back, and the blood pours down on the floor.
func flinches(before: float) -> void:
	aims(spot(3.0, aside_of(goal) * 0.5, 9.0) + scattered(0.5), -0.5, 0.3 + 0.5 * absf(sin(t * 6)), 30)
	if passes(0.05, before):
		giant.howls(0.6)
	if t < 1.6 and Engine.get_physics_frames() % 6 == 0:
		for n in 5:
			if off[n]:
				arena.gush.pour(joints[2 + n * 3].global_transform * Vector3(0, 0, -2.6), Vector3.DOWN * 0.6 - joints[2 + n * 3].global_basis.z, 2.4, "jet", Vector3.ZERO)
	if t > TIMES.flinches and leads():
		picks("leaves" if beaten_off else "feels", wanders())

# Back over the edge, clawing, and down.
func leaves(before: float) -> void:
	if t < 1.5:
		aims(spot(3, 0, 1.8), 0.1, 0.7, 14)
	elif t < 2.4:
		aims(spot(-3, 0, 2.0), 0.3, 0.9, 26)
	else:
		aims(spot(-16, 0, -22), 0.9, 0.5, 9)
	if passes(0.4, before) or passes(1.2, before):
		arena.play("finger_drag", at, 0.5, 4)
		arena.player.rattle(0.5)
	if t > TIMES.leaves:
		giant.hand_is_gone(beaten_off)
		queue_free()

# --- What the hand does to the floor ---

func thud(where: Vector3, much: float) -> void:
	arena.player.rattle(much * clampf(1.5 - where.distance_to(arena.player.position) / 22, 0.3, 1.2))
	arena.rush.dip = maxf(arena.rush.dip, 0.6)
	arena.only_here(func() -> void:
		Wreck.dust(arena, where + Vector3.UP * 0.2, 2.0 * much)
		if arena.is_roof(where):
			Wreck.cracks(arena, Vector3(where.x, site.at.y + 0.01, where.z), 3.6 * much, 11))
	for g: RigidBody3D in arena.get_tree().get_nodes_in_group("gibs"):
		if not g.freeze and g.position.distance_to(where) < 12:
			g.apply_central_impulse(Vector3(randfn(0, 0.4), randf_range(1.0, 3.0), randfn(0, 0.4)) * g.mass * much)

# The dark under the open hand, as wide as the hand reaches.
func shows_shade() -> void:
	Arena.rid(shade)
	shade = Arena.shown(Arena.box_mesh(Vector3(1, 0.02, 1)), arena.pit)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.position = Vector3(goal.x, site.at.y + 0.04, goal.z)
	shade.scale = Vector3(2, 1, 2)
	arena.game.add_child(shade)
	shade.create_tween().tween_property(shade, "scale", Vector3(GRIP * 1.7, 1, GRIP * 1.7), TIMES.hears)
	arena.play("shade", goal + Vector3.UP * 5, 0.8)

# Nobody stands where the hand lies.
func sweeps_aside() -> void:
	if at.y > site.at.y + 3.4:
		return
	var me = arena.player
	var away: Vector3 = (me.position - at) * Vector3(1, 0, 1)
	if away.length() < 5.2 and absf(me.position.y - site.at.y) < 1.5 and not has_you and not me.dragged:
		me.velocity += (away.normalized() if away.length() > 0.1 else -site.out) * 2.2
	if Engine.get_physics_frames() % 12:
		return
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		var off_by: Vector3 = (e.position - at) * Vector3(1, 0, 1)
		if arena.is_ours(e) and takes_in(e) and off_by.length() < 5.4:
			arena.hurl(e, off_by.normalized() + Vector3.UP * 0.3, 8)

# --- What the player does to the hand ---

func piece_of(what: Object) -> int:
	for i in shapes.size():
		if shapes[i][0] == what:
			return i
	return -1

# One finger's share of a hit. A hit on the palm or the wrist counts less, and for the nearest finger.
func feels_hit(i: int, where: Vector3, damage: float) -> void:
	if act == "leaves" or beaten_off:
		return
	var n := (i - 2) / 3
	if i < 2:
		n = -1
		for k in 5:
			if not off[k] and (n < 0 or joints[2 + k * 3].global_position.distance_to(where) < joints[2 + n * 3].global_position.distance_to(where)):
				n = k
		damage *= 0.45
	var full: float = FINGER * Arena.Enemy.toughness(giant.number)
	hurts(n, damage / (full if not arena.coop else arena.coop.more(int(full))))

func hurts(n: int, share: float) -> void:
	if n < 0 or off[n] or beaten_off:
		return
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("giant_hurt", [n, share])
	worn[n] = minf(worn[n] + share, 1)
	if worn[n] >= 1:
		loses(n)

func shot(what: Object, where: Vector3, damage: float, dir: Vector3) -> void:
	var i := piece_of(what)
	arena.spray(where, -dir + Vector3.UP * 0.3, clampf(0.7 + damage / 160.0, 0.7, 2.4))
	arena.play("meat", where, randf_range(0.75, 0.9), -4)
	arena.hud.hit_marker(i > 1)
	if i >= 0:
		feels_hit(i, where, damage)

func shock(where: Vector3, reach: float, damage: float) -> void:
	var best := -1
	var least := reach + 1.5
	for i in shapes.size():
		var far: float = shapes[i][0].global_position.distance_to(where)
		if far < least and not (i > 1 and off[(i - 2) / 3]):
			least = far
			best = i
	if best >= 0 and damage >= 20:
		arena.spray(shapes[best][0].global_position, Vector3.UP + scattered(0.4), 2.0)
		feels_hit(best, where, damage)

# A finger comes off: two bones fall on the floor, and the hand flinches.
func loses(n: int) -> void:
	off[n] = true
	worn[n] = 1.0
	for k in 3:
		var i := 2 + n * 3 + k
		shapes[i][0].collision_layer = 0
		var m: MeshInstance3D = joints[i].get_child(0)
		if k:
			m.hide()
		if k and act != "":
			var bone := MeshInstance3D.new()
			bone.mesh = m.mesh
			bone.set_meta("own", skin)
			var body: RigidBody3D = arena.gib_body(bone, m.global_transform, m.mesh.get_aabb(), -site.out * randf_range(1, 4) + Vector3.UP * randf_range(1, 4) + scattered(2))
			body.mass = 40
			body.angular_velocity *= 0.25
			arena.spray(m.global_position, Vector3.UP + scattered(0.6), 3.0)
	var stump := Arena.mesh_box(Vector3(1.9, 1.9, 0.3), Arena.matte(Color("5a0c0a")), Vector3(0, 0, -PARTS.root[0].z * LONG[n] + 0.1))
	joints[2 + n * 3].add_child(stump)
	arena.play("rip", joints[2 + n * 3].global_position, 0.6, 5)
	if not arena.quiet:
		arena.earn(150, true)
	beaten_off = off.count(true) >= ENOUGH
	if has_you:
		let_go()
	begin("flinches", within(at))

# --- Friends ---

func hear(v: Array) -> void:
	if not arena.coop.fits(v, [TYPE_STRING, TYPE_VECTOR3]) or not v[1].is_finite() or v[1].distance_to(site.at) > 40:
		return
	if v[0] == "goal":
		goal = v[1]
	elif v[0] in TIMES and not (has_you and act == "holds"):
		begin(v[0], v[1])

func hear_hurt(v: Array) -> void:
	if arena.coop.fits(v, [TYPE_INT, TYPE_FLOAT]) and v[0] in range(5):
		arena.untold(hurts.bind(v[0], clampf(v[1], 0, 1)))

func state() -> Array:
	return [act, goal, age, Array(worn)]

# For a friend who comes in the middle: the edge is broken already (wreck.gd), and some fingers may be gone.
func hear_state(v: Array) -> void:
	if v.size() != 4 or not arena.coop.fits(v.slice(0, 3), [TYPE_STRING, TYPE_VECTOR3, TYPE_FLOAT]) or v[0] not in TIMES or not v[3] is Array or v[3].size() != 5:
		return
	act = ""
	for n in 5:
		if v[3][n] is float:
			worn[n] = clampf(v[3][n], 0, 1)
			if worn[n] >= 1:
				arena.untold(loses.bind(n))
	age = v[2]
	at = v[1] + Vector3.UP * 3
	begin(v[0] if v[0] != "comes" else "feels", v[1])
