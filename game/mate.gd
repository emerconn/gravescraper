extends Node3D
# A friend, as the player sees the friend. The friend has the same body as the player (limbs.gd), with a painted chest and head, and the body does
# nothing alone: `snap` takes down where every part of the player's own body is right now, and `take` and `run` put a friend's parts there.
# So whatever a player does shows on the friend's body, and the code needn't know what the player does: running, aiming, drinking, lying down.

const Settings := preload("res://game/settings.gd")
const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Guns := preload("res://game/guns.gd")
const Fire := preload("res://game/fire.gd")
const LOOSE := ["open left", "open right", "fist left", "fist right", "knife", "blood", "flare", "drone", "kamikaze", "pit", "judge", "cord", "arm", "forearm", "head", "rounds", "rag", "hair", "clings", "axe", "graft upper", "graft lower", "staff", "doll", "doll face", "thing", "hat", "nozzle", "wings", "graft upper right", "graft lower right"] # what hands can be doing off a gun, and hold: what crawls out of the mystery box (reach.gd) and clings is in the list, too, and the axe, the brute's arm and the staff. After the last of the list come the cans, and guns out of the box
const Limbs := preload("res://game/limbs.gd")
const Shade := preload("res://game/shade.gd")
const Kit := preload("res://game/kit.gd")
const Smith := preload("res://game/smith.gd")
const Soda := preload("res://game/soda.gd")
const Armory := preload("res://game/armory.gd")
const Stab := preload("res://game/stab.gd")
const Club := preload("res://game/club.gd")
const Lying := preload("res://game/loose.gd")
const Staff := preload("res://game/staff.gd")
const Rot := preload("res://game/rot.gd")
const Wings := preload("res://game/wings.gd")
const Doll := preload("res://game/doll.gd")
const Rodeo := preload("res://game/rodeo.gd")
const Reach := preload("res://game/reach.gd")
const Axe := preload("res://game/axe.gd")
const Graft := preload("res://game/graft.gd")
const Trail := preload("res://game/trail.gd")
# How each player looks: by the number the room gave the player.
const LOOKS := [
	{name = "THE DIGGER", color = "ffb040", coat = "4a4431", hair = "3a2a1a", skin = "b98a6c"},
	{name = "THE MASON", color = "5dc8ff", coat = "3a4650", hair = "8a8a86", skin = "8a5a3e"},
	{name = "THE WARDEN", color = "ff5a4a", coat = "4a3238", hair = "1a1614", skin = "d0a080"},
	{name = "THE SEXTON", color = "7dff8a", coat = "38463a", hair = "7a4a20", skin = "6a4530"},
]
const PARTS := 14 # hips, both legs, both arms, chest, shoulders, head
const START := 16
const BYTES := START + (PARTS + 2) * 12 # what `snap` takes, with a gun in each hand
const GUN := 0.8 # the gun's size: before the player's own eyes the gun is smaller
const BLOCKS := {chest = Vector3i(9, 12, 6), shoulders = Vector3i(12, 5, 7), head = Vector3i(7, 9, 8)}
const BEHIND := 0.1 # seconds: the player sees friends where the friends were that long ago, or there would be nothing to show when a message is late
const FLASH := 0.05
const DRONE := 15 # bytes for each thing a friend has in the air: what, which one, where, and how the thing is turned
const AIR := ["drone", "kamikaze", "apache", "bomb", "judge_wide", "judge_thin", "rocket", "sickle", "stone", "urn", "rope", "mark",
	"mech_hull", "mech_lid", "mech_thigh", "mech_shin", "mech_foot", "mech_upper", "mech_gun", "mech_barrels", "mech_ram", "mech_fist", "mech_jaw_up", "mech_jaw_low", "mech_eye", "judge", "pit", "hand", "meat"] # what a thing in the air can be: from a friend's pockets (kit.gd), then from a friend's guns (smith.gd)

var travelled := 0.0
var arena: Node3D
var who := 0 # the friend's place in LOOKS
var wave := 0 # the floor the friend is on
var body: Limbs
var parts: Array[Node3D] = []
var guns: Array[Node3D] = [Node3D.new(), Node3D.new()]
var muzzle := Node3D.new() # where the barrel ends
var fire := Fire.new()
var lit := 0.0 # seconds left of a shot's flash
var held := "" # which gun, the gun's level, and what's fitted to the gun
var stats := {}
var rests: Array[Array] = [[], []] # how every part of each gun is at rest: [node, where, whether the part is visible]
var loose := {} # hands that aren't on a gun, and what the hands hold: which one of LOOSE, and what the player sees
var flare := OmniLight3D.new() # of a shot
var health := 1.0
var down := false # waiting for another player's help to get up
var hauled := false # an enemy has the friend by the leg (last.gd)
var away := false # in the menu
var up := false # at the top of the stairs
var reaches := false # with an arm in the mystery box
var sled := 0 # the dead enemy the friend slides on (sled.gd)
var rode_at := Vector3.ZERO # and where the friend was a step ago
var mount: Node3D # the brute the friend sits on (ride.gd)
var hanging := false # from the edge, by one hand (edge.gd)
var shrunk := false # as small as a rat (tiny.gd),
var big := 1.0 # and how big the friend is right now
var aloft := 0 # off the ground (flight.gd): 1 a gravity gun has the friend, 2 through the air
var sign := Label3D.new()
var staff_lit := Vector3.INF # where the light of the friend's staff was last
var arm := {}: # an enemy's arm, on the friend's arm (graft.gd)
	set(new):
		rearms(arm, new, "")
		arm = new
var arm2 := {}: # and the second arm, on the right
	set(new):
		rearms(arm2, new, " right")
		arm2 = new
var drones := {} # which one: [the drone, the drone's kind, where the drone was and is, which way the drone shoots, and for how much longer the drone's gun points there]
var track: Array = [] # what came from the friend: [when by the friend's clock, feet, parts, which arms and guns show, gun]
var clock := -1.0 # and where on the friend's clock the player is
var newest := 0.0 # what the friend's clock says now

func _init(number: int) -> void:
	who = number
	body = Limbs.new(null)
	add_child(body)
	parts = nodes_of(body)
	for n: String in BLOCKS:
		var m: MeshInstance3D = body.shade[n]
		m.mesh = painted(n)
		body.wears(m, [n, 0])
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for g in guns:
		g.top_level = true
		add_child(g)
	guns[0].add_child(muzzle)
	guns[0].add_child(fire)
	muzzle.hide()
	flare.omni_range = 7
	flare.add_to_group("bare")
	muzzle.add_child(flare)
	sign.text = look().name
	sign.modulate = Color(look().color)
	sign.font_size = 48
	sign.outline_size = 12
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true # through walls, so you find each other
	sign.fixed_size = true
	sign.pixel_size = 0.0009
	add_child(sign)
	add_child(Shade.new(self, 0.012, Guns.Extras.Torch.FRIENDS))
	hide() # until the friend's place is known

static func nodes_of(of: Limbs) -> Array[Node3D]:
	var all: Array[Node3D] = [of.hips]
	for i in 2:
		all.append_array(of.legs[i])
	for i in 2:
		all.append_array(of.arms[i])
	all.append_array([of.shade.chest, of.shade.shoulders, of.shade.head])
	return all

func look() -> Dictionary:
	var mine: Dictionary = LOOKS[who]
	return mine if Settings.tell(mine.color) == mine.color else mine.merged({color = Settings.tell(mine.color)}, true)

func rearms(was: Dictionary, new: Dictionary, which_side: String) -> void:
	var pieces := [LOOSE.find("graft upper" + which_side), LOOSE.find("graft lower" + which_side)]
	if Graft.thins(was, new, pieces.map(func(which: int) -> Node3D: return loose.get(which))):
		return
	for which: int in pieces: # the graft is made anew when the graft is seen again
		if loose.has(which):
			loose[which].queue_free()
			loose.erase(which)

func stands() -> bool:
	return not down and not away

# --- Sending and showing ---

# Everything other machines need to draw the player, in 205 bytes: positions to the millimetre, seen from the player's feet. Take the bytes after the player's body
# has moved, between two steps, or your gun leaves your hands.
static func snap(p: CharacterBody3D, floor_now: int, is_away: bool, is_up: bool) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(BYTES)
	var g: Dictionary = p.weapon()
	out[0] = Guns.ALL.keys().find(g.id)
	out[1] = g.level | Guns.FITS.keys().find(g.get("fit", "")) + 1 << 2
	out[2] = clampi(roundi(255.0 * p.health / p.max_health), 0, 255)
	out[3] = int(p.gun.visible and p.stowed < 0.5) | int(p.limbs.arms[0][0].visible) << 1 | int(p.limbs.arms[1][0].visible) << 2 | int(p.down) << 3 | int(is_away) << 4 | int(is_up) << 5 | int(p.suit != null and not p.limbs.hips.visible) << 6 | int(p.reach.in_there()) << 7
	out[4] = floor_now & 255
	out[5] = int(p.edge.how in ["over", "hangs", "up"]) | (1 if p.flight.how == "lifted" else 2 if p.flight.how or p.edge.how == "falls" or p.arena.freefall.how == "falls" or p.last.sinks_at > 0 or p.holds.has("rodeo") else 0) << 1 | int(p.last.lead() != null) << 3 | p.rot.stage() << 4 | int(p.tiny.on()) << 7
	out.encode_u32(12, parts_as(g.id, g.get("extras", {})))
	var feet := stands_at(p)
	put_place(out, 6, feet - Vector3.UP * Arena.floor_y(floor_now))
	var i := START
	for n: Node3D in nodes_of(p.limbs) + [p.hands[0], p.hands[-1]]:
		var t: Transform3D = p.tiny.usual(n.global_transform)
		put_small(out, i, t.origin - feet)
		put_turn(out, i + 6, t.basis.get_rotation_quaternion())
		i += 12
	return out

# Where the player's body is: the feet, or the warhead under the player (rodeo.gd).
static func stands_at(p: CharacterBody3D) -> Vector3:
	return p.holds.on.rodeo.base() if p.holds.has("rodeo") else p.global_position

# How every part of the player's gun is that isn't as usual: a slide, a magazine on the way out, a string, a drum, the hands on the gun. So a
# reload shows, and whatever attachments move, and the code needn't know what moves. Then the player's hands when the hands aren't on the gun, and what
# the hands hold: a wall, a can, a parasite, a drone.
static func snap_hands(p: CharacterBody3D) -> PackedByteArray:
	var out := PackedByteArray([0])
	var pair: bool = p.hands.size() > 1
	for i: int in p.hands.size() if p.gun.visible else 0:
		var k := -1
		for n: Node3D in p.hands[i].get_children():
			k += 1
			if pair and n.name in ["left", "right"]:
				continue
			var busy := n.has_node("busy") and (n.get_node("busy") as Node3D).visible
			var scaled := not n.transform.basis.get_scale().is_equal_approx(Vector3.ONE)
			if n.visible == (n.name != &"fresh") and not busy and not scaled and n.transform.is_equal_approx(Transform3D(Basis.IDENTITY, n.get_meta("rest", Vector3.ZERO))) or out.size() > 600:
				continue
			out[0] += 1
			var at := out.size()
			out.resize(at + 2 + (12 if n.visible else 0) + (6 if n.visible and scaled else 0))
			out[at] = i << 7 | k
			out[at + 1] = int(n.visible) | int(scaled) << 1 | int(busy) << 2
			if n.visible:
				put_small(out, at + 2, n.position)
				put_turn(out, at + 8, n.basis.orthonormalized().get_rotation_quaternion())
				if scaled:
					put_small(out, at + 14, n.basis.get_scale())
	var all: Array = [] # [which, how far something about the hand or thing is, where]
	var palm: Node3D = p.limbs.palm
	if palm.visible:
		all.append([2 if palm.get_child(1).visible else 0, 0, palm])
	if p.fall.hand:
		all.append([int(p.fall.side() > 0) + 2 * int(p.fall.how == "lands"), 0, p.fall.hand])
	for i: int in p.grabbing.size():
		all.append([3 - i, 0, p.grabbing[i]])
	if p.stab.how and is_instance_valid(p.stab.knife) and p.stab.knife.is_visible_in_tree():
		all.append([4 + int(p.stab.knife.get_child(1).visible), 0, p.stab.knife])
	if is_instance_valid(p.rot.knife):
		all.append([5, 0, p.rot.knife])
	if p.axe and is_instance_valid(p.axe.look) and p.axe.look.visible:
		all.append([LOOSE.find("axe"), p.axe.bites, p.axe.look])
	if p.graft.look and p.graft.look.visible:
		all.append([LOOSE.find("graft upper"), 0, p.graft.arm.upper.mesh])
		all.append([LOOSE.find("graft lower"), 0, p.graft.arm.lower.mesh])
	if p.graft2.look and p.graft2.look.visible:
		all.append([LOOSE.find("graft upper right"), 0, p.graft2.arm.upper.mesh])
		all.append([LOOSE.find("graft lower right"), 0, p.graft2.arm.lower.mesh])
	if is_instance_valid(p.kit.prop) and p.kit.how:
		var which: int = LOOSE.size() + Soda.sold().find(p.kit.soda) if p.kit.how == "soda" else {apache = 6, mech = 6, drone = 7, kamikaze = 8, pit = 9, judge = 10, cord = 11}[p.kit.how]
		all.append([which, clampi(int(p.kit.t * 100), 0, 255), p.kit.prop])
	if p.holds.has("club"): # a zombie's arm
		for held_prop: Array in p.holds.on.club.seen():
			all.append([LOOSE.find(held_prop[0]), held_prop[1], held_prop[2]])
	if p.nozzle.reel:
		var held_nozzle: Array = p.nozzle.seen()
		all.append([LOOSE.find("nozzle"), held_nozzle[1], held_nozzle[2]])
	if p.lug.holds():
		var held_thing: Array = p.lug.seen()
		all.append([LOOSE.find(held_thing[0]), held_thing[1], held_thing[2]])
	for small: String in ["staff", "doll"]:
		for held_prop: Array in p.holds.on[small].seen() if p.holds.has(small) else []:
			all.append([LOOSE.find(held_prop[0]), held_prop[1], held_prop[2]])
	if p.holds.has("rodeo") and p.holds.on.rodeo.hat.visible:
		all.append([LOOSE.find("hat"), 0, p.holds.on.rodeo.hat])
	if is_instance_valid(p.wings.look) and p.wings.look.visible:
		all.append([LOOSE.find("wings"), p.wings.byte(), p.wings.look])
	if is_instance_valid(p.reach.prop) and p.reach.prop.visible:
		all.append([out_of_the_box(p.reach.got), 0, p.reach.prop])
	out.append(all.size())
	for held_prop: Array in all:
		var at := out.size()
		out.resize(at + 14)
		out[at] = maxi(held_prop[0], 0)
		out[at + 1] = held_prop[1]
		put_small(out, at + 2, p.tiny.usual(held_prop[2].global_transform).origin - stands_at(p))
		put_turn(out, at + 8, held_prop[2].global_basis.orthonormalized().get_rotation_quaternion())
	return out

# Unpacked: [each part by the part's number, each hand or thing by the number in LOOSE].
static func hands_of(b: PackedByteArray) -> Array:
	var parts_now := {}
	var loose_now := {}
	var at := 1
	for n in b[0] if b else 0:
		if at + 2 > b.size():
			return [{}, {}]
		var seen := b[at + 1] & 1
		var scaled := b[at + 1] >> 1 & 1
		var long := 2 + (12 + 6 * scaled) * seen
		if at + long > b.size():
			return [{}, {}]
		parts_now[b[at]] = [bool(seen), Transform3D(Basis(turn_of(b, at + 8)), small(b, at + 2)) if seen else Transform3D(), small(b, at + 14) if seen and scaled else Vector3.ONE, b[at + 1] >> 2 & 1]
		at += long
	if at < b.size():
		var many := b[at]
		at += 1
		for n in many:
			if at + 14 <= b.size():
				loose_now[b[at]] = [b[at + 1], Transform3D(Basis(turn_of(b, at + 8)), small(b, at + 2))]
				at += 14
	return [parts_now, loose_now]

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

# A snapshot has arrived. The snapshot is unpacked once, not for every frame. False if the snapshot is nonsense.
func take(b: PackedByteArray, at: float, floor_here: int, hands := PackedByteArray()) -> bool:
	if b.size() < BYTES or b[0] >= Guns.ALL.size() or b[1] & 3 > 2 or b[1] >> 2 > Guns.FITS.size() or Guns.ALL.keys()[b[0]] != "bone" and b.decode_u32(12) >> Guns.Extras.Sets.of(Guns.ALL.keys()[b[0]]).size():
		return false
	wave = floor_here + (b[4] - floor_here + 128 & 255) - 128
	health = b[2] / 255.0
	if track and is_inside_tree() and arena and down != bool(b[3] & 8):
		arena.play("mate_up" if down else "mate_down", global_position + Vector3.UP)
	down = b[3] & 8
	away = b[3] & 16
	up = b[3] & 32
	reaches = b[3] & 128
	hanging = b[5] & 1
	aloft = b[5] >> 1 & 3
	hauled = b[5] & 8
	Rot.dress(body, b[5] >> 4 & 7)
	shrunk = b[5] & 128
	var where: Array[Transform3D] = []
	for i in PARTS + 2:
		where.append(Transform3D(Basis(turn_of(b, START + i * 12 + 6)), small(b, START + i * 12)))
	newest = at
	track.append([at, place(b, 6) + Vector3.UP * Arena.floor_y(wave), where, b[3], "%s %d %d %d" % [Guns.ALL.keys()[b[0]], b[1] & 3, b[1] >> 2, b.decode_u32(12)]] + hands_of(hands))
	return true

# Where the friend sits on a brute: a little further up than the friend's own eyes are, or only the head would show.
func on_mount() -> Vector3:
	return arena.player.grabs.Ride.seat(mount) - Vector3.UP * (arena.player.EYES - 0.25)

# Once the enemies have moved in this frame, too: a friend put onto the brute before was a frame late, on a slow computer 1.6 m behind the brute. And the head goes to the seat, not
# the feet, because the friend's computer sends place and body a moment apart.
func goes_along() -> void:
	if is_instance_valid(mount) and mount.ridden >= 0 and mount.parts.is_empty() and visible:
		global_position += arena.player.grabs.Ride.seat(mount) + Vector3.UP * 0.25 - parts[-1].global_position

# Every frame: the friend's clock goes on, a little faster or slower if the clock is off.
func run(delta: float) -> void:
	body.dries(delta, arena.city.pours * (1 - arena.dry) if arena else 0.0)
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
	var was := global_position
	global_position = catch_up(was if visible and not aloft and not hanging else Vector3.INF, now, delta)
	if is_instance_valid(mount) and mount.ridden >= 0 and mount.parts.is_empty(): # the brute's pose and the friend's come over the line apart, and the friend would sit in the air behind the brute
		global_position = on_mount()
	else:
		mount = null
	visible = not (down and arena.soul.gone and arena.soul.gone.has(arena.coop.mates.find_key(self))) # in the street, and on the way inside an enemy
	body.visible = not b[3] & 64 # inside the iron coffin
	if aloft == 2 and arena.player.last.together and arena.player.last.how == "falls": # at that speed even a tenth of a second is a storey, so the player would never see the friend's face. A friend who holds on to the wall still stays behind
		var off: float = global_position.y + b[2][PARTS - 1].origin.y - arena.player.edge.eyes.y
		global_position.y -= off * 0.75 if absf(off) < 3 else 2.25 * signf(off)
	var moved := Vector2(was.x - global_position.x, was.z - global_position.z).length()
	if not away and not down and moved < 0.7 and not mount:
		travelled += moved
		if travelled > 1.95:
			travelled -= 1.95
			arena.play("ally_step", global_position, 1.04 if moved > delta * 5 else 0.94)
	hold(b[4])
	for i in PARTS:
		parts[i].global_transform = a[2][i].interpolate_with(b[2][i], t).translated(global_position)
	for i in 2:
		guns[i].global_transform = (a[2][PARTS + i] if a[4] == b[4] else b[2][PARTS + i]).interpolate_with(b[2][PARTS + i], t).translated(global_position).scaled_local(Vector3.ONE * GUN)
		guns[i].visible = b[3] & 1 and (i == 0 or guns[1].get_child_count() > 0)
		for n: Node3D in body.arms[i]:
			n.visible = b[3] >> (1 + i) & 1
	var yours: Variant = arena.player.edge.wrist_for(self)
	if yours != null: # the friend has the player by the wrist, and on the player's screen the wrist is really there
		var fore: Node3D = body.arms[1][1]
		fore.global_position += yours - fore.global_transform.orthonormalized() * Vector3(0, 0, Limbs.FORE / 2)
	join_arms()
	work_parts(a[5] if a[4] == b[4] else b[5], b[5], t)
	show_loose(a[6], b[6] if body.visible else {}, t)
	if yours != null and loose.has(2):
		loose[2].global_position = yours
	if body.get_meta("rot", 0) in [Rot.RAW, Rot.OFF]: # no glove on a stump
		for which: int in [0, 2]:
			if loose.has(which):
				loose[which].hide()
	big = move_toward(big, Arena.Player.Tiny.SMALL if shrunk else 1.0, delta / Arena.Player.Tiny.TAKES)
	if big < 1.0: # all of the friend, smaller around the friend's feet
		var by := Transform3D(Basis.from_scale(Vector3.ONE * big), global_position * (1 - big))
		for n: Node3D in parts + guns + loose.values().filter(is_instance_valid):
			n.global_transform = by * n.global_transform
	fly(delta)
	sign.position = parts[-1].global_position - global_position + Vector3.UP * 0.42
	var near: float = parts[-1].global_position.distance_to(arena.player.camera.global_position)
	sign.visible = near > 1.3 # right before the player's eyes, by the wrist or by the collar, the player sees which friend is there, and the sign would be all over the friend's face
	sign.text = look().name + ("\nIS DOWN" if down else "\nHANGS FROM THE EDGE" if hanging else "\nIS AWAY" if away else "")

# What you have in the air.
static func snap_drones(p: CharacterBody3D, floor_now: int) -> PackedByteArray:
	var all: Array = [] # [what, which one, where]
	for d: Variant in p.kit.flying:
		if is_instance_valid(d) and d is Kit.Mech: # part by part, wherever each part is
			for part: String in d.look:
				if d.look[part].visible:
					all.append(["mech_" + part.rstrip("01"), d.look[part].get_instance_id(), d.look[part].global_transform])
		elif is_instance_valid(d) and (d is Kit.Pit or d is Kit.Judge): # the pit is told once, when the pit opens
			if d is Kit.Judge and d.is_inside_tree() and d.look.visible:
				all.append(["judge" if d.wide == 1 else "judge_wide" if d.wide > 1 else "judge_thin", d.get_instance_id(), d.global_transform])
			elif d is Kit.Pit and d.is_inside_tree() and d.t < 0:
				all.append(["pit", d.get_instance_id(), d.look.global_transform])
		elif is_instance_valid(d) and d.is_inside_tree() and d.look.is_visible_in_tree():
			all.append(["drone" if d is Kit.Quad else "kamikaze" if d is Kit.Dart else "apache", d.get_instance_id(), d.look.global_transform])
			if d is Kit.Dart and is_instance_valid(d.mark): # where the kamikaze comes down
				all.append(["mark", d.mark.get_instance_id(), d.mark.global_transform])
	if is_instance_valid(p.rot.hand):
		all.append(["hand", p.rot.hand.get_instance_id(), p.rot.hand.model.global_transform])
	for r: Node3D in p.get_tree().get_nodes_in_group("rockets"):
		all.append([r.get_meta("kind", "rocket"), r.get_instance_id(), r.global_transform])
	all = (all + p.smith.in_air()).slice(0, 60)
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
			var machine: Node3D = Kit.Judge.pillar() if kind.begins_with("judge") else Kit.Quad.Bomb.shell() if kind == "bomb" else Kit.model(kind) if kind in Kit.ALL else Kit.Mech.Look.part(kind.trim_prefix("mech_")) if kind.begins_with("mech_") else Smith.thing(kind, held, arena)
			machine.top_level = true
			machine.scale = Vector3.ONE * {drone = Kit.Quad.GROWS, kamikaze = Kit.Dart.GROWS, apache = Kit.Gunship.BIG}.get(kind, 1.0)
			if kind.begins_with("judge_"):
				var wide: float = Kit.Judge.WIDER if kind == "judge_wide" else Kit.Judge.HUNTS.wide
				machine.scale = Vector3(wide, 1, wide)
			machine.hide()
			add_child(machine)
			if kind == "rocket":
				Kit.Gunship.burns(machine, arena)
			elif kind == "kamikaze":
				machine.set_meta("ribbon", Kit.Dart.burning(machine))
				arena.game.add_child(machine.get_meta("ribbon"))
			drones[id] = [machine, kind, [], Vector3.FORWARD, 0.0]
		drones[id][2].append([at, Transform3D(Basis(turn_of(b, i + 9)), place(b, i + 3) + Vector3.UP * Arena.floor_y(wave))])
		# snap_drones puts the red mark immediately after the drone that the mark
		# belongs to. Give each dive a separate siren even if two are in flight.
		if kind == "mark" and i > DRONE and AIR[b[i - DRONE] % AIR.size()] == "kamikaze":
			drones[b.decode_u16(i - DRONE + 1)][0].set_meta("siren_target", id)
	for id: int in drones.keys():
		if not there.has(id):
			if drones[id][1] == "drone": # the drone has come down
				for m: Node in drones[id][0].find_children("*", "MeshInstance3D", true, false).slice(0, 8):
					arena.toss(m, Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 2.5), randf_range(-1.5, 1.5)), "clack")
			elif drones[id][1].begins_with("mech_") and drones[id][1] != "mech_eye": # the mech blew up
				arena.toss(drones[id][0], Vector3(randfn(0, 5), randf_range(5, 12), randfn(0, 5)), "clack")
			drones[id][0].queue_free()
			drones.erase(id)

# What the gun holds is on the end of a chain, or a rope.
func tie(d: Array) -> void:
	var gun: Node3D = guns[0].get_child(-1)
	if d[1] == "sickle":
		var hand: Node3D = gun.get_node_or_null("right")
		if hand:
			Smith.hang_chain(d[0].get_node("links").multimesh, hand.global_position, d[0].global_position, 0.2, clock)
	elif d[1] == "rope":
		arena.stretch(d[0].get_child(0), gun.global_transform * Smith.REEL, d[0].global_position, 0.05)

# The friend's own arms hang behind the friend's eyes (limbs.gd), which from here would be beside the friend's body when the friend looks up or down. So each arm is
# bent again, from the shoulder you see to where the wrist is.
func join_arms() -> void:
	var girdle := parts[-2].global_transform
	for i in 2:
		var fore: Node3D = body.arms[i][1]
		if not fore.visible:
			continue
		var side := 1.0 - i * 2
		var was := fore.global_transform.orthonormalized()
		var wrist := was * Vector3(0, 0, Limbs.FORE / 2)
		var from := girdle * Vector3(side * 0.2, 0.02, 0)
		var to := wrist - from
		var taut := maxf(to.length() / Limbs.ARM, 1)
		var far := clampf(to.length(), 0.06, Limbs.ARM)
		to = to.normalized()
		var bend := was * Vector3(0, 0, -Limbs.FORE / 2) - from + girdle.basis * Vector3(side * 0.1, -0.1, 0)
		bend = (bend - to * bend.dot(to)).normalized()
		var c := clampf((Limbs.UPPER * Limbs.UPPER + far * far - Limbs.FORE * Limbs.FORE) / (2 * Limbs.UPPER * far), -1, 1)
		var elbow := from + (to * c + bend * sqrt(1 - c * c)) * Limbs.UPPER * taut
		for bone: Array in [[body.arms[i][0], from, elbow, Limbs.UPPER], [fore, elbow, wrist, Limbs.FORE]]:
			var way: Vector3 = (bone[2] - bone[1]).normalized()
			var x := was.basis.y.cross(way)
			x = x.normalized() if x.length() > 0.05 else girdle.basis.x.cross(way).cross(way).normalized()
			bone[0].global_transform = Transform3D(Basis(x, way.cross(x), way).scaled_local(Vector3(1, 1, taut)), bone[1] + way * bone[3] * taut / 2)

# Every part of the friend's guns, on the way from one moment to the next. A part the message says nothing about is as usual.
func work_parts(was: Dictionary, now: Dictionary, t: float) -> void:
	for i in 2:
		for k in rests[i].size():
			var rest: Array = rests[i][k]
			var part: Node3D = rest[0]
			var key := i << 7 | k
			if not was.has(key) and not now.has(key):
				if rest[3]: # the part was moved, and isn't any more
					rest[3] = false
					part.transform = rest[1]
					part.visible = rest[2]
					Armory.grasp(part, false)
				continue
			rest[3] = true
			var a: Array = was.get(key, [rest[2], rest[1], Vector3.ONE, 0])
			var b: Array = now.get(key, [rest[2], rest[1], Vector3.ONE, 0])
			part.visible = b[0]
			if not b[0]:
				continue
			if not a[0]:
				a = b
			part.transform = Transform3D(a[1].interpolate_with(b[1], t).basis.scaled_local(a[2].lerp(b[2], t)), a[1].origin.lerp(b[1].origin, t))
			Armory.grasp(part, b[3])

# Where the light of the friend's staff is, or was when the staff burst.
func staff_light() -> Vector3:
	var prop: Variant = loose.get(LOOSE.find("staff"))
	if is_instance_valid(prop) and prop.visible:
		staff_lit = prop.global_transform * Staff.TIP
	return staff_lit if staff_lit != Vector3.INF else global_position + Vector3.UP * 1.8

# Hands that aren't on the gun, and what the hands hold.
func show_loose(was: Dictionary, now: Dictionary, t: float) -> void:
	for which: int in loose:
		loose[which].visible = now.has(which)
	for which: int in now:
		var b: Array = now[which]
		if not loose.has(which):
			loose[which] = loose_one(which, self) if which >= LOOSE.size() or not LOOSE[which].begins_with("graft ") else Graft.piece_of(arm2 if LOOSE[which].ends_with("right") else arm, LOOSE[which].get_slice(" ", 1))
			loose[which].top_level = true
			add_child(loose[which])
		var a: Array = was.get(which, b)
		var prop: Node3D = loose[which]
		if which < LOOSE.size() and LOOSE[which] in ["arm", "forearm", "head"] and prop.get_meta("code", -1) != b[0]: # there's less of the limb now
			Club.dress(prop, "hand" if LOOSE[which] == "forearm" else LOOSE[which], b[0])
			prop.set_meta("code", b[0])
		if which == LOOSE.find("nozzle"):
			if prop.get_child_count() < 2:
				prop.add_child(arena.Hose.nozzle_model())
			prop.set_meta("code", b[0])
		if which == LOOSE.find("thing") and prop.get_meta("code", -1) != b[0]:
			Arena.rid_all(prop.get_children())
			prop.add_child(Lying.look(Lying.THINGS.keys()[b[0] % Lying.THINGS.size()]))
			prop.set_meta("code", b[0])
		if which == LOOSE.find("staff") and prop.get_meta("code", -1) != b[0]:
			prop.wears(b[0])
			prop.set_meta("code", b[0])
		if which == LOOSE.find("wings"):
			Wings.shows(prop, b[0], get_process_delta_time())
		if which == LOOSE.find("doll"):
			prop.wears(b[0])
		elif which == LOOSE.find("doll face") and loose.has(which - 1): # two bytes for one thing
			loose[which - 1].shows_face(b[0])
		prop.global_transform = a[1].interpolate_with(b[1], t).translated(global_position).scaled_local(Vector3.ONE * (0.85 if which < 4 else 1.0))
		var into: float = lerpf(a[0], b[0], t) / 100
		if which == LOOSE.find("axe"):
			prop.get_node("blade").mesh = Axe.worn(mini(b[0], Axe.LASTS))
		match which:
			7: Kit.Quad.fold(prop, smoothstep(0.27, 0.37, into))
			8: Kit.Dart.turn_prop(prop, 0.4 * float(into > 0.52))
		if which >= LOOSE.size() and which < LOOSE.size() + Soda.sold().size():
			prop.get_child(0).mesh = Soda.look(Soda.sold()[which - LOOSE.size()], Soda.given(into))

# Which number in the list the thing out of the box has. Guns come last, each gun also as the gun is after the machine.
static func out_of_the_box(loot: Dictionary) -> int:
	match loot.what:
		"steel": return LOOSE.size() + Soda.sold().size() + Guns.ALL.keys().find(loot.id) * 2 + loot.level
		"rag": return LOOSE.find("rag") if loot.id == "" else LOOSE.find(loot.id) if loot.id in LOOSE else LOOSE.find("flare")
	return LOOSE.find(loot.what if loot.what != "arm" else "clings")

static func loose_one(which: int, by: Node3D) -> Node3D:
	var root := Node3D.new()
	var gun := which - LOOSE.size() - Soda.sold().size()
	if gun >= 0 or which < LOOSE.size() and LOOSE[which] in ["rounds", "rag", "hair", "clings"]:
		root.free()
		return Reach.thing({what = "steel", id = Guns.ALL.keys()[gun / 2 % Guns.ALL.size()], level = gun % 2} if gun >= 0 else {what = LOOSE[which] if LOOSE[which] != "clings" else "arm", id = ""})
	if which < 4:
		Armory.shape(root, LOOSE[which].get_slice(" ", 0), 1 if which % 2 else -1, Vector2(0.026, 0))
	elif which < 6:
		root.free()
		root = Stab.blade()
		root.get_child(1).visible = which == 5
	elif LOOSE[which] == "axe" if which < LOOSE.size() else false:
		root.free()
		root = Axe.model()
		root.add_child(Trail.of_blade(root, Axe.EDGE, by))
	elif LOOSE[which] == "hat" if which < LOOSE.size() else false:
		root.add_child(Rodeo.headgear())
	elif LOOSE[which] == "staff" if which < LOOSE.size() else false:
		root.free()
		root = Staff.Look.new(0)
	elif LOOSE[which] == "wings" if which < LOOSE.size() else false:
		root.free()
		root = Wings.Look.new()
	elif LOOSE[which] == "doll" if which < LOOSE.size() else false:
		root.free()
		root = Doll.Look.new()
	elif which < LOOSE.size():
		root.add_child(Kit.Gunship.flare_model() if which == 6 else Node3D.new())
		if which > 6 and LOOSE[which] not in ["arm", "forearm", "head", "doll face", "thing", "nozzle"]:
			root.free()
			root = Kit.model(LOOSE[which])
	else:
		root.add_child(Soda.can(Soda.sold()[(which - LOOSE.size()) % Soda.sold().size()]))
	return root

# Something falls out of the friend's gun, or is thrown away: a part of the gun by the part's name, "shells", or "can" and which.
func lets_fall(what: String, i: int, speed: Vector3) -> void:
	var of := guns[clampi(i, 0, 1)]
	var gun: Node3D = of.get_child(-1) if of.get_child_count() > 0 and rests[clampi(i, 0, 1)] else null
	if what == "shells":
		var mag: Node3D = gun.get_node_or_null("mag") if gun else null
		var id := held.get_slice(" ", 0)
		for mesh: Mesh in Guns.empties(id, int(held.get_slice(" ", 1))) if mag else []:
			var one := MeshInstance3D.new()
			one.mesh = mesh
			mag.add_child(one)
			arena.toss(one, speed + Vector3(randfn(0, 0.2), randfn(0, 0.2), randfn(0, 0.2)), "shell" if id == "sawed_off" else "brass").remove_from_group("gibs")
			one.free()
	elif what == "flare":
		var stick := Kit.Gunship.flare_model()
		add_child(stick)
		stick.global_position = parts[-1].global_position
		Kit.Gunship.Flare.lit(arena.toss(stick, speed, "flare_can"), arena, "orange" if i else "red")
		stick.free()
	elif what == "steel": # the friend didn't want the gun
		if loose.has(i) and i >= LOOSE.size() + Soda.sold().size():
			Reach.gun_flies(arena, loose[i], speed)
			loose[i].queue_free()
			loose.erase(i)
	elif what in ["arm", "hair"]: # the arm or hair came out of the mystery box, in the friend's hand or on the hand
		var slot: int = out_of_the_box({what = what})
		if loose.has(slot):
			Reach.to_pieces(arena, loose[slot], speed)
	elif what.begins_with("can "):
		if what.substr(4) in Soda.sold():
			var can := Soda.can(what.substr(4), clampi(i, 0, 3))
			add_child(can)
			can.global_position = parts[-1].global_position - global_basis.y * 0.2
			Soda.flies(arena, can, speed)
			can.free()
	elif gun:
		var part: Node3D = gun.get_node_or_null(what)
		if part and part.get_child_count() and part.get_child(0) is MeshInstance3D:
			arena.toss(part.get_child(0), speed)

const Arrow := preload("res://game/arrow.gd")
const Chain := preload("res://game/chain.gd")
var chain: Node3D # the last chain the friend shot

# A friend's arrow. The arrow flies here as well, and sticks in what the arrow meets here.
func looses(at: Vector3, speed: Vector3) -> void:
	if not stats.has("flies"):
		return
	var a := Arrow.new()
	a.arena = arena
	a.from_friend = true
	a.by = self
	a.stats = stats
	a.bolt = stats.has("bolt")
	a.velocity = speed
	a.position = at
	arena.game.add_child(a)
	a.look_at(at + speed, Vector3.UP if absf(speed.normalized().y) < 0.98 else Vector3.RIGHT)

func looses_chain(at: Vector3, way: Vector3, across: Vector3, power: float) -> void:
	if not stats.has("flies"):
		return
	chain = Chain.new()
	chain.arena = arena
	chain.from_friend = true
	chain.stats = stats
	chain.power = power
	chain.way = way
	chain.across = across
	arena.game.add_child(chain)
	chain.launch({}, at)
	for a: Node3D in chain.ends:
		a.by = self

func fly(delta: float) -> void:
	for d: Array in drones.values():
		var now := between(d[2], clock)
		if now:
			var launch: bool = d[1] == "rocket" and not d[0].visible
			d[0].show()
			d[0].global_transform = now[0][1].interpolate_with(now[1][1], now[2]).scaled_local(d[0].scale)
			if launch:
				arena.sounds.passing("exhaust", d[0], d[0].global_position)
			Kit.turn(d[0], d[1], delta)
			if d[1] in ["drone", "apache", "kamikaze"] or d[1].begins_with("judge"):
				var dt: float = maxf(0.025, now[1][0] - now[0][0])
				var speed: Vector3 = (now[1][1].origin - now[0][1].origin) / dt
				match d[1]:
					"judge", "judge_wide", "judge_thin": arena.sounds.engine(d[0], "inferno", 0.86 + 0.03 * minf(9, speed.length()), -4)
					"apache": arena.sounds.engine(d[0], "rotor", 1.0, -3)
					"drone": arena.sounds.engine(d[0], "quad", 0.87 + minf(speed.length() * 0.025, 0.5), -3)
					"kamikaze":
						var mark: Array = drones.get(d[0].get_meta("siren_target", -1), [])
						var diving: bool = not mark.is_empty() and mark[0].visible
						d[4] = d[4] + delta if diving else 0.0
						Kit.Dart.widens(d[0].get_meta("ribbon"), d[0].global_position.distance_to(arena.player.position), diving)
						Kit.Dart.flyby(arena, d[0], speed, d[4] if diving else -1.0, mark[0].global_position if diving else Vector3.ZERO, -3)
			tie(d)
		var gun: Node3D = d[0].get_node_or_null("gun")
		if gun:
			d[4] -= delta
			var way: Vector3 = d[3] if d[4] > 0 else -d[0].global_basis.z.normalized()
			var to: Basis = d[0].global_basis.orthonormalized().inverse() * Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.97 else Vector3.RIGHT)
			gun.basis = gun.basis.orthonormalized().slerp(to, 1 - exp(-delta * (40 if d[4] > 0 else 8)))

# A friend's shot. If the shot began nearer to a drone or machine of the friend than to the friend, the drone or machine fired the shot, and the gun on the machine points there.
func shoots(from: Vector3, to: Vector3) -> void:
	var least := from.distance_to(global_position + Vector3.UP * 1.4)
	var by: Array = []
	for d: Array in drones.values():
		var far := from.distance_to(d[0].global_position)
		if d[0].has_node("gun") and far < least:
			least = far
			by = d
	for d: Array in drones.values():
		if d[1] == "mech_gun" and from.distance_to(d[0].global_position) < 2.2:
			by = d
	if by and from.distance_to(to) > 0.1:
		var kind: String = by[1]
		var barrel: Node3D = by[0].get_node_or_null("gun") if kind != "mech_gun" else by[0]
		if not barrel.has_meta("fire"):
			barrel.set_meta("fire", Fire.at_end(barrel, "smg" if kind == "drone" else "minigun", barrel.global_transform.affine_inverse() * from, {drone = 0.7, mech_gun = 1.3}.get(kind, 2.2)))
		barrel.get_meta("fire").go()
		Fire.smokes(arena, "smg" if kind == "drone" else "minigun", 0, Color.WHITE, from, from.direction_to(to))
		arena.brass.out({drone = "drone", mech_gun = "minigun"}.get(kind, "cannon"), barrel.global_position, barrel.global_basis.x.normalized())
		by[3] = from.direction_to(to)
		by[4] = 1.0

# The two entries of a track on either side of this moment, and how far the moment is from one to the other. Older entries are thrown away.
static func between(track: Array, at: float) -> Array:
	while track.size() > 2 and track[1][0] <= at:
		track.pop_front()
	if not track:
		return []
	if track.size() == 1:
		return [track[0], track[0], 0.0]
	return [track[0], track[1], clampf(inverse_lerp(track[0][0], track[1][0], at), 0, 1)]

const FASTEST := 9.0 # metres a second that anybody runs. A friend who was faster while the line stood still has been put somewhere else

# Where the friend is on that way, coming from where the player saw the friend last. When the line has stopped for a moment friends are far behind, and
# hurry there instead of being there at once. now: what `between` says.
static func catch_up(last: Vector3, now: Array, delta: float) -> Vector3:
	var step: float = now[0][1].distance_to(now[1][1])
	var secs := maxf(now[1][0] - now[0][0], 0.01)
	if step > maxf(3, secs * FASTEST): # put somewhere else
		return now[1][1]
	var to: Vector3 = now[0][1].lerp(now[1][1], now[2])
	var off := last.distance_to(to)
	var most := 0.1 + 1.5 * step * delta / secs # as fast as the friend really goes, and a little faster
	return to if off < most or off > 14 else last.move_toward(to, maxf(most, off * minf(delta * 8, 1)))

# Which attachment that is.
# The standard parts on a gun (sets.gd) as one number, and back: a bit for each part that the gun can have.
static func parts_as(id: String, extras: Dictionary) -> int:
	if id == "bone":
		return Guns.Extras.Sets.Bones.as_number(extras, Guns.Extras.Sets.of(id))
	var all: Array = Guns.Extras.Sets.of(id)
	var sum := 0
	for part: String in extras.values():
		sum |= 1 << all.find(part)
	return sum

static func parts_of(id: String, sum: int) -> Dictionary:
	if id == "bone":
		return Guns.Extras.Sets.Bones.from_number(sum, Guns.Extras.Sets.of(id))
	var all: Array = Guns.Extras.Sets.of(id)
	var on := {}
	for i in all.size():
		if sum & 1 << i:
			on[Guns.Extras.ALL[all[i]].place] = all[i]
	return on

static func fit_of(what: String) -> String:
	var more := int(what.get_slice(" ", 2))
	return Guns.FITS.keys()[more - 1] if more and Guns.FITS.values()[more - 1].gun == what.get_slice(" ", 0) else ""

func flash() -> void:
	if not stats.has("flies") and stats.get("mode") != "swing":
		lit = FLASH
	if stats.has("shells"):
		arena.brass.out(held.get_slice(" ", 0), guns[0].global_transform * Vector3(0.05, 0.03, -0.06), guns[0].global_basis.x.normalized())
	if fire.kind and not stats.has("hushed"):
		fire.go(arena)
		Fire.smokes(arena, fire.kind, int(held.get_slice(" ", 1)), Color(stats.glow), muzzle.global_position, -guns[0].global_basis.z.normalized(), fire.ports)

func hold(what: String) -> void:
	if what == held:
		return
	held = what
	rests = [[], []]
	for g in guns:
		for old in g.get_children():
			if old not in [muzzle, fire]:
				old.queue_free()
	var id := what.get_slice(" ", 0)
	var level := int(what.get_slice(" ", 1))
	var fit := fit_of(what)
	var made := Guns.make(id, level, fit, parts_of(id, int(what.get_slice(" ", 3))))
	stats = made.stats
	var parts: Dictionary = made.extras
	muzzle.position = Vector3(0, 0.02, stats.muzzle)
	fire.position = muzzle.position
	fire.suits(id, level, Color(stats.glow), Guns.Extras.Sets.vents(parts, stats.muzzle))
	for i in 2 if stats.has("dual") else 1:
		var one := Guns.model(id, level, true, fit)
		if stats.has("dual"):
			one.get_node("left").hide()
			if i: # that hand is a left one
				one.get_node("right").scale.x = -1
		Guns.Extras.put_on(one, id, parts) # the same parts in the same order, because `snap_hands` counts the parts of the gun
		var torch: String = Guns.Extras.lit(parts, "torch")
		if torch:
			one.get_node(torch).get_meta("shines").add_child(Guns.Extras.Torch.light(torch, id, fit, parts, Guns.Extras.Torch.FRIENDS))
		if stats.get("mode") == "swing": # before the gun, which is always the last
			guns[i].add_child(Trail.of_blade(guns[i], Trail.SCYTHE, self, Callable(), {paint = stats.glow}))
		guns[i].add_child(one)
		for part: Node3D in one.get_children():
			rests[i].append([part, part.transform, part.visible, false])
	flare.light_color = Color(stats.glow).lerp(Color("ffc060"), 0.5)

# --- What the friend's body is made of ---

# from, to: only the rows of blocks from there to there, counted from the bottom, because a cap can fly off (sitter.gd).
static var sewn := {} # what `painted` has painted already, by the name, the look and which rows

func painted(name: String, from := 0, to := 99) -> ArrayMesh:
	var key := [name, who, look().color, from, to]
	if key not in sewn:
		sewn[key] = paint(name, from, to)
	return sewn[key]

func paint(name: String, from: int, to: int) -> ArrayMesh:
	var d: Vector3i = BLOCKS[name]
	var piece := {size = Limbs.SHADE[name], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO}
	var rng := Arena.seeded(hash([name, who]))
	for i in d.x * d.y * d.z:
		var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
		var color: Variant = call("paint_" + name, c, d) if c.y >= from and c.y <= to else null
		piece.solid.append(int(color != null))
		piece.paint.append(color * Color(Color.WHITE * rng.randf_range(0.84, 1.12), 1) if color != null else Color.BLACK)
	return Gore.mesh_of(Gore.arrays(Gore.snapshot(piece, piece.solid)))

# The front is z 0. A work jacket, open over a shirt, with a strap in the friend's colour across the jacket.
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
	if c.y == d.y - 1 and c.x in [4, 5, 6, 7]: # a scarf in the friend's colour
		return Color(look().color) * 0.85
	if c.z == 0 and c.y > 1 and c.x in [5, 6]:
		return Color(look().skin) if c.y == 3 else Color("8a8474")
	return Color(look().coat) * (1.12 if c.x < 2 or c.x > d.x - 3 else 1.0)

# A flat cap with a band in the friend's colour, a tired face, and a beard on some.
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
