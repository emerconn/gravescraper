extends Node3D
# Another player, as you see them. It's the same body you have yourself (limbs.gd), with a painted chest and head, and it does
# nothing by itself: `snap` takes down where every part of your own body is right now, and `take` and `run` put a mate's there.
# So whatever a player does shows on it, without knowing what it is: running, aiming, drinking, lying on their back.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Guns := preload("res://game/guns.gd")
const Limbs := preload("res://game/limbs.gd")
const Kit := preload("res://game/kit.gd")
const Smith := preload("res://game/smith.gd")
# Who's who: by the number the room gave them.
const LOOKS := [
	{name = "THE DIGGER", color = "ffb040", coat = "4a4431", hair = "3a2a1a", skin = "b98a6c"},
	{name = "THE MASON", color = "5dc8ff", coat = "3a4650", hair = "8a8a86", skin = "8a5a3e"},
	{name = "THE WARDEN", color = "ff5a4a", coat = "4a3238", hair = "1a1614", skin = "d0a080"},
	{name = "THE SEXTON", color = "7dff8a", coat = "38463a", hair = "7a4a20", skin = "6a4530"},
]
const PARTS := 14 # hips, both legs, both arms, chest, shoulders, head
const START := 12
const BYTES := START + (PARTS + 2) * 12 # what `snap` takes, with a gun in each hand
const GUN := 0.8 # its size: before your own eyes it's smaller
const BLOCKS := {chest = Vector3i(9, 12, 6), shoulders = Vector3i(12, 5, 7), head = Vector3i(7, 9, 8)}
const BEHIND := 0.1 # seconds: you see them where they were that long ago, or there would be nothing to show when a message is late
const FLASH := 0.05
const DRONE := 15 # bytes for each thing they have in the air: what, which one, where, and how it's turned
const AIR := ["drone", "kamikaze", "apache", "sickle", "stone", "urn", "rope"] # what that can be: from their pockets (kit.gd), then from their guns (smith.gd)

var arena: Node3D
var who := 0 # its place in LOOKS
var wave := 0 # the floor they're on
var body: Limbs
var parts: Array[Node3D] = []
var guns: Array[Node3D] = [Node3D.new(), Node3D.new()]
var muzzle := Arena.mesh_box(Vector3.ONE * 0.13, Arena.glow(Color("ffd070"), 6))
var lit := 0.0 # seconds left of a shot's flash
var held := "" # which gun, its level, and what's fitted to it
var bare := false # they've thrown it, so there are only hands
var stats := {}
var health := 1.0
var down := false # waiting for someone to help them up
var away := false # in the menu
var up := false # at the top of the stairs
var sign := Label3D.new()
var drones := {} # which one: [it, its kind, where it was and is, which way it shoots, and for how much longer its gun points there]
var track: Array = [] # what came from them: [when by their clock, feet, parts, which arms and guns show, gun]
var clock := -1.0 # and where on it you are
var newest := 0.0 # what their clock says now

func _init(number: int) -> void:
	who = number
	body = Limbs.new(null)
	add_child(body)
	parts = nodes_of(body)
	for n: String in BLOCKS:
		var m: MeshInstance3D = body.shade[n]
		m.mesh = painted(n)
		m.material_override = Arena.coat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for g in guns:
		g.top_level = true
		add_child(g)
	guns[0].add_child(muzzle)
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle.hide()
	sign.text = look().name
	sign.modulate = Color(look().color)
	sign.font_size = 48
	sign.outline_size = 12
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true # through walls, so you find each other
	sign.fixed_size = true
	sign.pixel_size = 0.0009
	add_child(sign)
	hide() # until we know where they are

static func nodes_of(of: Limbs) -> Array[Node3D]:
	var all: Array[Node3D] = [of.hips]
	for i in 2:
		all.append_array(of.legs[i])
	for i in 2:
		all.append_array(of.arms[i])
	all.append_array([of.shade.chest, of.shade.shoulders, of.shade.head])
	return all

func look() -> Dictionary:
	return LOOKS[who]

func stands() -> bool:
	return not down and not away

# --- Sending and showing ---

# Everything others need to draw you, in 204 bytes: positions to the millimetre, seen from your feet. Take it after your body
# has moved, between two steps, or your gun leaves your hands.
static func snap(p: CharacterBody3D, floor_now: int, is_away: bool, is_up: bool) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	var g: Dictionary = p.weapon()
	out[0] = Guns.ALL.keys().find(g.id)
	out[1] = g.level | Guns.FITS.keys().find(g.get("fit", "")) + 1 << 2
	out[2] = clampi(roundi(255.0 * p.health / p.max_health), 0, 255)
	out[3] = int(p.gun.visible and p.stowed < 0.5) | int(p.limbs.arms[0][0].visible) << 1 | int(p.limbs.arms[1][0].visible) << 2 | int(p.down) << 3 | int(is_away) << 4 | int(is_up) << 5
	out[4] = floor_now & 255
	var feet: Vector3 = p.global_position
	put_place(out, 6, feet - Vector3.UP * Arena.floor_y(floor_now))
	var i := START
	for n: Node3D in nodes_of(p.limbs) + [p.hands[0], p.hands[-1]]:
		var t := n.global_transform
		put_small(out, i, t.origin - feet)
		put_turn(out, i + 6, t.basis.get_rotation_quaternion())
		i += 12
	return out

# Half centimetres, up to 160 metres.
static func put_place(to: PackedByteArray, i: int, at: Vector3) -> void:
	for k in 3:
		to.encode_s16(i + k * 2, clampi(roundi(at[k] * 200), -32767, 32767))

static func place(from: PackedByteArray, i: int) -> Vector3:
	return Vector3(from.decode_s16(i), from.decode_s16(i + 2), from.decode_s16(i + 4)) / 200

# Millimetres, up to 32 metres.
static func put_small(to: PackedByteArray, i: int, at: Vector3) -> void:
	for k in 3:
		to.encode_s16(i + k * 2, clampi(roundi(at[k] * 1000), -32767, 32767))

static func small(from: PackedByteArray, i: int) -> Vector3:
	return Vector3(from.decode_s16(i), from.decode_s16(i + 2), from.decode_s16(i + 4)) / 1000

# A turn has four numbers whose squares add up to 1, so the biggest can be left out. The last bits say which that was.
static func put_turn(to: PackedByteArray, i: int, turn: Quaternion) -> void:
	var q := Vector4(turn.x, turn.y, turn.z, turn.w)
	var big := 0
	for k in range(1, 4):
		if absf(q[k]) > absf(q[big]):
			big = k
	var much := 46339.0 * (1.0 if q[big] >= 0 else -1.0) # 32767 over the square root of a half
	var n := 0
	for k in 4:
		if k != big:
			var v := clampi(roundi(q[k] * much), -32766, 32766)
			to.encode_s16(i + n * 2, v & ~1 | big >> n & 1 if n < 2 else v)
			n += 1

static func turn_of(from: PackedByteArray, i: int) -> Quaternion:
	var a := from.decode_s16(i)
	var b := from.decode_s16(i + 2)
	var big := a & 1 | (b & 1) << 1
	var rest := Vector3(a, b, from.decode_s16(i + 4)) / 46339.0
	var q := Vector4()
	var n := 0
	for k in 4:
		if k != big:
			q[k] = rest[n]
			n += 1
	q[big] = sqrt(maxf(0, 1 - rest.length_squared()))
	return Quaternion(q.x, q.y, q.z, q.w).normalized()

# One of those has arrived. It's unpacked once, not for every frame. False if it's nonsense.
func take(b: PackedByteArray, at: float, floor_here: int) -> bool:
	if b.size() < BYTES or b[0] >= Guns.ALL.size() or b[1] & 3 > 2 or b[1] >> 2 > Guns.FITS.size():
		return false
	wave = floor_here + (b[4] - floor_here + 128 & 255) - 128
	health = b[2] / 255.0
	down = b[3] & 8
	away = b[3] & 16
	up = b[3] & 32
	var where: Array[Transform3D] = []
	for i in PARTS + 2:
		where.append(Transform3D(Basis(turn_of(b, START + i * 12 + 6)), small(b, START + i * 12)))
	newest = at
	track.append([at, place(b, 6) + Vector3.UP * Arena.floor_y(wave), where, b[3], "%s %d %d" % [Guns.ALL.keys()[b[0]], b[1] & 3, b[1] >> 2]])
	return true

# Every frame: their clock goes on, a little faster or slower if it's off.
func run(delta: float) -> void:
	newest += delta
	var want := newest - BEHIND
	clock = want if absf(want - clock) > 0.4 else clock + delta * (1 + clampf((want - clock) * 3, -0.25, 0.25))
	lit -= delta
	muzzle.visible = lit > 0
	var now := between(track, clock)
	if not now:
		return
	var a: Array = now[0]
	var b: Array = now[1]
	var t: float = now[2]
	show()
	body.show()
	var from: Vector3 = a[1] if a[1].distance_to(b[1]) < 3 else b[1] # put somewhere else
	global_position = from.lerp(b[1], t)
	hold(b[4])
	for i in PARTS:
		parts[i].global_transform = a[2][i].interpolate_with(b[2][i], t).translated(global_position)
	for i in 2:
		guns[i].global_transform = (a[2][PARTS + i] if a[4] == b[4] else b[2][PARTS + i]).interpolate_with(b[2][PARTS + i], t).translated(global_position).scaled_local(Vector3.ONE * GUN)
		guns[i].visible = b[3] & 1 and (i == 0 or guns[1].get_child_count() > 0)
		for n: Node3D in body.arms[i]:
			n.visible = b[3] >> (1 + i) & 1
	fly(delta)
	sign.position = parts[-1].global_position - global_position + Vector3.UP * 0.42
	sign.text = look().name + ("\nIS DOWN" if down else "\nIS AWAY" if away else "")

# What you have in the air.
static func snap_drones(p: CharacterBody3D, floor_now: int) -> PackedByteArray:
	var all: Array = [] # [what, which one, where]
	for d: Variant in p.kit.flying:
		if is_instance_valid(d) and d.is_inside_tree() and d.look.is_visible_in_tree():
			all.append(["drone" if d is Kit.Quad else "kamikaze" if d is Kit.Dart else "apache", d.get_instance_id(), d.look.global_transform])
	all = (all + p.smith.in_air()).slice(0, 20)
	var out := PackedByteArray([all.size()])
	out.resize(1 + all.size() * DRONE)
	for i in all.size():
		var at := 1 + i * DRONE
		out[at] = AIR.find(all[i][0])
		out.encode_u16(at + 1, all[i][1] & 0xffff)
		var where: Transform3D = all[i][2]
		put_place(out, at + 3, where.origin - Vector3.UP * Arena.floor_y(floor_now))
		put_turn(out, at + 9, where.basis.orthonormalized().get_rotation_quaternion())
	return out

func take_drones(b: PackedByteArray, at: float) -> void:
	var there := {}
	for i in range(1, b.size() - DRONE + 1, DRONE):
		var id := b.decode_u16(i + 1)
		var kind: String = AIR[b[i] % AIR.size()]
		there[id] = true
		if not drones.has(id):
			var it: Node3D = Kit.model(kind) if kind in Kit.ALL else Smith.thing(kind, held, arena)
			it.top_level = true
			it.scale = Vector3.ONE * {drone = Kit.Quad.GROWS, kamikaze = Kit.Dart.GROWS, apache = Kit.Gunship.BIG}.get(kind, 1.0)
			it.hide()
			add_child(it)
			drones[id] = [it, kind, [], Vector3.FORWARD, 0.0]
		drones[id][2].append([at, Transform3D(Basis(turn_of(b, i + 9)), place(b, i + 3) + Vector3.UP * Arena.floor_y(wave))])
	for id: int in drones.keys():
		if not there.has(id):
			drones[id][0].queue_free()
			drones.erase(id)

# What they hold is on the end of a chain, or a rope.
func tie(d: Array) -> void:
	var gun: Node3D = guns[0].get_child(-1)
	if d[1] == "sickle":
		var hand: Node3D = gun.get_node_or_null("right")
		if hand:
			Smith.hang_chain(d[0].get_node("links").multimesh, hand.global_position, d[0].global_position, 0.2, clock)
	elif d[1] == "rope":
		arena.stretch(d[0].get_child(0), gun.global_transform * Smith.REEL, d[0].global_position, 0.05)

func fly(delta: float) -> void:
	var thrown := drones.values().any(func(d: Array) -> bool: return d[1] == "sickle")
	if thrown != bare:
		bare = thrown
		for part: Node3D in guns[0].get_child(-1).get_children(): # nothing but their hands
			part.visible = not bare or part.name in ["left", "right"]
	for d: Array in drones.values():
		var now := between(d[2], clock)
		if now:
			d[0].show()
			d[0].global_transform = now[0][1].interpolate_with(now[1][1], now[2]).scaled_local(d[0].scale)
			Kit.turn(d[0], d[1], delta)
			tie(d)
		var gun: Node3D = d[0].get_node_or_null("gun")
		if gun:
			d[4] -= delta
			var way: Vector3 = d[3] if d[4] > 0 else -d[0].global_basis.z.normalized()
			var to: Basis = d[0].global_basis.orthonormalized().inverse() * Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.97 else Vector3.RIGHT)
			gun.basis = gun.basis.orthonormalized().slerp(to, 1 - exp(-delta * (40 if d[4] > 0 else 8)))

# A shot of theirs. If it began nearer to something they have in the air than to them, that's what fired it, and its gun points there.
func shoots(from: Vector3, to: Vector3) -> void:
	var least := from.distance_to(global_position + Vector3.UP * 1.4)
	var by: Array = []
	for d: Array in drones.values():
		var far := from.distance_to(d[0].global_position)
		if d[0].has_node("gun") and far < least:
			least = far
			by = d
	if by and from.distance_to(to) > 0.1:
		by[3] = from.direction_to(to)
		by[4] = 1.0

# The two of a track on either side of this moment, and how far it is from one to the other. What's older is thrown away.
static func between(track: Array, at: float) -> Array:
	while track.size() > 2 and track[1][0] <= at:
		track.pop_front()
	if not track:
		return []
	if track.size() == 1:
		return [track[0], track[0], 0.0]
	return [track[0], track[1], clampf(inverse_lerp(track[0][0], track[1][0], at), 0, 1)]

# Which attachment that is.
static func fit_of(what: String) -> String:
	var more := int(what.get_slice(" ", 2))
	return Guns.FITS.keys()[more - 1] if more and Guns.FITS.values()[more - 1].gun == what.get_slice(" ", 0) else ""

func flash() -> void:
	if not stats.has("flies") and stats.get("mode") != "swing":
		lit = FLASH

func hold(what: String) -> void:
	if what == held:
		return
	held = what
	bare = false
	for g in guns:
		for old in g.get_children():
			if old != muzzle:
				old.queue_free()
	var id := what.get_slice(" ", 0)
	var level := int(what.get_slice(" ", 1))
	var fit := fit_of(what)
	stats = Guns.make(id, level, fit).stats
	muzzle.position = Vector3(0, 0.02, stats.muzzle)
	for i in 2 if stats.has("dual") else 1:
		var one := Guns.model(id, level, true, fit)
		if stats.has("dual"):
			one.get_node("left").hide()
			if i: # that hand is a left one
				one.get_node("right").scale.x = -1
		guns[i].add_child(one)

# --- What it's made of ---

func painted(name: String) -> ArrayMesh:
	var d: Vector3i = BLOCKS[name]
	var piece := {size = Limbs.SHADE[name], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([name, who])
	for i in d.x * d.y * d.z:
		var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
		var color: Variant = call("paint_" + name, c, d)
		piece.solid.append(int(color != null))
		piece.paint.append(color * Color(Color.WHITE * rng.randf_range(0.84, 1.12), 1) if color != null else Color.BLACK)
	return Gore.mesh_of(Gore.arrays(Gore.snapshot(piece, piece.solid)))

# The front is z 0. A work jacket, open over a shirt, with a strap in their colour across it.
func paint_chest(c: Vector3i, d: Vector3i) -> Variant:
	var coat := Color(look().coat)
	if (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1):
		return null
	if (c.z == 0 or c.z == d.z - 1) and absi(c.x - roundi(c.y * 0.6) - 1) < 1: # the strap
		return Color(look().color)
	if c.z == 0 and c.x in [3, 4, 5]:
		return Color("8a8474") if c.x == 4 else Color("6f6a5c")
	if c.z == 0 and c.x in [2, 6]: # the edges of the jacket
		return coat * 0.7
	if c.y < 2:
		return coat * 0.75
	return coat

func paint_shoulders(c: Vector3i, d: Vector3i) -> Variant:
	var edge := int(c.x == 0 or c.x == d.x - 1) + int(c.z == 0 or c.z == d.z - 1) + int(c.y == d.y - 1)
	if edge > 1:
		return null
	if c.y == d.y - 1 and c.x in [4, 5, 6, 7]: # a scarf in their colour
		return Color(look().color) * 0.85
	if c.z == 0 and c.y > 1 and c.x in [5, 6]:
		return Color(look().skin) if c.y == 3 else Color("8a8474")
	return Color(look().coat) * (1.12 if c.x < 2 or c.x > d.x - 3 else 1.0)

# A flat cap with a band in their colour, a tired face, and a beard on some.
func paint_head(c: Vector3i, d: Vector3i) -> Variant:
	var side := c.x == 0 or c.x == d.x - 1
	var ends := c.z == 0 or c.z == d.z - 1
	var skin := Color(look().skin)
	if c.y >= 7: # the cap
		if side and ends or c.y == 8 and (side or ends):
			return null
		return Color(look().color) if c.y == 7 else Color(look().coat) * 0.8
	if side and ends or c.y == 0 and (side or c.z > 5):
		return null
	if c.z > 4 or side and c.z > 2 and c.y > 1: # hair
		return Color(look().hair)
	if c.z == 0:
		if c.y == 5 and c.x in [1, 5]:
			return Color("f0ead8")
		if c.y == 5 and c.x in [2, 4]:
			return Color("14100e")
		if c.y == 6 and c.x != 3: # brows
			return Color(look().hair)
		if c.y in [3, 4] and c.x == 3: # nose
			return skin * 1.15
		if c.y == 2 and c.x in [2, 3, 4]:
			return Color("5a2a24")
		if c.y < 3 and who % 2 == 0:
			return Color(look().hair)
	if c.y < 2 and who % 2 == 0:
		return Color(look().hair)
	return skin
