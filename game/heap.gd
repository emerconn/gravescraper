extends "res://game/enemy.gd"
# The heap: what climbs out of the grave when enough parts that the player shot off have crawled into the grave (rest.gd). The heap is made of exactly
# the parts in the grave, with the player's bullet holes, sewn together with green stitches. How the heap is built never changes: a back of chests and halves,
# the widest in front, legs along both sides, arms reaching ahead, and heads where no head should be. What the heap can do is only what the player
# sees on the heap. Legs make the heap fast, arms reach far and hold the player, heads bite and see. Without a head the heap is blind and goes for
# sounds. Without a leg the heap hauls along on the arms, and leaps at the player.
# The heap hunts like a snake: from a few metres on the heap's front stands up, with a face at the height of the player's face, and goes round the player, so the player
# sees the whole heap. Then the heap drops, all feet drum on the spot, and the heap runs at the player faster than the player can run (`paws`, `gallops`). Step
# aside. After the run the heap stands there and heaves for breath, and that moment is when the heap feels shots most (`heaves`). From in front the heap's arms and
# chest cover the thin places behind the arms and chest (`covers`), so get to the heap's side.
# The heap is one long chain that goes where the front went (`trail`), so the heap never cuts through a corner. Every hand and foot stays where the hand or foot
# was put (Limb in rest.gd) and carries the link that the limb hangs on. Shoot a limb and the limb comes off; shoot a link through and everything
# behind the link drops and stays dead. So the heap's health is only the sum of what still holds the heap together (`strength`).
# Like the wheel the heap is worked out from a few numbers (`giant`), and friends are told only the numbers. pieces[0] is nothing: pieces[0] only
# marks where the heap is, for everything that aims at a chest. pieces[1] is a head, if the heap has any.

const Rest := preload("res://game/rest.gd")
const Mate := preload("res://game/mate.gd")
const Limb := Rest.Limb
const GREEN := Rest.GREEN
const COMES := {bursts = 0.95, up = 1.55, looks = 2.55, slams = 2.95} # seconds: through the earth, standing up out of the grave, seeing the player, and slamming down
const STRONG := {limb = 46, stub = 24, head = 60, front = 420, back = 190}
const STANDS := 0.62 # how far the heap's front stands up as soon as the heap has the player in sight
const NEAR := 9.5 # from this many metres on
const RUSH := {paws = 0.8, lasts = 1.55, near = 3.4, far = 13.0, turns = 1.0, hurts = 24} # paws: seconds the heap's feet drum first. The drumming is the player's warning. turns: radians a second, so the heap can't follow a step aside
const BREATH := 1.6 # seconds of rest the heap needs afterwards
const OPEN := 1.5 # and so much more the heap feels then, or when the heap lies there
const REARS := 0.68 # seconds the heap rears up before the heap comes down on the player. The rearing is the player's warning
const STRIKES := 0.2
const RESTS := 0.75
const BITES := 15 # damage, and more for each head
const CLAWS := 11
const HOLDS := {most = 2.7, every = 0.8, hurts = 8, again = 10.0, grip = 2} # grip: blows with the player's gun until the heap lets go
const FLINGS := {gathers = 0.85, near = 2.4, far = 8.0, hurts = 24, lies = 1.35, again = 3.4}
const HEARS := {shot = 40.0, blow = 14.0, runs = 13.0, reloads = 6.0, walks = 3.6}
const LAST := 0.05 # share of the heap's first strength, below which the whole heap gives way
const ENDS := 1.5
const STRIDE := 0.42 # metres a planted foot is left behind before the foot lifts
const GAP := 0.17 # metres between two links, with nothing in the gap but gut and thread
const TURNS := [3.4, 1.7] # radians a second, slow and at full speed

# One piece of the heap's back.
class Link:
	var i := 0
	var bone := {}
	var long := 0.4
	var wide := 0.5
	var thick := 0.3
	var at := Vector3.ZERO
	var base := Vector3.ZERO # the floor under the link
	var was := Vector3.ZERO
	var speed := Vector3.ZERO
	var frame := Basis.IDENTITY # right, ahead, and away from the link's belly
	var high := 0.15
	var rises := 0.0
	var roll := 0.0
	var knocked := Vector3.ZERO # out of line, by a shot
	var knocks := Vector3.ZERO
	var strength := 1.0
	var limbs: Array[Grown] = []
	var heads: Array[Skull] = []
	var shape: AnimatableBody3D

# An arm or a leg on a link.
class Grown:
	var limb: Limb
	var link: Link
	var i := 0
	var side := 1.0
	var along := 0.0
	var front := false # one that reaches for you
	var strength := 1.0
	var seed := randf() * 9

class Skull:
	var bone := {}
	var link: Link
	var i := 0
	var on := Vector3.ZERO # as the head's link sees the place
	var way := Vector3.FORWARD # and where the head looks when there's nothing to see
	var turn := Quaternion()
	var strength := 1.0
	var seed := randf() * 9

static var stitches := {}

var plan: Array = [] # what the heap is made of (arrange in rest.gd)
var links: Array[Link] = [] # front first
var limbs: Array[Grown] = []
var skulls: Array[Skull] = []
var part_of := {} # piece: the link, limb or head the piece belongs to
var trail: Array[Vector3] = [] # where the heap's front has been
var falls: Array[float] = [] # how fast each point of the trail comes down, if the point was in the air
var under: Array[float] = [] # to here
var act := "rises" # hunts, rears, strikes, recovers, holds, gathers, flies, lies, reels
var t := 0.0
var way := Vector3.FORWARD
var pace := 0.0 # how fast the heap goes
var rear := 0.0 # how far the heap's front stands up
var lunges := 0.0 # and is thrown forward
var squeezed := 0.0 # drawn together, before the heap leaps
var twist := 0.0
var fury := 0.0 # seconds left of fury
var again := 4.0 # until the heap may hold the player once more
var next_fling := 1.5
var grip := 0
var next_bite := 0.0
var heard := Vector3.INF # the sound the heap goes for when the heap is blind
var quiet_for := 0.0
var touched_part := -1
var from_hole := Vector3.ZERO
var tall := 1.75 # how high the heap can stand up out of the grave: part of the heap has to stay in
var ending := -1.0
var lamp := OmniLight3D.new()
var beat := 0.0
var sturdy := 1.0 # how well the heap's back holds together
var first_count := 1 # links the heap began with
var smeared := Vector3.INF
var braced := 0.0 # seconds in which the heap can't be thrown back again
var known := false # the player has been told that the heap can't see
var stuck_for := 0.0
var missing := false # a piece came off that the heap doesn't know of
var strode := 0.0 # rounds the heap's legs have gone
var next_run := 1.1 # seconds until the heap attacks the player
var goes_in := 0.0 # seconds in which the heap comes straight at the player, to strike
var round_you := 1.0 # which way the heap circles
var room_for := [false, false, false] # the floor goes on to the heap's left and right, and straight up to the player
var cranes := 0.0 # how far what stands up is turned towards you
var guards := 0.0 # seconds the heap still holds the arms up as a guard
var struck_you := false # in this run
var drums := 0.0
var gone_by := 0.0 # how fast the heap really goes
var gone_from := Vector3.ZERO
var last_spot := Vector3.ZERO

func _ready() -> void:
	add_to_group("enemies")
	giant = true
	crawling = true # the heap is as low as crawling zombies are
	slams = true
	points = GIANTS[kind].points
	throat = 0.62
	if not plan:
		plan = arena.rest.recipes.get(tag, [])
	if not plan:
		plan = Rest.arrange(Rest.scraps(randi_range(11, 17)))
	ground = position.y
	rising = COMES.bursts
	collision_layer = 0
	collision_mask = Arena.SOLID | Arena.FENCE
	hull.shape = SphereShape3D.new()
	hull.shape.radius = 0.36
	hull.position.y = 0.4
	add_child(hull)
	skin = Arena.flesh.duplicate()
	skin.emission = Color("ff5040")
	skin.emission_energy_multiplier = 0
	body.top_level = true
	add_child(body)
	build()
	max_health = maxi(int(sum()), 1)
	health = max_health
	damage = mini(12 + arena.wave / 2, 25)
	lamp.light_color = GREEN
	lamp.omni_range = 4.5
	lamp.light_energy = 0
	body.add_child(lamp)
	from_hole = position
	way = ((arena.player.position - position) * Vector3(1, 0, 1)).normalized()
	if way == Vector3.ZERO:
		way = Vector3.FORWARD
	for turned: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.4, -2.4, PI]: # somewhere there's room for the heap to come down
		var to := way.rotated(Vector3.UP, turned)
		if arena.is_roof(position + to * 1.9) and arena.ray(position + Vector3.UP * 0.6, position + Vector3.UP * 0.6 + to * 2.3, Arena.WORLD).is_empty():
			way = to
			break
	tall = clampf(links.reduce(func(all: float, l: Link) -> float: return all + l.long + GAP, 0.0) - 0.45, 0.7, 1.8)
	coil_up()
	place(1.0 / 60)

# --- What the heap is made of ---

func build() -> void:
	add({what = ["walker", 0, "chest"], size = Vector3.ONE * 0.1, dims = Vector3i.ONE, solid = PackedByteArray([0]), paint = PackedColorArray([Color.BLACK]), full = 1, root = Vector3.ZERO, hinge = Vector3.ZERO, big = 1.0, shape = null}, -1)
	var back: Array = plan[0][1]
	var tough := how_tough() * (1 + 0.05 * maxi(back.size() - 4, 0)) * sturdy
	var skull_bones: Array = plan[3][1]
	if skull_bones:
		add(skull_bones[0][0], 2)
	else:
		add(pieces[0], 0)
		pieces[1].gone = true
	for k in back.size():
		var l := Link.new()
		l.bone = back[k][0]
		l.i = add(l.bone, links[-1].i if links else 0)
		var box := Gore.bounds(l.bone)
		l.long = maxf(box.size.y * l.bone.big, 0.16) * (1.35 if Rest.name_of(l.bone) not in ["chest", "hips"] else 1.0) # a back made of arms and legs is stretched, or the back would be a ball
		l.wide = box.size.x * l.bone.big
		l.thick = box.size.z * l.bone.big
		l.strength = lerpf(STRONG.front, STRONG.back, float(k) / maxi(back.size() - 1, 1)) * tough * (1.25 if Rest.name_of(l.bone) == "chest" else 1.0)
		part_of[l.i] = l
		l.shape = outline(Vector3(maxf(l.wide, 0.4) + 1.0, 0.95, l.long + 0.35))
		if k > 0:
			sew(l.i, Vector3(box.get_center().x, box.end.y, box.get_center().z), Vector2(box.size.x, box.size.z) / 2 * 0.8)
			gut(l, box)
		links.append(l)
	first_count = links.size()
	grow()
	# Heads: one in front, one on the heap's back, one behind, and the other heads on the flanks. With enough heads the heap has no blind side.
	for k in skull_bones.size():
		var s := Skull.new()
		s.bone = skull_bones[k][0]
		s.i = 1 if k == 0 else add(s.bone, 0)
		var j: int = [0, 1, links.size() - 1, 2, 3, 1][k]
		s.link = links[clampi(j, 0, links.size() - 1)]
		pieces[s.i].on = s.link.i
		var side := 1.0 if k % 2 else -1.0
		s.on = [Vector3(0, s.link.long * 0.5 + 0.1, 0.07), Vector3(side * 0.08, 0.05, s.link.thick * 0.5 + 0.17), Vector3(0, -s.link.long * 0.5 - 0.12, 0.08), Vector3(side * (s.link.wide * 0.5 + 0.1), 0, 0.06), Vector3(side * (s.link.wide * 0.5 + 0.1), 0, 0.06), Vector3(side * (s.link.wide * 0.5 + 0.1), 0.08, 0.1)][k]
		s.way = [Vector3(0, 1, 0.1), Vector3(side * 0.7, 0.2, 0.6), Vector3(0, -1, 0.3), Vector3(side, 0.2, 0.1), Vector3(side, -0.1, 0.1), Vector3(side, 0.3, 0.3)][k]
		s.strength = STRONG.head * tough
		s.link.heads.append(s)
		skulls.append(s)
		part_of[s.i] = s
		eyes.append_array(Rest.light_eyes(pieces[s.i].mesh, s.bone, Color("2cf060")))
		sew(s.i, Vector3(0, -s.bone.size.y / 2 + 0.03, 0), Vector2(0.13, 0.13))
	own = pieces.size()

# Legs all along the heap, left and right in turn, then the arms that are left over. The first two arms reach for the player, or four of many.
func grow() -> void:
	var legs: Array = plan[1][1]
	var arms: Array = plan[2][1].duplicate()
	var many := links.size()
	if not many: # nothing to hang on
		return
	var ahead := mini(arms.size(), 4 if arms.size() > 6 else 2)
	for k in ahead:
		seat(arms.pop_front(), links[0] if k < 2 or many < 2 else links[1], (k % 2) * 2 - 1.0, 0.2, true)
	var seats := []
	for turn in 3:
		for j in range(mini(1, many - 1), many):
			seats.append([links[j], ((j + turn) % 2) * 2 - 1.0, [0.0, 0.0, 0.34][turn] * (1.0 if j % 2 else -1.0)])
	for one: Array in legs + arms:
		if not seats:
			seats.append([links[randi() % many], [-1.0, 1.0].pick_random(), randf_range(-0.4, 0.4)])
		var s: Array = seats.pop_front()
		seat(one, s[0], s[1], s[2], false)

func seat(bones: Array, on: Link, side: float, along: float, front: bool) -> void:
	var g := Grown.new()
	var own_bones := []
	for k in bones.size():
		var i := add(bones[k], on.i if k == 0 else pieces.size() - 1)
		own_bones.append(pieces[i])
		part_of[i] = g
		if k == 0:
			g.i = i
	g.limb = Limb.new(own_bones)
	g.link = on
	g.side = side
	g.along = along
	g.front = front
	g.strength = (STRONG.limb if bones.size() > 1 else STRONG.stub) * how_tough() * bones[0].big
	on.limbs.append(g)
	limbs.append(g)
	sew(g.i, bones[0].hinge - Vector3.UP * (g.limb.gap + 0.02), Vector2(bones[0].size.x, bones[0].size.z) / 2)

# Zombies die of what the zombies lose, so no player notices how much health zombies have on floor 100. The heap has to be shot through.
func how_tough() -> float:
	var tough := toughness(arena.wave)
	return minf(tough, 4) + maxf(tough - 4, 0) * 0.25

func add(bone: Dictionary, on: int) -> int:
	var p := bone.duplicate()
	var m := MeshInstance3D.new()
	m.mesh = bone.get("shape")
	m.material_override = skin
	body.add_child(m)
	p.merge({mesh = m, node = m, home = body, at = Vector3.ZERO, on = on, mass = 5.0, bend = 0.5}, true)
	if on < 0:
		p.erase("on")
	if p.has("undrawn"): # the piece's holes are new
		p.erase("undrawn")
		Gore.dress(m, p, p.cells)
	pieces.append(p)
	return pieces.size() - 1

# What's between two links: something red and wet that isn't thick enough.
func gut(l: Link, box: AABB) -> void:
	for k in 3:
		var size_of := Vector3(box.size.x * [0.5, 0.3, 0.62][k], GAP * 2.6, box.size.z * [0.55, 0.8, 0.3][k]) / Vector3(1, l.bone.big, 1)
		var m := Arena.mesh_box(size_of.snappedf(0.02).max(Vector3.ONE * 0.04), Arena.matte(Color(["7a1414", "4a0c10", "a03a34"][k])), Vector3(box.get_center().x, box.end.y + GAP * 0.4 / l.bone.big, box.get_center().z) + Vector3(0.03 * (k - 1), 0, 0.02 * (1 - k)))
		m.rotation.y = 0.2 * (k - 1)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pieces[l.i].mesh.add_child(m)

# Green thread round a seam, as one mesh to draw. A few sizes of thread, drawn wider or narrower to fit.
func sew(i: int, at: Vector3, around: Vector2) -> void:
	var m := MeshInstance3D.new()
	var wide: float = ROUNDS.filter(func(r: float) -> bool: return r >= maxf(around.x, around.y) * 0.8 or r == ROUNDS[-1])[0]
	m.mesh = thread(wide)
	m.scale = Vector3(maxf(around.x, 0.04) / wide, 1, maxf(around.y, 0.04) / wide)
	m.position = at
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pieces[i].mesh.add_child(m)

const ROUNDS := [0.1, 0.2, 0.36] # metres from the middle of the thread

static func thread(wide: float) -> Mesh:
	if wide not in stitches:
		var root := Node3D.new()
		var many := roundi(4 + wide * 24)
		for k in many:
			var a := k * TAU / many
			var out := Vector2(cos(a), sin(a))
			out *= (wide + 0.006) / maxf(absf(out.x), absf(out.y)) # round a block
			var one := Arena.mesh_box(Vector3(0.02, 0.1 + 0.03 * (k % 3), 0.02), Arena.glow(GREEN, 0.9), Vector3(out.x, 0, out.y))
			one.rotation = Vector3(0, -a, 0.55 if k % 2 else -0.45)
			root.add_child(one)
		stitches[wide] = Arena.merge(root).mesh
		root.free()
	return stitches[wide]

# While loading, so that no thread has to be made when the heap climbs out.
static func make_thread() -> void:
	ROUNDS.map(thread)

# What a shot meets first: roomy, because the heap's arms and legs stick out of the outline.
func outline(size_of: Vector3) -> AnimatableBody3D:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.top_level = true
	b.collision_layer = Arena.ENEMY
	b.collision_mask = 0
	b.set_meta("zombie", self)
	b.set_meta("outline", true)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size_of
	b.add_child(shape)
	add_child(b)
	return b

func sum() -> float:
	var all := 0.0
	for l in links:
		all += maxf(l.strength, 0)
	for g in limbs:
		all += maxf(g.strength, 0)
	for s in skulls:
		all += maxf(s.strength, 0)
	return all

func legs_left() -> int:
	return limbs.filter(func(g: Grown) -> bool: return not g.limb.arm).size()

# Arms in front.
func hands_left() -> int:
	return limbs.filter(func(g: Grown) -> bool: return g.front).size()

func is_blind() -> bool:
	return skulls.is_empty()

# As fast as the limbs that carry the heap.
func fastest() -> float:
	var legs := legs_left()
	var walks := limbs.size() - legs
	return clampf(1.25 + 0.42 * legs + 0.2 * walks - 0.05 * links.size(), 0.7, 5.5) * (1.22 if fury > 0 else 1.0) * (0.45 if slow > 0 else 1.0) * (1 + frenzy * 0.3)

# And when the heap runs at the player.
func rush() -> float:
	return clampf(5.4 + 0.5 * legs_left(), 5.6, 8.2) * (0.45 if slow > 0 else 1.0)

# With nothing but legs.
func tramples() -> bool:
	return skulls.is_empty() and hands_left() == 0 and legs_left() > 0

func reach_out() -> float:
	return 1.35 + 0.42 * mini(hands_left(), 3)

# --- The heap's trail ---

func coil_up() -> void:
	trail.clear()
	falls.clear()
	under.clear()
	for k in 60:
		trail.append(from_hole + Vector3.DOWN * (2.0 + k * 0.12))
		falls.append(-1.0)
		under.append(-INF)

func leave_trail(front: Vector3, floor_y: float) -> void:
	if trail and trail[0].distance_to(front) < 0.07:
		return
	trail.push_front(front)
	falls.push_front(0.0 if front.y > floor_y + 0.12 else -1.0)
	under.push_front(floor_y)
	if trail.size() > 190:
		trail.pop_back()
		falls.pop_back()
		under.pop_back()

# What was in the air comes down.
func sag(delta: float) -> void:
	for k in trail.size():
		if falls[k] < 0:
			continue
		falls[k] += 16 * delta
		trail[k].y -= falls[k] * delta
		if trail[k].y <= under[k]:
			trail[k].y = under[k]
			falls[k] = -1.0

# Points on the heap's trail this far behind the front, for a list of distances that only grows.
func along_trail(fars: PackedFloat32Array) -> PackedVector3Array:
	var found := PackedVector3Array()
	var from := front_at()
	var gone := 0.0
	var k := 0
	for far in fars:
		if far <= 0:
			found.append(from + way * -far)
			continue
		while k < trail.size():
			var step := from.distance_to(trail[k])
			if gone + step >= far:
				break
			gone += step
			from = trail[k]
			k += 1
		if k < trail.size():
			found.append(from.move_toward(trail[k], far - gone))
		else: # the trail ends here
			var back := (from - trail[-3]).normalized() if trail.size() > 3 and from.distance_to(trail[-3]) > 0.01 else -way
			found.append(from + back * (far - gone))
	return found

var lifted := Vector3.ZERO # the heap's front, off the floor, while the heap comes out of the ground

func front_at() -> Vector3:
	return position + lifted

# --- Where every piece of the heap is ---

# What's gone already when a friend joins late.
func vanish(piece: Dictionary) -> void:
	super(piece)
	missing = true

func forget() -> void:
	missing = false
	for l in links.duplicate():
		if pieces[l.i].has("gone"):
			for g in l.limbs:
				limbs.erase(g)
			for s in l.heads:
				skulls.erase(s)
			l.shape.queue_free()
			links.erase(l)
	for g in limbs.duplicate():
		if pieces[g.i].has("gone"):
			limbs.erase(g)
			g.link.limbs.erase(g)
	for s in skulls.duplicate():
		if pieces[s.i].has("gone"):
			skulls.erase(s)
			s.link.heads.erase(s)

func place(delta: float) -> void:
	if missing:
		forget()
	beat += delta * (1.5 + pace * 1.6)
	gone_by = lerpf(gone_by, (position - gone_from).slide(Vector3.UP).length() / maxf(delta, 0.001) if gone_from.distance_to(position) < 1 else 0.0, 0.25)
	gone_from = position
	gait = lerpf(0.42, 0.66, clampf((gone_by - 1) / 4, 0, 1)) if gone_by > 0.45 else 0.0
	if gait > 0:
		strode += gone_by * delta * (1 - gait) / STRIDE
	var fars := PackedFloat32Array()
	var far := 0.0
	var tight := lerpf(1.0, 0.6, squeezed)
	var gap := lerpf(GAP, 0.0, squeezed)
	for j in links.size():
		var half := links[j].long * tight / 2
		if j > 0:
			far += half + links[j - 1].long * tight / 2 + gap
		fars.append_array([far - half, far + half])
	var on := along_trail(fars)
	var faces := 0.0 # the standing front looks at the player, wherever the rest of the heap is going
	if rear > 0.15 and links and act in ["hunts", "rears", "strikes", "holds"] and not (is_blind() and not heard.is_finite()):
		var to_you := (eyes_of_prey() - links[0].at) * Vector3(1, 0, 1)
		faces = clampf(way.signed_angle_to(to_you.normalized(), Vector3.UP), -2.1, 2.1) if to_you.length() > 0.2 else 0.0
	cranes = lerpf(cranes, faces, 1 - exp(-7 * delta))
	var in_air := limbs.filter(func(g: Grown) -> bool: return g.limb.u < 1).size()
	var room := 9.0 # the heap's face comes up to the player's face, and never into the player's face
	if lunges > 0 and links:
		room = maxf(((eyes_of_prey() - position) * Vector3(1, 0, 1)).length() - links[0].long * 0.5 - 0.62, -0.5)
	for j in links.size():
		var l := links[j]
		var a := on[j * 2]
		var b := on[j * 2 + 1]
		var ahead := (a - b).normalized() if a.distance_to(b) > 0.005 else way
		l.base = (a + b) / 2
		var buried := in_earth(l.base.y)
		# A link stands as high as the limbs that hold the link up, and comes down hard when the limbs let go.
		var held := 0.0
		for k in range(maxi(j - 1, 0), mini(j + 2, links.size())):
			for g in links[k].limbs:
				if g.limb.u >= 1 and not (g.front and act in ["rears", "strikes", "holds"]):
					held = maxf(held, (0.52 if not g.limb.arm else 0.44) * (1.0 if k == j else 0.88) * minf(g.limb.long() / 0.62, 1.15))
		var lies := l.thick * 0.5 + 0.02
		var to := maxf(held, lies) + sin(beat * 2.0 - j * 0.9) * 0.032 * minf(pace, 2) + squeezed * (0.26 if j % 2 else 0.04)
		l.rises += ((to - l.high) * (90.0 if held > 0 else 60.0) - l.rises * 11) * delta
		l.high = maxf(l.high + l.rises * delta, lies * 0.8)
		if act == "heaves": # the heap pumps, all along
			l.high = maxf(l.high, lies) + maxf(sin(t * 8.5 - j * 0.7), 0) * 0.05 * minf(t * 3 + 1, 1)
		if buried:
			l.high = lies
		l.knocks += (-l.knocked * 130 - l.knocks * 12) * delta
		l.knocked += l.knocks * delta
		var out := Vector3.UP - ahead * ahead.y
		out = out.normalized() if out.length() > 0.08 else -way.slide(ahead).normalized()
		var sway := sin(beat - j * 0.75) * 0.08 * clampf(pace, 0.2, 1.6) * float(not buried)
		l.frame.y = ahead
		l.at = l.base + (out if act == "rises" or in_flight() else Vector3.UP) * l.high + ahead.cross(Vector3.UP) * sway + l.knocked
	# The heap's front stands up on the links behind, each link on the next, steeper the further up.
	for j in range(mini(links.size() - 2, 2) if rear > 0.01 else -1, -1, -1):
		var l := links[j]
		var below := links[j + 1]
		var flat := ((l.at - below.at) * Vector3(1, 0, 1)).normalized()
		var steep := minf(rear * [1.0, 0.95, 0.6][j], 1.05) * 1.48
		var stood := below.at + (flat * cos(steep) + Vector3.UP * sin(steep)) * ((l.long + below.long) * tight / 2 + gap * 0.8) + l.knocked * 0.5
		l.at = l.at.lerp(stood, minf(rear * 5, 1))
	if lunges > 0.01: # and the front is thrown at the player, and takes along what hangs on the front
		for j in links.size():
			var l := links[j]
			l.at += way * minf(([1.0, 0.7, 0.35, 0.1][mini(j, 3)] as float) * lunges * 1.05, room - j * 0.4)
			if j > 0:
				var off := links[j - 1].at - l.at
				var most := (l.long + links[j - 1].long) * tight / 2 + gap
				if off.length() > most:
					l.at += off * (1 - most / off.length())
	for j in links.size():
		var l := links[j]
		var buried := in_earth(l.base.y)
		var ahead := l.frame.y
		if rear > 0.01 and links.size() > 1:
			var along := links[maxi(j - 1, 0)].at - links[mini(j + 1, links.size() - 1)].at
			ahead = ahead.lerp(along.normalized() + Vector3.UP * (0.8 if j == 0 else 0.0) * rear * (1 - lunges), minf(rear * 3, 1)).normalized()
		var out := Vector3.UP - ahead * ahead.y
		out = out.normalized() if out.length() > 0.08 else -way.slide(ahead).normalized()
		var right := ahead.cross(out).normalized()
		var tilt := 0.0
		for g in l.limbs:
			tilt += g.side * float(g.limb.u < 1) * 0.13
		l.roll = lerpf(l.roll, tilt + sin(beat - j * 0.75 + 1) * 0.07, 1 - exp(-9 * delta))
		l.frame = Basis(right, ahead, out) * Basis(Vector3.UP, l.roll + twist * (1 - j * 0.04))
		if absf(cranes) > 0.01 and j < 3:
			var about := Basis(Vector3.UP, cranes * [1.0, 0.6, 0.22][j] * minf(rear * 2, 1))
			l.frame = about * l.frame
			right = about * right
			out = about * out
			ahead = about * ahead
		if delta > 0:
			l.speed = l.speed.lerp((l.at - l.was) / delta, 0.35).limit_length(14)
		l.was = l.at
		var box := Gore.bounds(l.bone)
		var m: MeshInstance3D = pieces[l.i].mesh
		m.transform = Transform3D(l.frame * (l.bone.big as float), l.at - l.frame * box.get_center() * l.bone.big)
		m.visible = not in_earth(l.at.y + 0.5)
		l.shape.global_transform = Transform3D(Basis(right, out, -ahead), l.at + out * 0.05 + ahead * (0.25 if j == 0 else 0.0))
		for g in l.limbs:
			move_limb(g, j, in_air, buried, delta)
			for bone: Dictionary in g.limb.bones:
				bone.mesh.visible = m.visible
	for s in skulls:
		turn_head(s, delta)
	# From nine to twenty-one beats a second over the warning, ending on the first stride.
	if act == "paws" and limbs and drum_beats(t) != drum_beats(t - delta):
		var foot: Grown = limbs.pick_random()
		arena.rest.sounds("palm_roll" if foot.limb.arm else "sole_roll", foot.limb.tip, randf_range(0.85, 1.25), -3 + 7 * minf(t, 1))
	if links and act == "hunts" and smeared.distance_to(links[-1].base) > 0.34: # what the heap drags behind is wet
		smeared = links[-1].base
		arena.rest.smear(smeared, (links[-1].frame.y * Vector3(1, 0, 1)).normalized() if absf(links[-1].frame.y.y) < 0.9 else way, 0.3)
	if links:
		pieces[0].mesh.position = links[0].at
		lamp.position = links[mini(1, links.size() - 1)].at + Vector3.UP * 0.5
	lamp.light_energy = lerpf(lamp.light_energy, (0.8 if fury <= 0 and act != "paws" else 2.2) * (0.85 + 0.15 * sin(beat * 3)) if act != "rises" or t > COMES.bursts else 0.0, 0.15)

# Whether that height is still under the ground: only while the heap climbs out. Later the heap may be anywhere, also under a rig.
func in_earth(high: float) -> bool:
	return act == "rises" and high < ground - 0.25

# The heap's front is up, and the arms are free.
func stands_up() -> bool:
	return act == "hunts" and rear > 0.3

# The heap has no idea where the player is, and reaches about for the player.
func feels() -> bool:
	return act == "hunts" and skulls.is_empty() and not heard.is_finite()

func in_flight() -> bool:
	return act == "flies"

func move_limb(g: Grown, j: int, in_air: int, buried: bool, delta: float) -> void:
	var l := g.link
	var limb := g.limb
	var right := l.frame.x
	var ahead := (l.frame.y * Vector3(1, 0, 1)).normalized() if absf(l.frame.y.y) < 0.98 else way
	var flat := ahead.cross(Vector3.UP)
	var root := l.at + l.frame * Vector3(g.side * maxf(l.wide * 0.44, 0.05), g.along * l.long, -l.thick * 0.22)
	var out := flat * g.side
	if buried or in_flight() or act == "rises" and l.base.y > ground + 0.6 and not g.front or not g.front and l.at.y - l.base.y > limb.long() * 1.1 and rear > 0.1: # nothing to stand on: the limbs claw at the air
		limb.spot = Vector3.INF
		var wild := Vector3(sin(beat * 5 + g.seed), sin(beat * 6.1 + g.seed * 2) * 0.7, cos(beat * 4.3 + g.seed * 3))
		limb.tip = limb.tip.lerp(root + (right * g.side * 0.9 + l.frame.y * 0.35 + wild * 0.45).normalized() * limb.long() * 0.8, 0.3)
		if buried:
			limb.tip = root + (right * g.side * 0.3 - l.frame.y).normalized() * limb.long() * 0.8
		limb.pose(root, limb.tip, l.frame.z + right * g.side * 0.5)
		return
	if g.front and (act in ["rears", "strikes", "holds", "rises"] or stands_up() or feels()):
		limb.spot = Vector3.INF
		limb.tip = limb.tip.lerp(grasps(g, root, out), 1 - exp(-delta * (13.0 if act != "strikes" else 30.0)))
		limb.pose(root, limb.tip, Vector3.UP * 0.3 + out * 0.9 - ahead * 0.2)
		return
	# Planted. When the heap stands about, a limb lifts when the hand or foot is too far from where the hand or foot belongs, but never next to a limb that is in the air already.
	var speed := l.speed * Vector3(1, 0, 1)
	var goes := speed.limit_length(1)
	var slack := 0.3 * limb.long()
	limb.takes = clampf(0.3 - speed.length() * 0.028, 0.13, 0.3)
	limb.high = 0.24 if not g.front else 0.42
	var home := l.base + out * (l.wide * 0.44 + limb.long() * (0.52 if not limb.arm else 0.55)) + ahead * g.along * l.long
	if g.front:
		home = l.base + out * (l.wide * 0.4 + 0.1) + ahead * (l.long * 0.5 + limb.long() * 0.4)
	home.y = l.base.y
	var down := false
	if gait > 0: # a wave that runs along the heap from front to back, left and right in turn
		var secs := STRIDE / (1 - gait) / maxf(gone_by, 0.4)
		down = limb.tread(arena, home, speed, fposmod(strode - j * 0.21 + (0.5 if g.side > 0 else 0.0) + (0.25 if g.along else 0.0), 1), gait, secs, STRIDE * limb.long() / 0.64, delta)
	else:
		var beside := l.limbs.any(func(o: Grown) -> bool: return o != g and o.limb.u < 1)
		down = limb.walk(arena, home, goes * slack * 0.95, speed, slack, not beside and in_air < maxi(ceili(limbs.size() * 0.42), 1), delta)
	if act == "paws" and limb.spot.is_finite(): # all limbs drum on the spot, each limb in a different rhythm
		limb.tip = limb.spot + Vector3.UP * maxf(sin(clock * 27 + g.seed * 5), 0) * 0.17 * limb.big
	if down:
		touches_down(g)
	limb.pose(root, limb.tip, Vector3.UP + out * 0.6 - goes * 0.2)

# Where the arms in front go: up and open, down on you, or round you.
func grasps(g: Grown, root: Vector3, out: Vector3) -> Vector3:
	var long := g.limb.long()
	var prey := eyes_of_prey()
	var wild := Vector3(sin(clock * 9 + g.seed), sin(clock * 11 + g.seed * 2), cos(clock * 8 + g.seed)) * 0.09
	match act:
		"hunts" when stands_up():
			var front := (links[0].frame.z * Vector3(-1, 0, -1)).normalized() if links and absf(links[0].frame.z.y) < 0.95 else way # the front's belly is towards the player
			if guards > 0 and links.size() > 1: # crossed, in front of the thin place under the heap's chest
				return links[0].at.lerp(links[1].at, 0.62) + front * 0.42 - front.cross(Vector3.UP) * g.side * 0.16 + wild
			var opens := sin(clock * 1.9 + g.seed)
			return root + (out * (0.75 + 0.2 * opens) + front * 0.75 + Vector3.UP * (0.12 + 0.35 * sin(clock * 2.7 + g.seed * 2))).normalized() * long * 0.93 + wild * 0.5
		"hunts": # along the floor in front of the heap, from side to side
			var over := sin(clock * 2.6 + g.seed)
			return root + (way * (1.1 - 0.4 * absf(over)) + way.cross(Vector3.UP) * (over * 0.9 + g.side * 0.25) + Vector3.DOWN * (0.45 - 0.2 * maxf(sin(clock * 5.2 + g.seed), 0))).normalized() * long * 0.94
		"rises":
			if t < COMES.up: # over the edge, and up
				return from_hole + out * 0.55 + way * 0.35 + Vector3.UP * 0.05 if t > COMES.bursts * 0.75 else root + Vector3.UP * long
			if t < COMES.looks:
				return root + (out * 0.9 + Vector3.UP * 0.5 + way * 0.4).normalized() * long * 0.95 + wild
			return root + (way * 0.8 + out * 0.4 + Vector3.DOWN * 0.7).normalized() * long
		"rears":
			return root + (out * 0.95 + Vector3.UP * (0.35 + 0.5 * t / REARS) + way * 0.35).normalized() * long * 0.96 + wild
		"holds": # one hand on each of the player's shoulders, where the player can see the hands
			var me: Node3D = arena.player
			var to_heap := (position - prey) * Vector3(1, 0, 1)
			var you: Vector3 = prey + to_heap.normalized() * 0.3 + to_heap.normalized().cross(Vector3.UP) * g.side * 0.27 + Vector3.DOWN * 0.27 if lives_here() else prey + Vector3.DOWN * 0.4
			return you + wild * 0.4 + (me.velocity * 0.03 if lives_here() else Vector3.ZERO)
	var to := (prey + Vector3.DOWN * 0.35 - root)
	return root + to.limit_length(long * 0.98) + out * 0.08

func warn_of_rush() -> void:
	cries("heap_warn" if skulls else "heap_coil", links[0].at, 1.0, 3)

func drum_beats(seconds: float) -> int:
	return int(seconds * (9.0 + 6.0 * seconds / RUSH.paws))

func touches_down(g: Grown) -> void:
	if g.link.shape and position.distance_squared_to(arena.player.position) < (900 if pace > 4 else 300): # from far off when the heap runs
		if limbs.find(g) % 2 == 0 or act == "gallops":
			arena.rest.sounds("palm_roll" if g.limb.arm else "sole_roll", g.limb.spot, randf_range(0.75, 0.95) + 0.2 * float(act == "gallops"), -7 + 6 * float(act == "gallops"))
		if g.link.limbs.size() < 3:
			g.link.rises -= 0.5

# Each head looks at the player, as far as the head's neck allows.
func turn_head(s: Skull, delta: float) -> void:
	var l := s.link
	var at := l.at + l.frame * s.on
	var rests := (l.frame * s.way).normalized()
	var to := (eyes_of_prey() - at).normalized()
	var look := to if to.angle_to(rests) < 1.5 else rests.slerp(to, 0.3) if to.dot(rests) > -0.95 else rests
	if act == "rises" and t < COMES.up:
		look = (Vector3.UP + rests * 0.5).normalized()
	var up := l.frame.z if absf(look.dot(l.frame.z)) < 0.95 else l.frame.y
	var want := (Basis.looking_at(look, up) * Basis(Vector3.BACK, sin(s.seed * 7) * 0.7)).get_rotation_quaternion()
	var snaps := pow(maxf(sin(clock * 7.3 + s.seed * 3) * sin(clock * 2.9 + s.seed), 0), 2) * (0.5 if act != "rears" else 1.0)
	s.turn = s.turn.slerp(want, 1 - exp(-delta * 8))
	var m: MeshInstance3D = pieces[s.i].mesh
	m.transform = Transform3D(Basis(s.turn * Quaternion(Vector3.RIGHT, 0.45 * snaps)) * (s.bone.big as float), at + look * 0.1 * snaps)
	m.visible = not in_earth(at.y + 0.35)

# --- Every step ---

# Sounds that only the machine that moves the heap knows of, and every player should hear.
func cries(sound: String, at: Vector3, pitch := 1.0, louder := 0.0) -> void:
	if sound in arena.Coop.SPOKEN or sound in Arena.Sfx.Foley.calls: # `play` tells the friends about such a sound already
		arena.play(sound, at, pitch, louder)
	else:
		arena.play_for_all(sound, at, pitch, louder)

func begin(what: String) -> void:
	act = what
	t = 0.0

func now(before: float, when: float) -> bool:
	return before < when and t >= when

func _physics_process(delta: float) -> void:
	if ending >= 0:
		comes_apart(delta)
		return
	clock += delta
	if not links: # nothing is left of the heap, and no player could ever kill a heap without links
		health = 0
		arena.only_here(die)
		return
	if position.y < ground - FALL and act != "rises":
		arena.hud.announce("OFF THE ROOF")
		arena.only_here(die)
		return
	if frozen > 0:
		frozen -= delta
		if frozen <= 0:
			tint()
		velocity = Vector3(0, velocity.y - 18 * delta, 0)
		move_and_slide()
		return
	slow = maxf(slow - delta, 0)
	fury = maxf(fury - delta, 0)
	again -= delta
	attack -= delta
	next_fling -= delta
	braced -= delta
	goes_in -= delta
	guards -= delta
	harks = maxf(harks - delta, 0)
	lost = maxf(lost - delta, 0)
	cold = maxf(cold - delta * 0.08, 0)
	var before := t
	t += delta * (0.6 if slow > 0 else 1.0)
	call(act, before, delta)
	if ending >= 0 or is_queued_for_deletion():
		return
	leave_trail(front_at(), position.y)
	if act != "rises":
		sag(delta)
	place(delta)
	in_your_way()
	rotation.y = atan2(-way.x, -way.z)
	groan -= delta
	if groan <= 0 and act != "rises":
		groan = randf_range(2.2, 4.6)
		if skulls:
			cries("heap_chorus" if skulls.size() > 1 else "heap_groan", links[0].at, randf_range(0.75, 0.95))
		else:
			cries("heap_air", links[0].at, randf_range(0.6, 0.8), 3)

# The player can't walk through the heap's back.
func in_your_way() -> void:
	var p = arena.player
	if p.suit or p.down or p.dodging > 0 or act in ["rises", "strikes", "holds", "gallops", "flies"] or p.position.distance_squared_to(position) > 90:
		return
	for l in links:
		var off: Vector3 = (p.position - l.at) * Vector3(1, 0, 1)
		if absf(p.position.y - l.base.y) < 0.9 and off.length() < 0.66 and off.length() > 0.02:
			var out := off.normalized()
			p.velocity += out * (maxf(-p.velocity.dot(out), 0) + 0.8)

# First the heap's arms, over the edge of the grave. Then the whole front stands up out of the grave, sees the player, and comes down on the floor.
func rises(before: float, _delta: float) -> void:
	shows_rise(before)
	rising = maxf(COMES.bursts - t, 0)
	var goes := way
	var here := Vector3.ZERO
	if t < COMES.bursts:
		here = Vector3.DOWN * lerpf(1.8, 0.5, smoothstep(0, COMES.bursts, t))
	elif t < COMES.up:
		here = Vector3.UP * lerpf(-0.5, tall, smoothstep(COMES.bursts, COMES.up, t))
	elif t < COMES.looks:
		var u := (t - COMES.up) / (COMES.looks - COMES.up)
		here = Vector3.UP * (tall + 0.12 * sin(u * 9)) + goes * 0.25 * u + goes.cross(Vector3.UP) * sin(u * 7) * 0.12
	else:
		var u := clampf((t - COMES.looks) / (COMES.slams - COMES.looks), 0, 1)
		here = Vector3.UP * tall * (1 - u * u) + goes * lerpf(0.25, 0.4 + tall * 0.85, sin(u * PI / 2))
	position = from_hole + here * Vector3(1, 0, 1)
	lifted = Vector3.UP * here.y
	if t >= COMES.slams:
		lifted = Vector3.ZERO
		position = Limb.ground(arena, position)
		velocity = Vector3.ZERO
		begin("hunts")
		attack = 0.9
		next_fling = 1.6
		if lives_here():
			does("slams", position, way, 1.0)

# What everybody sees and hears of that.
func shows_rise(before: float) -> void:
	if before <= 0.02 and t > 0:
		arena.play("grave_buckles", from_hole)
		if not arena.rest.named: # while there's only earth to see. The letters are gone when the heap stands there and looks at the player
			arena.rest.named = true
			arena.hud.announce("THE REST OF THE DEAD" + ("\nshoot the heap in two" if arena.hud.learnt("heap") < 3 else ""))
			arena.hud.learn.call("heap")
		arena.player.shake = maxf(arena.player.shake, 0.5)
	for k in 4:
		if now(before, 0.15 + k * 0.2):
			arena.dig(from_hole + Vector3(randfn(0, 0.2), 0.15, randfn(0, 0.2)), 0.8 + k * 0.35)
	if now(before, COMES.bursts):
		arena.dig(from_hole + Vector3.UP * 0.2, 3.2)
		arena.spray(from_hole + Vector3.UP * 0.5, Vector3.UP, 3.0)
		arena.play("grave_splits", from_hole)
		arena.player.shake = maxf(arena.player.shake, 1.0)
	if now(before, COMES.up):
		arena.play("heap_wakes" if skulls else "neck_stumps", from_hole + Vector3.UP * 1.8)
		var ring = arena.burst(from_hole + Vector3.UP * 0.4, GREEN, 40, 0.05)
		ring.direction = Vector3.UP
		ring.spread = 85
		ring.slowest = 3
		ring.fastest = 8
		ring.damping = 8
		ring.gravity = -2

# After the player, by whatever way there is. As soon as the heap has the player in sight the heap stands up and goes round the player, and then the heap attacks.
func hunts(_before: float, delta: float) -> void:
	var prey: Vector3 = arena.player.position
	var goal := prey
	var there := true # the heap knows where the player is
	if is_blind():
		listens(delta)
		there = heard.is_finite()
		goal = heard if there else position + way.rotated(Vector3.UP, sin(clock * 0.9) * 0.9) * 2
	if harks > 0 or arena.over:
		there = false
	if lost > 0:
		there = false
		goal = position + stray * 3
		stray = stray.rotated(Vector3.UP, sin(clock * 0.9) * delta * 1.4 + float(is_on_wall()) * delta * 5)
	var hears := there and not (is_blind() and heard.distance_to(prey) > 2.5) # before the heap forgets the sound, below: a heap of legs once drove the player round the whole roof without a kick
	var off := (prey - position) * Vector3(1, 0, 1)
	var dist: float = off.length() - arena.player.girth
	think -= delta
	if think <= 0:
		think = 0.25
		route = arena.path(position, goal)
		sees = arena.ray(position + Vector3.UP * 0.8, prey + Vector3.UP * 1.2, Arena.WORLD).is_empty()
		var side := off.normalized().cross(Vector3.UP)
		room_for = [goes_on(-side, 2.0), goes_on(side, 2.0), sees and dist < RUSH.far and absf(goal.y - position.y) < 1 and goes_on((goal - position) * Vector3(1, 0, 1), maxf((goal - position).length() - 0.8, 1.0))]
	unseen = 0.0 if sees and not is_blind() else unseen + delta
	stuck_for = 0.0 if position.distance_to(last_spot) > 1.2 else stuck_for + delta
	if stuck_for == 0:
		last_spot = position
	if (unseen > LOST or stuck_for > 9 and position.distance_to(prey) > 4 and not (is_blind() and not there)) and not arena.over: # or the heap could hold up the next floor for ever
		if not digs():
			unseen = LOST / 2
			stuck_for = 0.0
		return
	var helpless: bool = arena.player.fall.spared() and dist < KEEPS_OFF
	var full := fastest()
	var stalks: bool = there and sees and dist < NEAR and not is_blind() and absf(prey.y - position.y) < 1.7 and links.size() > 1 and not helpless
	rear = move_toward(rear, (STANDS + 0.05 * sin(clock * 1.7)) if stalks else 0.0, delta * (1.5 if stalks else 1.0))
	if there and sees and dist < RUSH.far and not helpless:
		next_run -= delta * (1.0 if fury <= 0 else 1.7)
	var want := (goal - position) * Vector3(1, 0, 1)
	var circles: bool = stalks and goes_in <= 0 and legs_left() > 1 and dist > 2.6 and (room_for[0] or room_for[1])
	if circles: # round the player, the whole heap seen from the side
		if not room_for[int(round_you > 0)]:
			round_you = -round_you
		var to_you := off.normalized()
		want = (to_you.cross(Vector3.UP) * round_you + to_you * clampf((dist - 5.0) * 0.4 + sin(clock * 1.3) * 0.35, -0.45, 0.9)).normalized() * 2
	elif route.size() > 2: # there may be a shaft between heap and player, and the heap sees the player well enough across the shaft
		want = (arena.cell_center(route[1].x, route[1].y) - position) * Vector3(1, 0, 1)
		if want.length() < 0.7:
			route.remove_at(0)
	elif is_blind() and there and want.length() < 0.9: # the sound came from here. The heap feels about for the player
		heard = Vector3.INF
		quiet_for = 0.0
	if not circles and there and room_for[2] and dist > 3: # never straight: the heap winds, and all links follow the front
		want = want.rotated(Vector3.UP, sin(clock * 2.3) * 0.5)
	var turn := 0.0
	if want.length() > 0.05:
		turn = way.signed_angle_to(want.normalized(), Vector3.UP)
		var most := lerpf(TURNS[0], TURNS[1], clampf(pace / 5, 0, 1)) * delta
		way = way.rotated(Vector3.UP, clampf(turn, -most, most)).normalized()
	var to := full
	if harks > 0 or arena.over or helpless:
		to = 0.0
	elif is_blind() and not there: # the heap listens
		to = full * 0.22 * float(sin(clock * 1.3) > -0.2)
	elif circles:
		to = minf(full, 3.3)
	elif tramples(): # no arms to hit the player with, so the heap goes right over the player
		pass
	elif dist < 1.3 and sees and there: # any nearer and the heap would be inside the player
		to = 0.0
		if dist < 0.9:
			to = -0.8
	elif there and not sees and route.size() > 6 and legs_left() > 1: # far off the heap runs. The player hears all the feet before the player sees the heap
		to = maxf(full, rush() * 0.72)
	if absf(turn) > 1.0:
		to *= 0.4
	# The heap's weight goes on the limbs that stand, and with half the limbs in the air the heap hardly moves.
	var stands := limbs.filter(func(g: Grown) -> bool: return g.limb.u >= 1).size()
	var pushes := lerpf(0.45, 1.2, float(stands) / limbs.size()) if limbs else maxf(sin(clock * 5), 0.1)
	if legs_left() == 0 and limbs: # the heap hauls: a heave, and then nothing
		pushes = lerpf(0.15, 1.75, smoothstep(0.4, 1.0, float(stands) / limbs.size())) * (0.7 + 0.5 * sin(clock * 5.2))
	pace = move_toward(pace, to, delta * (7.0 if to < pace else 4.2))
	go(way * pace * pushes, delta)
	if next_run <= 0 and there and not helpless and not arena.over:
		var near := (goal - position).length()
		next_run = randf_range(2.6, 4.2)
		if legs_left() > 1 and room_for[2] and near > RUSH.near and randf() < (0.8 if legs_left() > 3 and not (may_hold() and goes_in < -7) else 0.4):
			begin("paws")
			warn_of_rush()
			return
		goes_in = 4.0
	if not hears or helpless or attack > 0 or arena.over:
		return
	var facing_you := way.dot(off.normalized()) if off.length() > 0.1 else 1.0
	if tramples() and dist < 1.0 and pace > 1.2 and absf(prey.y - position.y) < 1.5:
		attack = 1.5
		does("hits", position, way, minf(0.25 + legs_left() * 0.06, 0.8))
	elif dist < reach_out() + 0.35 and (facing_you > 0.55 or rear > 0.3 and facing_you > -0.3) and absf(prey.y - position.y) < 1.7 and (hands_left() or skulls):
		begin("rears")
		goes_in = 0.0
		cries("draw_breath", links[0].at, 1.0, 4)
	elif legs_left() == 0 and next_fling <= 0 and sees and dist > FLINGS.near - 1.2 * float(not limbs) and dist < FLINGS.far and facing_you > 0.8 and absf(prey.y - position.y) < 1.6:
		begin("gathers")
		cries("heap_spring", links[0].at, 1.0, 4)

# Whether there's free floor that way.
func goes_on(to: Vector3, far: float) -> bool:
	if to.length() < 0.05:
		return false
	to = to.normalized()
	for high: float in [0.35, 1.0]:
		if arena.ray(position + Vector3.UP * high, position + Vector3.UP * high + to * far, Arena.WORLD):
			return false
	for k in ceili(far / 1.4):
		var at := position + to * minf((k + 1) * 1.4, far)
		if not arena.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.6, Arena.SOLID):
			return false
	return true

# --- The heap runs at the player ---

# Down the heap goes, flat, and all feet drum on the spot. The player hears the drumming before the player knows what is coming.
func paws(_before: float, delta: float) -> void:
	face(goes_for(), 4.5 * delta)
	pace = move_toward(pace, -0.6, delta * 9)
	go(way * pace, delta)
	rear = move_toward(rear, 0.0, delta * 2.6)
	squeezed = 0.55 * smoothstep(0, RUSH.paws * 0.7, t)
	if t >= RUSH.paws:
		begin("gallops")
		struck_you = false
		cries("heap_rush", links[0].at, 1.0, 4)

# Faster than you can run, and hardly able to turn.
func gallops(_before: float, delta: float) -> void:
	var to := (goes_for() - position) * Vector3(1, 0, 1)
	var past := to.dot(way) < 0
	if not past:
		face(goes_for(), RUSH.turns * delta)
	squeezed = move_toward(squeezed, 0, delta * 5)
	rear = move_toward(rear, 0.1, delta)
	pace = move_toward(pace, rush(), delta * 30)
	var before := position
	go(way * pace, delta)
	var p = arena.player
	var near: Vector3 = (p.position - position) * Vector3(1, 0, 1)
	if not struck_you and near.length() < 1.2 + p.girth and absf(p.position.y - position.y) < 1.4:
		struck_you = true
		does("hits", position, way, minf(0.6 + legs_left() * 0.06, 1.0))
	if Engine.get_physics_frames() % 4 == 0: # and the heap doesn't go round any zombie
		for e in arena.near(position + way * 0.5, 1.2):
			if e != self and not e.boss and not e.giant and e.rising <= 0 and e.health > 0 and not e.parts and arena.is_ours(e):
				e.launch(way.rotated(Vector3.UP, randf_range(-0.7, 0.7)), 10)
	arena.smash(arena.cell_of(position + way * 0.9), way)
	if t > 0.2 and is_on_wall() and before.distance_to(position) < pace * delta * 0.45:
		does("crashes", position + way * 0.6, way, 1.0)
		begin("heaves")
		t = -0.7 # that takes longer
		squeezed = 1.0 # the links behind run into the front
		pace = 0.0
	elif t > RUSH.lasts or past and to.length() > 2.5:
		begin("heaves")

# There the heap stands, and all links pump. The player should shoot now.
func heaves(_before: float, delta: float) -> void:
	squeezed = move_toward(squeezed, 0, delta * 1.3)
	rear = move_toward(rear, 0.0, delta)
	pace = move_toward(pace, 0, delta * 11)
	go(way * pace, delta)
	if t > 0 and int((t - delta) * 2.4) != int(t * 2.4):
		cries("heap_winded" if skulls else "heap_leaks", links[0].at, randf_range(0.7, 0.8), 1)
	if t > BREATH * (0.6 if fury > 0 else 1.0):
		begin("hunts")
		attack = 0.25
		next_run = randf_range(2.2, 3.8)
		round_you = [-1.0, 1.0].pick_random()

# Where the heap thinks the player is.
func goes_for() -> Vector3:
	return arena.player.position if not is_blind() or not heard.is_finite() else heard

func face(at: Vector3, most: float) -> void:
	var off := (at - position) * Vector3(1, 0, 1)
	if off.length() > 0.1:
		way = way.rotated(Vector3.UP, clampf(way.signed_angle_to(off.normalized(), Vector3.UP), -most, most)).normalized()

func go(speed_now: Vector3, delta: float) -> void:
	velocity = Vector3(speed_now.x, velocity.y - 18 * delta, speed_now.z)
	move_and_slide()

# Up the heap goes, arms wide: get away from there, or shoot the arms that the heap is going to hit with.
func rears(_before: float, delta: float) -> void:
	face_prey(4.2 * delta)
	pace = move_toward(pace, 0.4, delta * 8)
	go(way * pace, delta)
	rear = maxf(rear, smoothstep(0, REARS * 0.8, t)) if t < REARS * 0.35 else lerpf(rear, 1.08, 1 - exp(-9 * delta)) # up, and back
	if t >= REARS:
		begin("strikes")
		cries("heap_swipe", links[0].at, 1.08)

func strikes(before: float, delta: float) -> void:
	var u := clampf(t / STRIKES, 0, 1)
	lunges = u * u
	rear = 1 - u * u * 0.75
	go(way * (3.0 if ((arena.player.position - position) * Vector3(1, 0, 1)).length() > 1.4 else 0.0), delta)
	if now(before, STRIKES * 0.8):
		var off: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
		var caught := off.length() < reach_out() + 0.3 and way.dot(off.normalized()) > 0.35 and absf(arena.player.position.y - position.y) < 1.5
		if caught and may_hold():
			takes_hold()
			return
		does("bites", links[0].at, way, float(skulls.size()) + hands_left() * 0.01)
	if t > STRIKES + 0.06:
		begin("recovers")

func recovers(_before: float, delta: float) -> void:
	lunges = move_toward(lunges, 0, delta * 3)
	rear = move_toward(rear, 0, delta * 2.4)
	pace = move_toward(pace, 0, delta * 9)
	go(way * pace, delta)
	if t > RESTS:
		lunges = 0
		rear = 0
		attack = randf_range(0.5, 1.1) if fury > 0 else randf_range(0.9, 1.8)
		begin("hunts")

func face_prey(most: float) -> void:
	face(arena.player.position, most)

# --- The heap has the player ---

func may_hold() -> bool:
	var p = arena.player
	return hands_left() >= 2 and again <= 0 and p.dodged > p.DODGE.safe and p.holds.free_for("sewn") and not p.dragged and not p.down and p.safe <= 0 and not p.god

func takes_hold() -> void:
	if not arena.player.holds.take("sewn", self): # holds.gd
		begin("recovers")
		return
	begin("holds")
	grip = HOLDS.grip
	next_bite = 0.35
	lunges = 0.45
	rear = 0.55
	cries("sewn_grip", arena.player.position + Vector3.UP, 0.8, 5)
	arena.player.neck.speed += Vector3(-2, randf_range(-1, 1), randf_range(-2, 2))
	arena.player.shake = maxf(arena.player.shake, 0.7)

# The heap's hands are on the player's shoulders and the heads go for the player. The heap turns the player round, so the player sees the heap. Shoot the arms, hit the heap, or
# tear yourself away with a dodge.
func holds(_before: float, delta: float) -> void:
	var p = arena.player
	var to_head: Vector3 = links[0].at + Vector3.UP * 0.35 - p.camera.global_position
	var turn: float = wrapf(atan2(-to_head.x, -to_head.z) - p.rotation.y, -PI, PI)
	if absf(turn) > 0.3:
		p.rotation.y += clampf(turn, -1, 1) * minf(9 * delta, absf(turn)) * arena.hud.movement.value
	p.camera.rotation.x = lerpf(p.camera.rotation.x, clampf(atan2(to_head.y, Vector2(to_head.x, to_head.z).length()), -0.3, 0.3), 1 - exp(-5 * delta * arena.hud.movement.value))
	var off: Vector3 = (p.position - position) * Vector3(1, 0, 1)
	if hands_left() < 1 or grip <= 0 or t > HOLDS.most or p.dodging > 0 or p.suit or p.down or p.fall.spared() or off.length() > reach_out() + 1.6 or arena.over:
		lets_go(true)
		return
	face_prey(6 * delta)
	rear = lerpf(rear, 0.62 + 0.06 * sin(clock * 13), 0.2)
	var to: Vector3 = position + way * 1.75 - p.position
	p.dragged = to.limit_length(1) * 3.2 * Vector3(1, 0, 1) + p.basis.x * sin(clock * 11) * 0.5 + Vector3.DOWN * 3
	pace = 0.0
	go(Vector3.ZERO, delta)
	next_bite -= delta
	if next_bite <= 0:
		next_bite = HOLDS.every
		p.neck.speed += Vector3(randf_range(1, 2), randf_range(-1.5, 1.5), randf_range(-2, 2))
		if skulls:
			lunges = 0.85
			cries("ear_bite", p.position + Vector3.UP * 1.2, 0.85, 3)
			arena.spray(p.camera.global_position - p.basis.z * 0.5, p.basis.x * randf_range(-1, 1) + Vector3.UP * 0.4, 0.7)
		p.hurt(HOLDS.hurts + 2 * skulls.size(), position)
	lunges = move_toward(lunges, 0.4, delta * 1.6)

# The player's gun, or whatever the player has, in the heap's face. Whichever way the player looks.
func beaten_off() -> void:
	if act != "holds" or not lives_here():
		return
	grip -= 1
	links[0].knocks += (links[0].at - arena.player.camera.global_position).normalized() * 4 + Vector3.UP
	arena.spray(links[0].at + Vector3.UP * 0.3, way * -1 + Vector3.UP * 0.5, 1.2)
	arena.play("skull_butt", links[0].at, 0.9, 3)
	arena.player.shake = maxf(arena.player.shake, 0.6)

func lets_go(threw := false) -> void:
	if act != "holds":
		return
	again = HOLDS.again
	begin("recovers")
	if lives_here():
		var p = arena.player
		if p.holds.on.get("sewn") == self:
			p.holds.end("sewn")
		if threw:
			p.velocity += way * 3.5 + Vector3.UP * 1.5
			cries("sewn_loose", p.position + Vector3.UP, 0.9, 3)

# What holds.gd asks of any enemy that has the player.
func let_go() -> void:
	lets_go()

func still() -> bool:
	return act == "holds" and health > 0

func hit() -> bool: # V
	var p = arena.player
	if p.weapon().stats.get("mode") == "swing" and not p.weapon().has("away"):
		p.click = p.CLICK
	elif p.blow >= p.blows.MELEE.delay:
		p.blows.swing_weapon(beaten_off)
	return true

func says() -> String:
	return "[V] Beat the heap off you"

# --- Without a leg to stand on ---

# The heap draws together, link on link, and shakes.
func gathers(_before: float, delta: float) -> void:
	face_prey(2.2 * delta)
	pace = move_toward(pace, 0, delta * 9)
	go(way * pace, delta)
	squeezed = smoothstep(0, FLINGS.gathers * 0.8, t)
	for l in links:
		l.knocked += Vector3(randfn(0, 0.004), 0, randfn(0, 0.004)) * squeezed
	if t < FLINGS.gathers:
		return
	var to: Vector3 = arena.player.position + arena.player.velocity * Vector3(1, 0, 1) * 0.3 - position
	var flat := (to * Vector3(1, 0, 1)).limit_length(FLINGS.far)
	var secs := clampf(flat.length() / 8.5, 0.42, 0.8)
	velocity = flat / secs + Vector3.UP * (9 * secs + maxf(to.y, 0) / secs)
	begin("flies")
	twist = 0.0
	cries("heap_flung", links[0].at, 0.75, 5)

func flies(before: float, delta: float) -> void:
	squeezed = move_toward(squeezed, 0, delta * 4)
	velocity.y -= 18 * delta
	twist += delta * 7.5
	move_and_slide()
	var p = arena.player
	if before < 90 and (p.position + Vector3.UP * 0.8).distance_to(position + Vector3.UP * 0.3) < 1.25:
		does("hits", position, velocity.normalized(), 1.0)
		t = 99.0 # only once
	if is_on_floor() and velocity.y <= 0 and (t > 0.12 or t > 90) or t > 101:
		begin("lies")
		does("slams", position, way, 0.75)
		arena.smash(arena.cell_of(position), way)
		next_fling = FLINGS.again * randf_range(0.8, 1.3) * (0.6 if fury > 0 else 1.0)

# The heap lies there and sorts out the limbs. The player should shoot now.
func lies(_before: float, delta: float) -> void:
	pace = 0.0
	go(velocity * Vector3(0.9, 0, 0.9), delta)
	twist = lerp_angle(twist, 0, 1 - exp(-delta * 4)) if t > 0.4 else twist + delta * 2 * (0.4 - t)
	if t > FLINGS.lies:
		twist = 0.0
		begin("hunts")
		attack = 0.3

# Cut, or hit so hard that the heap doesn't know which way is up.
func reels(_before: float, delta: float) -> void:
	rear = move_toward(rear, 0.35 * maxf(1 - t * 1.6, 0), delta * 3)
	lunges = move_toward(lunges, 0, delta * 4)
	squeezed = move_toward(squeezed, 0, delta * 4)
	velocity = velocity.lerp(Vector3.ZERO, 1 - exp(-delta * 6))
	go(velocity, delta)
	twist = sin(t * 26) * 0.16 * maxf(1 - t * 1.6, 0)
	if t > 0.62:
		twist = 0.0
		pace = 0.0
		begin("hunts")

# Down into the floor, and out of another grave. Not if the heap is on the way to the player and the other grave is further off.
func digs() -> bool:
	var to: Vector3 = arena.ways.way_back()
	if stuck_for < 9 and route.size() > 6 and to.distance_to(arena.player.position) > position.distance_to(arena.player.position):
		return false
	arena.dig(position + Vector3.UP * 0.1, 2.0)
	unseen = 0.0
	stuck_for = 0.0
	from_hole = to
	position = from_hole
	ground = from_hole.y
	velocity = Vector3.ZERO
	lifted = Vector3.DOWN * 1.8
	coil_up()
	for g in limbs:
		g.limb.spot = Vector3.INF
	begin("rises")
	return true

# --- Blind ---

# What the heap hears: shots from anywhere, boots that run, a magazine, and steps right beside the heap. Stand still, and the heap only feels about.
func listens(delta: float) -> void:
	quiet_for += delta
	var p = arena.player
	var alone: bool = arena.alive <= 1 and arena.to_spawn == 0
	var far := 0.0
	if p.flash_time > 0 or p.blows.slash < 0.1:
		far = HEARS.shot
	elif p.blow < 0.3:
		far = HEARS.blow
	elif p.sprinting or p.dodging > 0:
		far = HEARS.runs
	elif p.reloading > 0:
		far = HEARS.reloads
	elif Vector2(p.velocity.x, p.velocity.z).length() > 1.5:
		far = HEARS.walks
	if p.position.distance_to(position) < (far * (2.0 if alone else 1.0) if far else 1.2 + 0.2 * hands_left()):
		notices(p.position)
	if arena.coop:
		for id: int in arena.coop.mates:
			if arena.coop.mates[id].lit > 0 and arena.coop.mates[id].stands():
				notices(arena.coop.mates[id].global_position)
	if quiet_for > 3.5:
		heard = Vector3.INF

func notices(at: Vector3) -> void:
	if not heard.is_finite() and position.distance_to(at) > 2:
		cries("heap_listens", links[0].at, 0.7, 2)
		links[0].knocks += Vector3.UP * 2
	heard = at
	quiet_for = 0.0

# --- What every player sees and feels of the heap ---

func deed(what: String, where: Vector3, to: Vector3, much: float) -> void:
	var me = arena.player
	var off: Vector3 = (me.position - where) * Vector3(1, 0, 1)
	var level: bool = absf(me.position.y - position.y) < 1.6
	match what:
		"slams":
			if not skulls and not known and act == "hunts":
				known = true
				if arena.hud.learnt("no head") < 3:
					arena.hud.learn.call("no head")
					arena.hud.announce("THE HEAP HAS NO HEAD\nkeep still, and the heap can't find you")
			arena.play("heap_slam", where, 0.7, 4)
			arena.play("street_quake", where, 1.1, -2)
			arena.dig(where + Vector3.UP * 0.1, 1.4 * much)
			me.shake = maxf(me.shake, clampf(1.35 * much - off.length() / 14, 0, 1.1))
			for k in 10:
				var out := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 10 + randf() * 0.4)
				var dust = arena.burst(where + out * 0.4 + Vector3.UP * 0.12, Color("5a5249").darkened(randf() * 0.4), 9, 0.2)
				dust.direction = out + Vector3.UP * 0.2
				dust.spread = 16
				dust.slowest = 3
				dust.fastest = 10 * much
				dust.damping = 18
				dust.gravity = 0.6
				dust.life = 0.8
				dust.shrinks = true
			if off.length() < 1.5 and level and me.dodged > me.DODGE.safe:
				me.hurt(int(FLINGS.hurts * 0.6), where)
				me.velocity += off.normalized() * 6 + Vector3.UP * 2
		"bites":
			var heads := int(much)
			var hands := roundi((much - heads) * 100)
			arena.play("teeth_clash" if heads else "heap_rakes", where, 0.95, 4)
			var reach := 1.35 + 0.42 * mini(hands, 3) + 0.35
			off = (me.position - position) * Vector3(1, 0, 1)
			if off.length() < reach and level and to.dot(off.normalized()) > 0.35 and me.dodged > me.DODGE.safe:
				me.hurt((BITES + 4 * mini(heads - 1, 2) if heads else CLAWS + 2 * hands) + mini(arena.wave / 2, 12), where)
				me.velocity += to * 5 + Vector3.UP * 1.5
			else: # into the floor
				arena.play("stone_teeth", where, 0.85)
				var chips = arena.burst(position + to * 1.2 + Vector3.UP * 0.1, Color("5a5249"), 18, 0.07)
				chips.direction = Vector3.UP + to * 0.4
				chips.spread = 50
				chips.fastest = 6
		"crashes": # into the wall, and the rest of the heap into the front
			arena.play("heap_wall", where, 0.9, 5)
			arena.play("heap_pile", where, 1.0, 3)
			arena.spray(where + Vector3.UP * 0.5, -to, 2.0)
			me.shake = maxf(me.shake, clampf(1.1 - off.length() / 12, 0, 0.9))
			for l in links:
				l.knocks += Vector3(randfn(0, 3), randf_range(1, 5), randfn(0, 3))
			for k in 3:
				var bits = arena.burst(where + Vector3.UP * (0.3 + k * 0.4), Color("6a6259"), 16, [0.06, 0.12][k % 2])
				bits.direction = -to + Vector3.UP * 0.5
				bits.spread = 60
				bits.fastest = 8
				bits.life = 1.0
		"hits":
			if off.length() < 1.7 and level and me.dodged > me.DODGE.safe:
				arena.play("heap_trample", where, 0.9, 4)
				me.hurt(int(FLINGS.hurts * much), where)
				me.velocity += (to * Vector3(1, 0, 1)).normalized() * 9 * much + Vector3.UP * 3 * much
		_:
			super(what, where, to, much)

# --- What the player does to the heap ---

func is_limb(i: int) -> bool:
	return part_of.get(i) is Grown

func is_arm(i: int) -> bool:
	return is_limb(i) and part_of[i].limb.arm

func is_head(_at: Vector3) -> bool:
	return false

func is_lost(_i: int) -> bool:
	return false

func middle() -> Vector3:
	return links[0].at if links else position + Vector3.UP * 0.4

func nearest_to(from: Vector3) -> Vector3:
	var best := position
	for l in links:
		if l.base.distance_squared_to(from) < best.distance_squared_to(from) and not in_earth(l.at.y):
			best = l.base
	return best

# The piece nearest to a point, of the back or of the whole heap.
func nearest_piece(to: Vector3, back_only := false) -> int:
	var best: int = links[0].i if links else 0
	var least := INF
	for l in links:
		if l.at.distance_squared_to(to) < least and not in_earth(l.at.y):
			least = l.at.distance_squared_to(to)
			best = l.i
	if back_only:
		return best
	for g in limbs:
		var far := g.limb.tip.lerp(g.link.at, 0.4).distance_squared_to(to)
		if far < least:
			least = far
			best = g.i
	for s in skulls:
		var far: float = pieces[s.i].mesh.global_position.distance_squared_to(to)
		if far < least:
			least = far
			best = s.i
	return best

# Where a blow with no exact place lands: on what's in front of the player.
func before_you() -> Vector3:
	return arena.player.camera.global_position - arena.player.camera.global_basis.z * 1.4

func wound(i: int, at: Vector3, power: int) -> void:
	if health <= 0:
		return
	if i <= 0 or i >= pieces.size() or pieces[i].has("gone"):
		i = nearest_piece(before_you())
		at = Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), 0.1)
	var covered := covers(i)
	if covered != i:
		i = covered
		at = Vector3(randf_range(-0.05, 0.05), randf_range(-0.12, 0.12), 0.06)
	if not i:
		return
	touched_part = i
	super(i, at, power)

# From in front no player gets at the thin places behind the heap's chest: the heap holds the arms there, and when the arms are gone there's the chest.
func covers(i: int) -> int:
	var part: Variant = part_of.get(i)
	if part is not Link or act not in ["hunts", "rears", "strikes", "paws", "gallops"]:
		return i
	var j := links.find(part)
	if j < 1 or j > 2 or ((arena.player.position - position) * Vector3(1, 0, 1)).normalized().dot(way) < 0.5:
		return i
	guards = 0.9
	var arms := limbs.filter(func(g: Grown) -> bool: return g.front and g.link in links.slice(0, 2))
	return arms.pick_random().i if arms else links[0].i

func show_wound(i: int, at: Vector3, power: int, from: Vector3) -> void:
	if i <= 0 or i >= pieces.size() or pieces[i].has("gone"):
		return
	hit_from = from
	Gore.carve(pieces[i], at, clampf(0.14 + power * 0.0011, 0.15, 0.3) * 0.75)
	pieces[i].erase("torn")
	arena.spray(pieces[i].mesh.global_transform * at, away(), clampf(0.25 + power * 0.008, 0.3, 1.5))
	Wounds.redraw(self, i)
	hit_from = null
	var part: Variant = part_of.get(i)
	if part and part.strength > 1: # a friend's hits on the part count here too, but only the friend's machine says what came off
		part.strength = maxf(part.strength - power, 1)

func knock(i: int, _at: Vector3, power: int) -> void:
	var part: Variant = part_of.get(i)
	var l: Link = part if part is Link else part.link if part else null
	if l:
		l.knocks += away() * clampf(power / 40.0, 0.4, 2.2) * Vector3(2.2, 0.8, 2.2) + Vector3.DOWN * 0.8
		if part is Grown and part.limb.u >= 1 and power > 25 and part.limb.spot.is_finite(): # the limb is shot out from under the heap
			part.limb.from = part.limb.spot
			part.limb.to = part.limb.spot + away() * Vector3(0.3, 0, 0.3)
			part.limb.u = 0.0

func settle(i: int) -> void:
	var piece := pieces[i]
	piece.erase("dirty")
	if piece.has("gone"):
		return
	if piece.has("torn"):
		if Gore.many(piece, piece.torn) > 4:
			arena.add_gib(piece, piece.torn, away() * randf_range(2, 5) + random_direction() * 1.5 + Vector3.UP * randf_range(1, 3.5))
		piece.erase("torn")
	var fell := Gore.loose(piece)
	if Gore.many(piece, fell) > 3:
		arena.add_gib(piece, fell, away() * 2 + Vector3.UP * 2)
	Wounds.redraw(self, i)
	if piece.left < 0.34 and health > 0 and part_of.has(i): # there's nothing left to sew to anything
		give_way(part_of[i], maxf(part_of[i].strength, 1))

func hurt(amount: int, head := false) -> void:
	if health > 0 and doomed: # by the end of the floor, or the console
		health = 0
		arena.only_here(die)
		return
	if health <= 0 or act == "rises" and t < COMES.bursts:
		return
	var i := touched_part
	touched_part = -1
	if head and not part_of.get(1) is Skull:
		amount /= 2
	if i <= 0 or pieces[i].has("gone"):
		i = nearest_piece(before_you())
	if act in ["heaves", "lies"]:
		amount = int(amount * OPEN)
	if not part_of.has(i):
		return
	var part: Variant = part_of[i]
	if frozen > 0: # the link is ice, and the link breaks
		frozen = 0
		tint()
		arena.play("shatter", links[0].at)
		arena.burst(pieces[i].mesh.global_position, Color("a8f0ff"), 40)
		part = part if part is Link else part.link
		amount = maxi(amount, ceili(part.strength))
	arena.only_here(arena.burst.bind(pieces[i].mesh.global_position, Color("6a0808"), 6, 0.055))
	give_way(part, amount)
	if health > 0 and cold <= 0:
		skin.emission_energy_multiplier = 0.4
		reddens = create_tween()
		reddens.tween_property(skin, "emission_energy_multiplier", 0.0, 0.15)

# So much damage on this part. Damage too great for the part goes on into the link the part hangs on, and from a link into the next.
func give_way(part: Variant, amount: float) -> void:
	var before := sum()
	while part and amount > 0:
		part.strength -= amount
		if part.strength > 0:
			break
		amount = -part.strength * 0.6
		part.strength = 0.0
		var on: Link = null if part is Link else part.link
		drop(part)
		part = on if on in links else links[-1] if links and part is Link else null
	health -= int(ceilf(before - sum()))
	if health <= max_health * LAST or not links: # what's left can't hold the heap together
		health = 0
		arena.only_here(die) # friends see the heap die on the friends' own machines

# The part comes off, with everything that only held on to the part.
func drop(part: Variant, quietly := false) -> void:
	torn = true
	var badly := false # the heap has lost the head that was looking at the player, or is about to lose the head
	if part is Link:
		var j := links.find(part)
		if j < 0:
			return
		badly = j < 2
		var off := links.slice(j) if j > 0 else [part]
		if not quietly:
			arena.play("thread_break", part.at, 0.9, 4)
			arena.play("heap_folds", part.at, 0.75, 3)
			snap_thread(part.at)
		for k in off.size():
			links.erase(off[k])
			for g: Grown in off[k].limbs:
				limbs.erase(g)
			for s: Skull in off[k].heads:
				skulls.erase(s)
			off[k].shape.queue_free()
			if k == 0:
				breaks_away(off[k])
			else: # one after the other, and all at once would make a frame late
				arena.later.append([get_instance_id(), "breaks_away", [off[k]]])
		if j == 0 and links and act != "rises": # the links behind the front go on
			lets_go()
			var skip: float = position.distance_to(links[0].base)
			while trail.size() > 4 and skip > 0:
				skip -= trail[0].distance_to(trail[1])
				trail.pop_front()
				falls.pop_front()
				under.pop_front()
			position = links[0].base + Vector3.UP * 0.02
			way = (links[0].frame.y * Vector3(1, 0, 1)).normalized() if absf(links[0].frame.y.y) < 0.95 else way
			pick_front()
	elif part is Grown:
		if part not in limbs:
			return
		limbs.erase(part)
		part.link.limbs.erase(part)
		come_off(range(part.i, part.i + part.limb.bones.size()), away() * 2.5 + random_direction() * 1.5 + Vector3.UP * 3)
		if not quietly:
			arena.play("sewn_arm", part.link.at, 1.05)
			snap_thread(part.link.at + part.link.frame.x * part.side * 0.3, 14)
		part.link.rises -= 1.6 # down the link goes on that side
	elif part is Skull:
		if part not in skulls:
			return
		skulls.erase(part)
		part.link.heads.erase(part)
		arena.spray(pieces[part.i].mesh.global_position, Vector3.UP, 1.8)
		come_off([part.i], away() * 4 + Vector3.UP * 4)
		if not quietly:
			arena.play("sewn_head", part.link.at, 0.85)
			if not skulls:
				arena.play("last_throat", part.link.at, 1.1)
	angers(part is Link, badly)

# With the heap's first link gone, two of the arms that are left reach for the player.
func pick_front() -> void:
	if limbs.any(func(g: Grown) -> bool: return g.front):
		return
	var arms := links[0].limbs.filter(func(g: Grown) -> bool: return g.limb.arm)
	for g: Grown in arms.slice(0, 2):
		g.front = true

# Cut near the front, the heap reels. If the heap loses only the tail, the heap comes for the player at once, and nothing stops a run that has begun.
func angers(cut: bool, badly := false) -> void:
	if health <= 0 or not links or not lives_here():
		return
	fury = 4.0 if cut else maxf(fury, 1.2)
	if cut and act != "rises" and act != "flies":
		cries("heap_fury" if skulls else "heap_coil", links[0].at, 0.8, 5)
		if badly and act != "gallops" or act == "holds":
			lets_go()
			begin("reels")
			velocity = away() * Vector3(4, 0, 4)
		else:
			next_run = minf(next_run, 0.4)
	elif act == "holds" and hands_left() < 1:
		lets_go(true)
	attack = maxf(attack, 0.35)

func snap_thread(at: Vector3, many := 34) -> void:
	var b = arena.burst(at, GREEN, many, 0.04)
	b.fastest = 7
	b.life = 0.5
	arena.spray(at, Vector3.UP, 1.6 if many > 20 else 0.8)

# The link doesn't know yet that the link is dead.
func breaks_away(l: Link) -> void:
	arena.only_here(func() -> void:
		var b := fall_off(l)
		if b:
			var one: Array[RigidBody3D] = [b]
			Arena.Leech.twitch(one))

# A link with everything on the link, in one lump.
func fall_off(l: Link) -> RigidBody3D:
	var all := [l.i]
	for g in l.limbs:
		all.append_array(range(g.i, g.i + g.limb.bones.size()))
	for s in l.heads:
		all.append(s.i)
	for k in 2:
		arena.stains.drip(l.at + Vector3(randfn(0, 0.3), 0, randfn(0, 0.3)), 0.6)
	return come_off(all, away() * randf_range(1, 2.5) + l.frame.x * randf_range(-2, 2) + Vector3.UP * randf_range(1.5, 3.5))

func come_off(which: Array, speed_now: Vector3) -> RigidBody3D:
	var there := which.filter(func(i: int) -> bool: return not pieces[i].has("gone"))
	if not there:
		return null
	var b: RigidBody3D
	if not in_earth(pieces[there[0]].mesh.global_position.y): # not what's still in the ground
		b = arena.add_gib(pieces[there[0]], null, speed_now, there.slice(1).map(func(i: int) -> Dictionary: return pieces[i]))
		if b:
			b.angular_velocity *= 0.5
	for i: int in there:
		vanish(pieces[i])
		part_of.erase(i)
	missing = false # the heap knows of the vanished pieces
	return b

# Told by a friend, or torn off by something that knows nothing of links.
func sever(i: int, _speed_now: Vector3) -> void:
	if not part_of.has(i) or not links:
		return
	var before := sum()
	drop(part_of[i], arena.quiet)
	if not arena.quiet:
		health -= int(before - sum())
	if not links or health <= 0:
		health = 1 if arena.quiet else 0
		if not arena.quiet:
			arena.only_here(die)

func blasted(at: Vector3, amount: int) -> void:
	if health <= 0:
		return
	var hit := {}
	for l in links.duplicate():
		var far: float = l.at.distance_to(at)
		if far < 2.6 and not in_earth(l.at.y):
			hit[l] = far
	if not hit:
		touched_part = nearest_piece(at)
		hurt(amount / 2)
		return
	for l: Link in hit:
		l.knocks += (l.at - at).normalized() * 6 + Vector3.UP * 3
		for g in l.limbs.duplicate():
			if g in limbs and health > 0:
				give_way(g, amount * 0.35 * (1 - hit[l] / 3.4))
		if l in links and health > 0:
			give_way(l, amount * 0.55 * (1 - hit[l] / 3.4))

# A blade: every limb in the blade's way comes off, and where the blade meets the back, the back is nearly cut through.
func gash(plane: Plane, _way: Vector3) -> void:
	var many := 0
	for g in limbs.duplicate():
		if many < 2 and g in limbs and g.link.at.distance_to(arena.player.position) < 3.2 and plane.is_point_over(g.link.at) != plane.is_point_over(g.limb.tip):
			many += 1
			give_way(g, g.strength + 1)
			if health <= 0:
				return

func halve(off: Vector3, _normal: Vector3, _way: Vector3, hurts: int, _fast: float) -> void:
	if health <= 0 or not links:
		return
	var i := nearest_piece(position + off, true)
	if part_of.get(i) is Link:
		give_way(part_of[i], maxf(hurts, part_of[i].strength + 1))

# A blow with your gun, or a fist of steel.
func bash(from: Vector3) -> void:
	touched_part = nearest_piece(from + Vector3.UP * 0.6 + way * -0.3)
	wound(touched_part, Vector3(randf_range(-0.1, 0.1), 0, 0.08), 45)

func stagger(to: Vector3, power: float) -> void:
	if health <= 0 or act in ["rises", "flies"]:
		return
	to.y = 0
	for j in mini(links.size(), 3):
		links[j].knocks += to.normalized() * power * 0.35 / (j + 1) + Vector3.UP * 0.5
	if power >= 7 and braced <= 0 and act in ["rears", "hunts", "recovers", "paws"]:
		braced = 2.6 # or a shotgun would never let the heap get anywhere
		rear *= 0.4
		begin("reels")
		t = 0.25 if power < 12 else 0.0
		velocity = to.normalized() * power * 0.55
		attack = maxf(attack, 0.5)

func launch(dir: Vector3, power: float) -> void:
	stagger(dir, power)

# The gravity gun can't lift the whole heap. The gravity gun pulls off the limbs in reach.
func grab(at: Vector3) -> void:
	slow = 2.0
	var near := limbs.duplicate()
	near.sort_custom(func(a: Grown, b: Grown) -> bool: return a.link.at.distance_squared_to(at) < b.link.at.distance_squared_to(at))
	for g: Grown in near.slice(0, 3):
		if g in limbs and health > 0:
			give_way(g, g.strength + 1)
	if not near and links: # with nothing left to pull at, the last link of the heap's back
		give_way(links[-1], links[-1].strength + 1)

func throw_to(_points: Array, _power: int, _solid := true, _eye: Variant = null) -> void: pass

func chill(amount: float, hit: int, power: int) -> void:
	if frozen > 0 or health <= 0:
		return
	cold += amount * 0.4
	hurt(hit)
	if health <= 0:
		return
	shatter = power
	slow = 1.0
	turn_blue()
	if cold >= 1 and act not in ["rises", "flies"]:
		lets_go()
		frozen = FREEZE_TIME * 0.7
		cold = 0.0
		arena.play("freeze", position)

func nail(_dir: Vector3, fuse: float, power: int) -> void:
	slow = 1.6
	if fuse:
		var at := links[0].at if links else position
		create_tween().tween_callback(func() -> void: arena.blast(at, fuse, power)).set_delay(1.0)

func swept(to: Vector3) -> void:
	arena.city.kaboom.kindle(self, 5.0)
	blacken()
	kick = to * 12 + Vector3.UP * 5
	arena.only_here(die)

func disturbed() -> bool:
	return frozen > 0 and not flags & arena.Coop.FROZEN

func calm() -> bool:
	return act == "hunts" and health > 0 and frozen <= 0

func taken_over() -> void:
	begin("hunts")
	rear = 0.0
	lunges = 0.0
	squeezed = 0.0
	twist = 0.0
	lifted = Vector3.ZERO
	again = maxf(again, 2.0)
	next_run = 2.0

func slide(_to: Vector3) -> void: # frozen, and kicked: a link breaks
	hurt(1)

func slice(_plane: Plane, _way: Vector3) -> void: pass
func maul(_hit: Dictionary, _s: Dictionary, _dir: Vector3, _force: float) -> void: pass
func blow_apart(_chance: float) -> void: pass
func lose(_i: int) -> void: pass
func limp(_joined := true) -> void: pass
func shove(_speed_now: Vector3) -> void: pass
func clings_on(_amount: int, _chance := CLING, _waist := false, _way := Vector3.ZERO) -> bool: return false
func pop(_i: int) -> void: pass
func ruin_head(_force: float) -> void: pass
func set_hull() -> void: pass
func unearth() -> void: pass

# --- The heap's end ---

func die() -> void:
	if ending >= 0:
		return
	health = 0
	lets_go()
	ending = 0.0
	remove_from_group("enemies")
	add_to_group("bowing")
	died = Engine.get_physics_frames()
	for l in links:
		l.shape.collision_layer = 0
	arena.play("heap_unwinds" if skulls else "neck_stumps", middle(), 0.85, 5)
	set_physics_process(true)
	arena.enemy_died(self)

# Up the heap goes once more, every link shaking, and the thread gives way from behind until there's nothing that holds. No part of the heap gets up
# again.
func comes_apart(delta: float) -> void:
	var before := ending
	ending += delta
	clock += delta
	t += delta
	if act == "rises" and links:
		lifted = lifted.lerp(Vector3.ZERO, 0.1)
	act = "reels"
	var u := ending / ENDS
	rear = lerpf(rear, 0.85 * (1 - smoothstep(0.7, 1, u)), 0.12)
	twist = sin(ending * 31) * 0.14
	lunges = 0
	if not links:
		if ending > 0.1 and not arena.later.any(func(task: Array) -> bool: return task[0] == get_instance_id()): # some links may have yet to fall
			end()
		return
	place(delta)
	var steps := first_count + 1
	if int(before / ENDS * steps) == int(u * steps) and u < 1:
		return
	var last: Link = links.pop_back()
	for g in last.limbs:
		limbs.erase(g)
	for s in last.heads:
		skulls.erase(s)
	snap_thread(last.at, 20)
	arena.play("back_unzips", last.at, randf_range(0.8, 1.1))
	kick = kick if kick else Vector3.UP * 2
	come_off_with(last)
	if u >= 1 or not links:
		for l in links.duplicate():
			links.erase(l)
			come_off_with(l)
		arena.only_here(func() -> void:
			for k in 3:
				arena.spray(position + Vector3.UP * 0.4, Vector3(randfn(0, 1), randf_range(0.3, 1), randfn(0, 1)).normalized(), 2.6))
		arena.play("last_chest", position, 1.2, -2)

func come_off_with(l: Link) -> void:
	var all := [l.i]
	for g in l.limbs:
		all.append_array(range(g.i, g.i + g.limb.bones.size()))
	for s in l.heads:
		all.append(s.i)
	come_off(all, kick * randf_range(0.7, 1.2) + random_direction() * 2.5 + Vector3.UP * randf_range(1, 3))

func end() -> void:
	remove_from_group("bowing")
	queue_free()

# --- What friends are told ---

const ACTS := ["rises", "hunts", "rears", "strikes", "recovers", "holds", "gathers", "flies", "lies", "reels", "paws", "gallops", "heaves"]

func tell_pose(to: PackedByteArray, i: int) -> void:
	Mate.put_place(to, i, front_at() - Vector3.UP * ground)
	to[i + 6] = ACTS.find(act)
	to.encode_u16(i + 7, clampi(roundi(maxf(t, 0) * 200), 0, 65535))
	to[i + 9] = clampi(roundi(rear * 200), 0, 255)
	to[i + 10] = clampi(roundi(lunges * 200), 0, 255)
	to[i + 11] = clampi(roundi(squeezed * 200), 0, 255)
	to.encode_s16(i + 12, roundi(wrapf(twist, -PI, PI) / PI * 32767))
	to.encode_s8(i + 14, roundi(way.x * 127))
	to.encode_s8(i + 15, roundi(way.z * 127))
	to[i + 16] = clampi(roundi(maxf(pace, 0) * 30), 0, 255)
	to[i + 17] = int(fury > 0) | int(heard.is_finite()) << 1
	Mate.put_place(to, i + 18, from_hole - Vector3.UP * ground)

func pose_of(b: PackedByteArray, i: int) -> Array:
	var ahead := Vector3(b.decode_s8(i + 14), 0, b.decode_s8(i + 15))
	return [Mate.place(b, i) + Vector3.UP * ground, ACTS[clampi(b[i + 6], 0, ACTS.size() - 1)], b.decode_u16(i + 7) / 200.0, b[i + 9] / 200.0, b[i + 10] / 200.0, b[i + 11] / 200.0, b.decode_s16(i + 12) / 32767.0 * PI,
		ahead.normalized() if ahead.length() > 0.1 else Vector3.FORWARD, b[i + 16] / 30.0, b[i + 17], Mate.place(b, i + 18) + Vector3.UP * ground]

func pose_now() -> Array:
	return [front_at(), act, t, rear, lunges, squeezed, twist, way, pace, 0, from_hole]

func show_pose(a: Array, b: Array, much: float) -> void:
	var delta := get_process_delta_time()
	if ending >= 0 or not links or delta <= 0:
		return
	clock += delta
	var before := t
	if act != b[1]:
		if b[1] == "rises" and act != "rises": # out of another grave
			from_hole = b[10]
			coil_up()
		act = b[1]
		before = 0.0
	t = b[2] if a[1] != b[1] else lerpf(a[2], b[2], much)
	rear = lerpf(a[3], b[3], much)
	lunges = lerpf(a[4], b[4], much)
	squeezed = lerpf(a[5], b[5], much)
	twist = lerp_angle(a[6], b[6], much)
	way = a[7].slerp(b[7], much).normalized() if a[7].dot(b[7]) > -0.95 else b[7]
	pace = lerpf(a[8], b[8], much)
	fury = 0.2 if b[9] & 1 else 0.0
	heard = position if b[9] & 2 else Vector3.INF
	var front: Vector3 = a[0].lerp(b[0], much) if a[0].distance_to(b[0]) < 3 else b[0]
	if act == "rises":
		if before > 0 and t > before:
			shows_rise(before)
		lifted = front - position
		leave_trail(front, position.y)
	else:
		lifted = Vector3.ZERO
		leave_trail(position, position.y)
		sag(delta)
	place(delta)
	in_your_way()
