extends Node3D
# Your own body: arms from your shoulders to whatever your hands hold, legs that walk under you when you look down, the shadow
# you cast, and a left hand that lets go of a light gun to hold a railing, lean on a wall or keep a zombie off you.
# `step` decides 60 times a second where the player's feet go, `show_at` draws the whole body for every frame in between.
# Everything here is placed in the world, not on the player, so a foot stays where the foot was put down.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Armory := preload("res://game/armory.gd")
const Near := preload("res://game/near.gd")
const Bodies := preload("res://game/bodies.gd")
const THIGH := 0.44
const SHIN := 0.43
const ANKLE := 0.1
const HIPS := 0.92 # how high the hips are
const BEHIND := 0.18 # your eyes are in front of your hips
const TOES := 0.02 # and your feet a little less
const REACH := 0.6 # a foot further off than this has to come along
const SHAPES := { # size, and how many blocks
	hips = [Vector3(0.35, 0.32, 0.21), Vector3i(8, 7, 5)], thigh = [Vector3(0.18, 0.48, 0.2), Vector3i(4, 11, 5)],
	shin = [Vector3(0.15, 0.44, 0.17), Vector3i(4, 10, 4)],
	upper = [Vector3(0.082, 0.082, 0.33), Vector3i(6, 6, 22)], cape = [Vector3(0.124, 0.112, 0.4), Vector3i(8, 7, 20)], fore = [Vector3(0.068, 0.068, 0.3), Vector3i(5, 5, 21)], boot = [Vector3(0.14, 0.15, 0.32), Vector3i(4, 4, 8)]}
const LIGHT := ["pistol", "revolver", "sawed_off", "smg"] # guns you can hold in one hand; the rest need both
const UPPER := 0.3 # from your shoulder to your elbow
const FORE := 0.28 # and on to your wrist
const ARM := UPPER + FORE - 0.012 # never quite straight
const SHOULDER := 0.12 # how far your shoulders are behind your eyes
const GIVES := 0.17 # and how far one comes along when you reach for something
const TAUT := 1.05 # the arm may be drawn this much longer than the real length before the gun has to come nearer
const EASY := 0.95 # share of your arm you use to lean on something, so the elbow stays bent
const PROPS := 0.77 # and share of your arm between you and the floor while you push yourself up: a straight arm looks like a pole (the user)
const LEANS_ON := Vector3(0.21, -0.2, -0.05) # and the shoulder over that arm, pushed ahead by your weight, so you see the elbow. Any further ahead and you'd see where the arm ends
const NEAR := 1.7 # a zombie this near, in front of you, and your hand comes up
const BENDS := 0.42 # how far your wrist does, at most, in radians
# How far you turn into what you hold. A pistol you hold square in front of you.
const STANCE := {pistol = 0.1, revolver = 0.1, bow = 0.75, minigun = 0.45, gravity = 0.45, tesla = 0.55, scythe = 0.3}
const CLOTH := Color("39424a")
const SLEEVE := Color("45432f")
const LEATHER := Color("4c3524")
const SPLASH := 3.2 # metres in which blood gets on the player's clothes
const SOAKS := 0.4 # how much of the piece right beside the blood, and less and less the more is on there already
const SOAKED := 0.75 # and never more
const DRIES := 14.0 # seconds until the blood is brown
const WEARS := 0.006 # share of the blood a second. Cloth keeps blood longer than steel does,
const WASHES := 0.05 # but not in the rain

var me: CharacterBody3D
var feet: Array[Dictionary] = [] # right and left. at: where the foot is, was: a step ago, down: standing on the foot, t: how far through the air, from: where the foot left, yaw, tip: the toes up or down
var facing := 0.0 # your hips, which turn after your eyes
var facing_was := 0.0
var bob_was := 0.0
var hips: MeshInstance3D
var stains := {} # what the player wears, [name, side]: {on: the piece, look: the material of that piece alone, blood: 0-1}
var dry := 1.0 # how dry all that is
var stained := false
var bare := [false, false] # which of the player's boots an enemy has (last.gd)
var legs: Array[Array] = [[], []] # thigh, shin and boot of each
const SHADE := {chest = Vector3(0.36, 0.5, 0.24), shoulders = Vector3(0.48, 0.2, 0.26), head = Vector3(0.21, 0.27, 0.25)}
var shade := {} # what throws the rest of the player's shadow, never seen on screen: the player's chest, neck and head

var palm := Node3D.new() # the player's left hand while the hand isn't on the gun. The palm is down, and the hand points ahead
var cape: MeshInstance3D # your left shoulder
var arms: Array[Array] = [[], []] # right and left: the upper arm and the forearm
var out := 0.0 # how far the hand has gone from the gun to what the hand touches, 0-1
var on := "" # rail, wall or zombie
var spot := Transform3D() # where the hand belongs
var held := Transform3D() # and where the hand is, on the way there
var held_was := Transform3D()
var quiet := 9.0 # seconds since you last shot
var look_again := 0
var tired := 0.0 # seconds until the hand tries again, after something got out of reach
var foe: Node3D # who you hold off
var grab := Vector3.ZERO # where the player's fist is on the zombie, as the grabbed piece sees the place
var grab_on := 0 # the zombie's chest or head
var rub := 0.0
var landed := false # the hand really is there, and not only on the way
var since := 0.0 # seconds since the hand landed, or since the hand came up
var slips := 0.0 # seconds the zombie has been out of reach
var place: Callable # where the hand is while something else has the hand (hold_on)
var grips := false # and whether the hand is a fist then
var booted := 9.0 # seconds since the player's boot went into an enemy (throat.gd)
var kicked := 9.0 # seconds since your right boot went for something on the floor (rest.gd)
var stamps := false # on the limb, and not through the limb
var only_boot := false # and the gun has nothing to do with the kick
var lifts := 0.0 # how far the right hand has lifted the gun over the left arm, 0-1
var glued := 0.0 # 1 while the player's fist goes exactly where the zombie's chest goes. A blow shakes the fist off for a moment

func _init(player: CharacterBody3D) -> void:
	me = player
	top_level = true
	hide() # until you've been put somewhere
	hips = part("hips", 0)
	cape = part("cape", 1)
	cape.hide()
	for i in 2:
		for n: String in ["thigh", "shin", "boot"]:
			legs[i].append(part(n, i))
		for n: String in ["upper", "fore"]:
			arms[i].append(part(n, i))
		feet.append({at = Vector3.ZERO, was = Vector3.ZERO, down = false, t = 1.0, from = Vector3.ZERO, yaw = 0.0, tip = 0.0, phase = 0.0})
	for n: String in SHADE:
		shade[n] = Arena.mesh_box(SHADE[n], Arena.matte(Color.BLACK))
		shade[n].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(shade[n])
	Armory.shape(palm, "open", -1)
	Armory.shape(palm, "fist", -1, Vector2(0.026, 0), "fist").hide()
	palm.hide()
	add_child(palm)
	Arena.show_in_the_dark(self)

static var sewn := {} # [name, side, whether an enemy has that boot]: the shape of each piece. Everybody has the same pieces, and a friend's whole body cost a step of 20 ms

func part(name: String, side: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var key := [name, side, bare[side]]
	if key not in sewn:
		sewn[key] = sew(name, side)
	m.mesh = sewn[key]
	wears(m, [name, side])
	add_child(m)
	return m

func sew(name: String, side: int) -> ArrayMesh:
	var d: Vector3i = SHAPES[name][1]
	var piece := {size = SHAPES[name][0], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO}
	var rng := Arena.seeded(hash([name, side]))
	for i in d.x * d.y * d.z:
		var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
		var out := c.x if side else d.x - 1 - c.x # 0 on the outside of the leg
		var color: Variant = call("paint_" + name, c, d, out, side)
		piece.solid.append(int(color != null))
		piece.paint.append(color * Color(Color.WHITE * rng.randf_range(0.82, 1.14), 1) if color != null else Color.BLACK)
	return Gore.mesh_of(Gore.arrays(Gore.snapshot(piece, piece.solid)))

# --- Blood on the player's clothes ---

# Each piece of clothing has a material alone, so the leg beside a burst enemy is red and the other leg hardly is.
func wears(m: MeshInstance3D, key: Array) -> void:
	if key not in stains:
		var look: ShaderMaterial = Arena.cloth.duplicate()
		look.set_shader_parameter("soiled", Vector3.ZERO)
		stains[key] = {look = look, blood = 0.0, nr = float(stains.size() % 13)}
	stains[key].on = m
	m.material_override = stains[key].look

# A body bleeds there: whatever the player wears nearby gets some of the blood. What the player sees far below counts as near, because blood falls.
func splashed(at: Vector3, power: float) -> void:
	for key: Array in stains:
		var piece: Dictionary = stains[key]
		if not is_instance_valid(piece.on):
			continue
		var off: Vector3 = (piece.on if key[0] != "cape" else arms[1][0]).global_position - at # the shoulder is only put in place when the player can see the shoulder
		var far := Vector3(off.x, off.y * (0.45 if off.y < 0 else 1.0), off.z).length()
		if far < SPLASH:
			piece.blood += (SOAKED - piece.blood) * minf(power * SOAKS * (1 - far / SPLASH) ** 2 * randf_range(0.3, 1.7), 1)
			stained = true
	dry = minf(dry, maxf(dry - power * 0.5, 0))

# Blood gets brown, wears off, and rain washes the blood out.
func dries(delta: float, rain: float) -> void:
	if not stained:
		return
	dry = minf(dry + delta / DRIES, 1)
	stained = false
	for piece: Dictionary in stains.values():
		piece.blood = maxf(piece.blood - delta * lerpf(WEARS, WASHES, rain), 0)
		stained = stained or piece.blood > 0
		Near.tell(piece.look, "soiled", Vector3(piece.blood, dry, piece.nr))

# An enemy has the player's boot, or the player has found another pair.
func bares(i: int, on := true) -> void:
	if bare[i] == on:
		return
	bare[i] = on
	for k: int in [1, 2]:
		var was: MeshInstance3D = legs[i][k]
		legs[i][k] = part(["thigh", "shin", "boot"][k], i)
		legs[i][k].transform = was.transform
		legs[i][k].visible = was.visible
		was.queue_free()

# Each of the paint functions gives the colour of a block, or null for none. The front is z 0.

# The player's left shoulder, from the collar to where the arm begins. The player only sees the shoulder when the shoulder is in front of the player (reach.gd).
func paint_cape(c: Vector3i, d: Vector3i, _out: int, _side: int) -> Variant:
	var edge := int(c.x in [0, d.x - 1]) + int(c.y in [0, d.y - 1])
	if edge == 2 or c.z > 15 and edge or c.z > 17 and (c.x in [1, d.x - 2] or c.y in [1, d.y - 2]):
		return null
	if c.z == 13 and c.y > 1: # a seam
		return Color("2a291e")
	if c.y == d.y - 1 and c.x in [2, 3, 4, 5] and c.z in [5, 6, 7, 8, 9]: # a patch of leather, for the strap of a rifle
		return LEATHER * (1.0 if c.x in [2, 5] or c.z in [5, 9] else 1.25)
	return Color("3f3e30")

func paint_hips(c: Vector3i, d: Vector3i, _out: int, _side: int) -> Variant:
	var edge := (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1)
	if edge or c.y < 2 and c.x in [3, 4]:
		return null
	if c.y == 3: # the belt, with shells in the loops
		return Color("c49a45") if c.z == 0 and (c.x in [3, 4] or c.x % 2 == 0) else Color("8a2a1e") if c.z == 0 else Color("2a1b10")
	if c.y > 3: # your jacket hangs open over a shirt
		return Color("6f6a5c") if c.x in [3, 4] and c.z < 4 else Color("2c2b22") if c.x in [2, 5] and c.z == 0 or c.y == 4 else Color("3f3e30")
	return CLOTH

func paint_thigh(c: Vector3i, d: Vector3i, out: int, side: int) -> Variant:
	if (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1):
		return null
	if side == 0 and c.y in [4, 8]: # the straps of a holster
		return Color("15130f")
	if side == 0 and out == 0 and c.y in [5, 6, 7] and c.z in [1, 2, 3]:
		return LEATHER * 0.8
	if out == 0 and c.y in [4, 5, 6] and c.z in [1, 2, 3]: # a pocket
		return CLOTH * (0.7 if c.y == 6 else 1.2)
	if c.y < 3 and c.z == 0: # patched knees
		return LEATHER
	return CLOTH

func paint_shin(c: Vector3i, d: Vector3i, out: int, side: int) -> Variant:
	if (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1):
		return null
	if c.y > 8 and c.z == 0:
		return LEATHER
	if bare[side] and c.y < 6: # no boot any more: what's left of a sock, and skin
		return Color("6e1512") if (c.x * 5 + c.y * 3 + c.z) % 7 == 0 else Color("b98a6c") if c.y < 4 else Color("77716a") * (0.7 if c.x % 2 else 1.0)
	if c.y < 5: # boots, laced
		return Color("b8a076") if c.z == 0 and c.y % 2 else LEATHER * (0.6 if c.y == 4 else 0.85)
	if c.y < 7 and (c.x + c.z * 3 + side) % 4 == 0:
		return Color("2e2418") # mud
	return CLOTH * (0.85 if out == 0 else 1.0)

func paint_boot(c: Vector3i, d: Vector3i, _out: int, side: int) -> Variant:
	if bare[side]:
		if (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1) or c.y == 3 or c.y == 2 and c.z < 3:
			return null
		return Color("6e1512") if c.y == 0 or (c.x + c.z * 3) % 5 == 0 else Color("b98a6c")
	if (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1) or c.y == 3 and c.z < 4 or c.y == 2 and c.z < 2:
		return null
	if c.y == 0:
		return Color("1a1613") if c.z != 5 else null # there's a heel
	if c.z < 2: # the toe cap
		return LEATHER * 1.35
	if c.y == 2 and c.z == 2 or c.y == 3 and c.z == 4:
		return Color("b8a076") if c.x in [1, 2] else LEATHER
	return LEATHER

# Arms run along z, from the end that is nearer to the player. The outside is at `out` 0.

func paint_upper(c: Vector3i, d: Vector3i, out: int, _side: int) -> Variant:
	if (c.x == 0 or c.x == d.x - 1) and (c.y == 0 or c.y == d.y - 1):
		return null
	if c.z in [6, 7] and out == 0: # a badge, half torn off
		return Color("8a7a4a") if c.y in [2, 3] else SLEEVE
	return SLEEVE * (0.8 if c.z == 17 or c.z == 15 and c.y > 2 else 1.0) # the sleeve creases towards the elbow

func paint_fore(c: Vector3i, d: Vector3i, out: int, side: int) -> Variant:
	var edge := (c.x == 0 or c.x == d.x - 1) and (c.y == 0 or c.y == d.y - 1)
	if edge:
		return null
	if c.z > 18: # the glove
		return Color("c49a45") if c.z == 19 and c.y == d.y - 1 and c.x in [1, 2] else Color("1f1b18")
	if c.z > 16: # your wrist
		return null if c.x in [0, d.x - 1] or c.y in [0, d.y - 1] else Color("b98a6c")
	if c.z > 14: # the sleeve is rolled up once
		return SLEEVE * 1.25
	if c.z < 6 and (out == 0 or c.y == 0): # a patch on the elbow
		return LEATHER * 1.1
	if side == 0 and c.z == 10: # a strap
		return Color("2a1b10")
	return SLEEVE * (0.8 if c.z == 7 or c.z == 4 and c.y > 1 else 1.0)

# --- Where your feet go ---

func step(delta: float) -> void:
	if hips.visible == me.fall.legs_away(): # flat on your back, your boots would be in front of your gun
		for n: Node3D in [hips] + legs[0] + legs[1]:
			n.visible = not me.fall.legs_away()
	touch(delta)
	if me.arena.arrival and me.arena.arrival.carries():
		me.arena.arrival.dangle(feet, delta)
		bob_was = me.bob
		return
	if me.edge.how or me.edge.helping:
		facing_was = facing
		facing = lerp_angle(facing, me.rotation.y, 1 - exp(-delta * 7))
		bob_was = me.bob
		if me.edge.how:
			me.edge.dangle(feet, delta)
			if me.last.enters:
				me.last.boots_first(feet)
		else:
			me.edge.helping.lies(feet)
		return
	if me.last.lies():
		bob_was = me.bob
		me.last.legs(feet, delta)
		return
	if me.holds.mount():
		facing_was = facing
		facing = me.rotation.y
		bob_was = me.bob
		me.holds.mount().boots(feet)
		return
	if me.sled.body:
		facing_was = facing
		facing = lerp_angle(facing, atan2(-me.sled.way.x, -me.sled.way.z) - 0.6, 1 - exp(-delta * 9))
		bob_was = me.bob
		me.sled.boots(feet)
		return
	if me.flight.how or me.hurdle.how:
		facing_was = facing
		facing = lerp_angle(facing, me.rotation.y, 1 - exp(-delta * 6))
		bob_was = me.bob
		if me.flight.how:
			me.flight.dangle(feet, delta)
		else:
			me.hurdle.swings(feet)
		return
	if me.fall.how == "lands" and me.fall.helpless():
		facing_was = facing
		facing = lerp_angle(facing, me.rotation.y, 1 - exp(-delta * 9))
		bob_was = me.bob
		me.flight.kneels(feet, delta)
		return
	var here := me.position
	var flat := Vector3(me.velocity.x, 0, me.velocity.z)
	var speed := flat.length()
	var way := flat / speed if speed > 0.3 else Vector3.ZERO
	var walking: bool = speed > me.SPEED * 0.3
	var mine := me.basis.inverse() * flat
	facing_was = facing
	var aside := clampf(mine.x / me.SPEED, -1, 1) * (0.55 if mine.z > 1 else -0.55) # your hips turn the way you go
	facing = lerp_angle(facing, me.rotation.y + aside if walking else lerp_angle(me.rotation.y, me.feet, 0.7), 1 - exp(-delta * 11))
	var turn := Basis(Vector3.UP, facing)
	var beat: float = maxf((me.bob - bob_was) / delta, 1) # how fast the steps come
	bob_was = me.bob
	var hold := lerpf(PI * 1.15, PI * 0.62, clampf((speed - 1) / 3, 0, 1)) # how long a foot stays down: the faster, the shorter
	var low := maxf(clampf((1.1 - me.head.position.y) / 0.6, 0, 1) * float(me.reach.much <= 0 and me.fall.how != "lands"), me.arena.lean.hung) # on your back, with your feet out in front of you
	var stairs := signf(me.climb) * float(absf(me.climb) > 0.5)
	var lead := minf(speed * hold / beat / 2, 0.36 if stairs else 0.5)
	for i in 2:
		var f := feet[i]
		var side := 1.0 - i * 2
		var under := me.basis.z * TOES + turn.x * side * 0.11
		var phase := fposmod(me.bob - PI * (1 - i), TAU) # 0 as the foot lands
		var came_round: bool = phase < f.phase
		f.phase = phase
		f.was = f.at
		if (f.at - here).length() > 3: # you've been put somewhere else
			f.at = here + under
			f.was = f.at
			f.down = false
			f.t = 1.0
		if me.in_air > 0.04 or low > 0: # the feet hang
			var hang := under + me.basis.z * (0.02 + 0.2 * i) - flat * 0.03 + Vector3.UP * (0.2 + 0.1 * i)
			if low > 0:
				var ahead: Vector3 = -me.basis.z if me.arena.lean.hung <= 0 else me.arena.lean.way * (2.4 + 0.25 * sin(me.breath * 2.1 + i * 2)) # down the slope, kicking
				hang = under + ahead * (0.34 - 0.1 * i) * low + turn.x * side * 0.08 + Vector3.UP * 0.05 * low
			f.from = (f.at - f.was if f.down else f.from).lerp(hang, 1 - exp(-delta * 9)) if not f.down else f.at - here
			f.down = false
			f.t = 1.0
			f.at = here + f.from
			f.tip = lerpf(f.tip, 1.1 * low if low > 0 else -0.5, 1 - exp(-delta * 9))
			f.yaw = facing
			continue
		if f.down:
			var off: Vector3 = f.at - here - under
			off.y = 0
			var idle: bool = not walking and feet[1 - i].down and (off.length() > 0.12 or absf(angle_difference(f.yaw, facing)) > 0.6)
			if walking and phase > hold and phase < TAU - 0.6 or off.length() > REACH or idle:
				f.down = false
				f.t = 0.0
				f.from = f.at - here
			else: # the heel comes up before the rest does
				f.tip = lerpf(f.tip, -0.55 * smoothstep(hold * 0.55, hold, phase) * float(walking), 1 - exp(-delta * 30))
				continue
		var fell: bool = f.t >= 1 # both come down at once, one ahead of the other
		f.t = maxf(f.t + delta * (0.5 if walking else 6.5), (phase - hold) / (TAU - hold) if walking and not came_round else 0.0)
		var to := under + way * lead * (0.1 + 0.6 * i if fell else 1.0)
		var ground := floor_at(here + to, here)
		if f.t >= 1 or walking and came_round:
			f.at = ground
			f.down = true
			me.arena.pools.treads(me, f.at, Basis(Vector3.UP, f.yaw) * Vector3.FORWARD) # out of a pool the boots leave prints
			f.tip = 0.2 * float(walking)
			f.yaw = facing - side * 0.12
			continue
		to.y = ground.y - here.y
		var way_there: Vector3 = f.from.lerp(to, smoothstep(0, 1, f.t))
		if stairs != 0: # over the edge of the next step: up first and then ahead, or ahead first and then down
			way_there.y = lerpf(f.from.y, to.y, smoothstep(0, 0.65, f.t) if stairs > 0 else smoothstep(0.35, 1, f.t)) + sin(f.t * PI) * 0.09
		f.at = here + way_there + Vector3.UP * (sin(f.t * PI) * lerpf(0.05, 0.13, minf(speed / me.SPEED, 1)) + sin(minf(f.t * 1.6, 1) * PI) * 0.16 * me.dash)
		f.tip = lerpf(-0.75, 0.3, f.t) * minf(speed / me.SPEED, 1)
		f.yaw = lerp_angle(f.yaw, facing - side * 0.12, 1 - exp(-delta * 12))
	kicked += delta
	if kicked < BOOT[-1][0]:
		put_boot_in(here)
	boot(delta)

# When the boot is where, ahead of the player and up: drawn back, there, and home again.
const BOOT := [[0.0, -0.05, 0.0, 0.0, 0.0], [0.07, -0.22, 0.24, 0.1, 0.34], [0.14, 0.78, 0.3, 0.34, 0.42], [0.2, 0.92, 0.46, 0.44, 0.05], [0.42, 0.05, 0.0, 0.05, 0.0]] # seconds, ahead and up for a kick, ahead and up for a stamp

func put_boot_in(here: Vector3) -> void:
	var n := 1
	while kicked > BOOT[n][0]:
		n += 1
	var u := inverse_lerp(BOOT[n - 1][0], BOOT[n][0], kicked)
	u = u * u if n == 2 else smoothstep(0, 1, u)
	var at := Vector2(BOOT[n - 1][3 if stamps else 1], BOOT[n - 1][4 if stamps else 2]).lerp(Vector2(BOOT[n][3 if stamps else 1], BOOT[n][4 if stamps else 2]), u)
	var f := feet[0]
	f.at = here - me.basis.z * at.x + me.basis.x * 0.07 + Vector3.UP * at.y
	f.down = false
	f.t = 0.9
	f.from = f.at - here
	f.tip = (0.5 if not stamps else -0.15) * sin(PI * minf(kicked / 0.3, 1))
	f.yaw = me.rotation.y

# Your right foot leaves the floor, and goes up and out in front of you.
func boot(delta: float) -> void:
	booted += delta
	if booted > 0.44:
		return
	var f := feet[0]
	var much := smoothstep(0, 0.09, booted) * (1 - smoothstep(0.2, 0.44, booted))
	var stands: Vector3 = me.position + me.basis * Vector3(0.12, 0, 0.05)
	f.at = stands.lerp(me.position + me.basis * Vector3(0.03, 0.98 + clampf(me.camera.rotation.x, -0.4, 0.2) * 0.4, -0.78), much) + Vector3.UP * sin(clampf(much, 0, 1) * PI) * 0.12
	f.tip = 1.15 * much
	f.yaw = me.rotation.y
	f.down = false
	f.t = 1.0
	f.from = f.at - me.position

# What a foot stands on. On the stairs the spot is the middle of a step, and never over an edge.
func floor_at(at: Vector3, here: Vector3) -> Vector3:
	var arena: Node3D = me.arena
	if arena.next and absf(me.climb) > 0.5:
		var well: Rect2 = arena.stairwell(arena.wave)
		if well.has_point(Vector2(at.x, at.z)):
			var run: float = well.size.y / arena.STEPS
			at.z = well.position.y + (floorf((at.z - well.position.y) / run) + 0.5) * run
	for back in [0.0, 0.5, 0.8]:
		var spot := at.lerp(here, back)
		var hit: Dictionary = arena.ray(Vector3(spot.x, here.y + 0.7, spot.z), Vector3(spot.x, here.y - 0.9, spot.z), Arena.SOLID)
		if hit:
			return hit.position
	return Vector3(here.x, here.y, here.z)

# --- Your left hand ---

# Something has the hand (holds.gd): the hand goes there, off whatever gun the player holds, and stays exactly there until lets_go. where: returns a
# Transform3D in the world, and is asked before every frame. `facing_point` makes one from a spot on something. shape: "fist" or "open".
func hold_on(where: Callable, shape := "fist") -> void:
	place = where
	grips = shape == "fist"

func lets_go() -> void:
	place = Callable()

# A fist at that place, on the end of the player's forearm: no wrist bends. into: which way the fist reaches.
func clenched(at: Vector3, into: Vector3) -> Transform3D:
	var wrist := at - into * 0.1
	var elbow: Vector3 = fold(-1, wrist, (me.camera.global_basis * Vector3(-0.6, -0.5, 0.8)).normalized())[1]
	var along := (wrist - elbow).normalized()
	return Transform3D(Basis.looking_at(along, Vector3.UP if absf(along.y) < 0.95 else -into), at)

# A gun the player can hold in one hand leaves the other hand free, unless the free hand has something to do.
# When the player leans out over the edge, a two-handed gun hangs from the other hand until the player uses the gun.
func hand_free() -> bool:
	return me.hands.size() == 1 and (me.weapon().id in LIGHT or me.ledge.over > 0.2 and quiet > 0.8) and me.gun.visible and me.reloading <= 0 and me.blow > me.blows.BLOW_TIME and me.aim <= 0 and me.dash < 0.2 \
		and not me.hands_full() and not me.smith.busy() and not me.fall.hand and me.drawn > me.DRAW and not me.arena.over and me.in_air < 0.3 and me.head.position.y > 1.2 and not me.tiny.is_small()

# Where the hand is already, if the hand is on something the player can hold on to when the floor leans (lean.gd).
func at_hand() -> Variant:
	return spot.origin if on in ["rail", "wall"] and out > 0.6 else null

func touch(delta: float) -> void:
	quiet = 0.0 if me.held_for > 0 or me.flash_time > 0 else quiet + delta
	look_again -= 1
	tired -= delta
	held_was = held
	if place.is_valid():
		on = "held"
		foe = null
		landed = false
		quiet = 0.0
		spot = place.call()
		held = spot
		if me.hands.size() < 2 or me.one.away >= 1: # that one is put away first
			out = move_toward(out, 1, delta / 0.12)
		return
	if on == "held":
		on = ""
	if not hand_free():
		on = ""
		foe = null
	elif hold_off(delta):
		on = "zombie"
	elif look_again <= 0:
		look_again = 3
		find()
	var previous := out
	out = move_toward(out, float(on != ""), delta / (0.15 if on == "zombie" else 0.24))
	rub -= delta
	if on in ["rail", "wall"] and out >= 0.92:
		if previous < 0.92:
			me.arena.play("rail" if on == "rail" else "glove")
			rub = 0.12
		elif rub <= 0 and me.velocity.length() > 1.5:
			me.arena.play("slide_hand", null, 1.23 if on == "rail" else 0.93)
			rub = 0.31
	if landed:
		held = held.interpolate_with(spot, lerpf(1 - exp(-delta * 20), 1, glued))
		var into := -spot.basis.y.cross(spot.basis.x).normalized() # never deeper in the zombie's chest than this spot
		held.origin -= into * maxf((held.origin - spot.origin).dot(into) - 0.02, 0)
		return
	if me.velocity.length() > 1.5: # the hand slides along with the player, and catches on things
		held.origin += Vector3(me.velocity.x, 0, me.velocity.z) * delta
		spot.origin += Vector3(me.velocity.x, 0, me.velocity.z) * delta
	held = held.interpolate_with(spot, 1 - exp(-delta * (24 if on == "zombie" else 15)))

# What's next to the player on the left, to put the hand on.
func find() -> void:
	var arena: Node3D = me.arena
	var shoulder: Vector3 = me.camera.global_transform * socket(-1, Vector3.ZERO)
	var was := on
	var ideal := spot
	on = ""
	if me.ledge.over > 0.2 and me.ledge.edge:
		on = "rail"
		ideal = me.ledge.hand()
	elif quiet > 0.9 and tired <= 0 and me.velocity.length() < 5.5:
		for ahead: Vector3 in [Vector3(-0.62, 0, -0.78), Vector3(-0.2, 0, -0.98), Vector3(-0.9, 0, -0.43)]: # the first one you can reach
			var from := me.position + Vector3.UP * 0.95 + me.basis.x * -0.1
			var way: Vector3 = me.basis * ahead
			var hit: Dictionary = arena.ray(from, from + way, Arena.SOLID | Arena.FENCE)
			if not hit or absf(hit.normal.y) > 0.3:
				continue
			var what := ""
			var there := spot
			var into: Vector3 = -hit.normal
			var top: Dictionary = arena.ray(hit.position + into * 0.12 + Vector3.UP * 0.85, hit.position + into * 0.12 + Vector3.DOWN * 0.15, Arena.SOLID)
			if top and top.position.y > hit.position.y - 0.1: # something low: a hand on top
				what = "rail"
				there = facing_point(top.position - into * 0.05, Vector3.DOWN, (into + way * 0.4).normalized())
			elif arena.ray(from, from + way * 1.1, Arena.WORLD): # a wall
				what = "wall"
				var high: Vector3 = hit.position + Vector3.UP * (0.36 + clampf(me.camera.rotation.x, -0.4, 0.4) * 0.5)
				var along_arm := (high - shoulder).slide(into).normalized() # the way your arm goes, so the wrist hardly bends
				there = facing_point(high - into * 0.03, into, (Vector3.UP * 0.7 + along_arm * Vector3(1, 0, 1)).slide(into).normalized())
				if not arena.ray(high - into * 0.2, high + into * 0.35, Arena.WORLD): # a window over a low wall
					what = ""
			else: # only the invisible fence. In a gap a real railing stands there, on a kerb, but not above the railing or above a parapet
				var ground: float = arena.floor_y(maxi(arena.wave, 1))
				var kerb: Dictionary = arena.ray(hit.position + into * 0.3, hit.position + into * 0.3 + Vector3.DOWN * 1.5, Arena.SOLID)
				var storey: float = (me.position.y - ground) / Arena.Rig.HIGH
				if arena.rig and absf(storey) > 0.5 and absf(storey - roundf(storey)) < 0.08: # on a walkway there's one wherever there's a fence
					what = "rail"
					there = facing_point(Vector3(hit.position.x, me.position.y + Arena.Rig.RAIL + 0.04, hit.position.z), Vector3.DOWN, (into + way * 0.4).normalized())
				elif kerb and kerb.position.y < ground + Arena.KERB_H + 0.1 and absf(me.position.y - ground) < 0.25:
					what = "rail"
					there = facing_point(Vector3(hit.position.x, ground + 1.14, hit.position.z) + into * 0.3, Vector3.DOWN, (into + way * 0.4).normalized())
			if what and too_far(there) < (0.04 if what == was else 0.005):
				on = what
				ideal = there
				break
	if was in ["rail", "wall"] and on == "":
		tired = 0.5
	# The hand stays where the player put the hand until the player has gone too far.
	if on != was or me.velocity.length() > 1.5 or ideal.origin.distance_to(spot.origin) > 0.32 or too_far(spot) > 0.04:
		spot = ideal
	if out <= 0:
		held = spot

# How many metres you're short of putting your left hand there, with your elbow still a little bent.
func too_far(at: Transform3D) -> float:
	var wrist: Vector3 = me.camera.global_transform.affine_inverse() * (at * (palm.get_child(0).get_meta("wrist") * 0.9))
	return wrist.distance_to(socket(-1, wrist)) - ARM * EASY

# A hand here, with the palm this way and the fingers pointing that way.
func facing_point(at: Vector3, way: Vector3, ahead: Vector3) -> Transform3D:
	var x := way.cross(ahead).normalized()
	return Transform3D(Basis(x, -way, -x.cross(way).normalized()), at)

func show_hand(t: float) -> void:
	var left: Node3D = me.hands[0].get_node("left")
	if out <= 0.03:
		if palm.visible: # back on the gun
			palm.hide()
			left.visible = me.hands.size() == 1
		return
	palm.show()
	left.hide()
	if on:
		palm.get_child(0).visible = not (on == "zombie" or on == "held" and grips)
		palm.get_child(1).visible = not palm.get_child(0).visible
	var e := smoothstep(0, 1, out)
	var from: Transform3D = me.gun.global_transform * me.hands[-1].transform * left.transform # a pair: from the second gun's holster
	var to := held_was.interpolate_with(held, t)
	if place.is_valid():
		to = place.call()
	if landed and glued > 0 and can_hold(foe, 9.0, -1.0): # the hand doesn't slip on what the hand holds
		to = to.interpolate_with(contact(), smoothstep(0, 1, glued))
	var turn := from.basis.orthonormalized().get_rotation_quaternion().slerp(to.basis.orthonormalized().get_rotation_quaternion(), e)
	var at := from.origin.lerp(to.origin, e) + Vector3.UP * sin(e * PI) * 0.05
	if on in ["rail", "wall"]: # the hand shakes when the player drags the hand along
		at.y += randfn(0, 0.0025 * minf(me.velocity.length() / 4, 1))
	palm.transform = Transform3D(Basis(turn).scaled(Vector3.ONE * lerpf(0.65, 0.9 if not me.edge.how else 1.3, e)), at)
	palm.position += me.camera.global_basis * short_of(-1, me.camera.global_transform.affine_inverse() * (palm.transform * grip_of(palm).get_meta("wrist")))

# --- Holding one off ---

func can_hold(e: Variant, far: float, ahead: float) -> bool:
	if not is_instance_valid(e) or e.pieces.size() < 2 or e.health <= 0 or e.rising > 0 or e.crawling or e.parts or e.thrown or e.frozen > 0 or e.toppling > 0 or e.boss or e.slams or e.kind == "floater" or e.pieces[0].has("gone") or e.pieces[1].has("gone"):
		return false # and nobody holds off a brute with one hand, or a balloon
	var to: Vector3 = e.position - me.position
	var dist := Vector2(to.x, to.z).length()
	return dist < far and absf(to.y) < 1 and to.dot(-me.basis.z) > dist * ahead

# The player's fist goes to the zombie's jaw or a shoulder when the zombie is nearly on the player, and stays on that zombie until the zombie is dead or gone. The zombie leans on the player with all
# the zombie's weight: the player's elbow folds, the player gives way, and then the player pushes the zombie out again, slower and shakier the longer the struggle goes on.
func hold_off(delta: float) -> bool:
	if not can_hold(foe, NEAR + 0.3, 0.3):
		foe = null
		landed = false
		if tired > 0:
			return false
		var nearest := NEAR
		for e: Node3D in me.arena.get_tree().get_nodes_in_group("enemies"):
			var dist: float = Vector2(e.position.x - me.position.x, e.position.z - me.position.z).length()
			if dist < nearest and can_hold(e, NEAR, 0.6):
				nearest = dist
				foe = e
		if not foe:
			return false
		grab_on = int(randf() < 0.6)
		grab = Bodies.shape(foe.kind, ["chest", "head"][grab_on])[0] * [Vector3(randf_range(0.2, 0.36), randf_range(0.34, 0.44), -0.5), Vector3(randf_range(0.2, 0.36), randf_range(-0.42, -0.3), -0.5)][grab_on] # a shoulder, or the zombie's jaw
		since = 0.0
		slips = 0.0
	since += delta
	foe.kept = 1.0
	spot = contact()
	if out <= 0:
		held = Transform3D(spot.basis, spot.origin - me.camera.global_basis.y * 0.15)
	var wrist: Vector3 = me.camera.global_transform.affine_inverse() * (spot * (palm.get_child(1).get_meta("wrist") * 0.9))
	slips = slips + delta if short_of(-1, wrist).length() > 0.03 else 0.0
	if not landed:
		if slips == 0 and out > 0.7 and held.origin.distance_to(spot.origin) < 0.07:
			landed = true
			me.arena.play("rebuff", null, 1.14 if grab_on else 0.89)
			since = 0.0
			glued = 0.0
			me.body.speed.z += 0.35
			foe.trunk.speed.x += 2.5
	if slips > (0.2 if landed else 0.7): # the zombie doesn't come any nearer
		foe = null
		landed = false
		tired = 1.5
		return false
	if landed:
		if int((since + 0.51) / 1.13) > int((since + 0.51 - delta) / 1.13):
			me.arena.play("struggle")
		var worn := clampf(since / 7 + me.lame, 0, 1)
		var effort := 0.5 + 0.3 * sin(since * lerpf(4.4, 3.1, worn)) + 0.2 * sin(since * 6.9 + 1.3) # uneven, but never a jitter
		glued = move_toward(glued, float(foe.strike > foe.wind_up + foe.STRIKE), delta * (4 if foe.strike > foe.wind_up + foe.STRIKE else 14))
		foe.trunk.speed.x += lerpf(-66, lerpf(14, -14, worn), effort) * delta
		var pressed := clampf((0.6 - wrist.distance_to(Vector3(-0.2, -0.25, SHOULDER))) / 0.25, 0, 1)
		me.body.speed += Vector3(0.25, -0.15, 1) * (pressed * 10 - effort * 1.5) * delta
		me.neck.speed += Vector3(0.7, 0.2, 0.5 * worn * sin(since * 2.3)) * pressed * 8 * delta
		me.arms.speed += Vector3(0.1, -0.1, 0.4) * pressed * 6 * delta
	return true

# The player's fist on the zombie. The fist goes on where the player's forearm comes from, and turns no further than a wrist does.
func contact() -> Transform3D:
	var piece: Node3D = foe.pieces[grab_on].mesh
	var at: Vector3 = piece.global_transform * grab
	var into := piece.global_basis.z.normalized()
	var way: Vector3 = (at - me.camera.global_transform * Vector3(-0.2, -0.25, 0)).normalized()
	for again in 3:
		var wrist := at - way * 0.1
		var fore: Vector3 = (wrist - fold(-1, wrist, -way)[1]).normalized()
		var axis := fore.cross(into)
		way = fore.rotated(axis.normalized(), minf(fore.angle_to(into), BENDS)) if axis.length() > 0.01 else fore
	return Transform3D(Basis.looking_at(way, Vector3.UP), at - way * 0.028)

# --- Your arms ---

# What each hand is doing at the moment, or null if the hand isn't there: on a parasite, touching something, or on the gun.
func hand_of(side: int) -> Node3D:
	if me.grabbing and not (side and me.edge.how):
		return me.grabbing[side]
	if me.fall.hand and side == int(me.fall.side() < 0):
		return me.fall.hand
	if side and palm.visible:
		return palm
	if not side and me.graft2.glove and me.graft2.glove.visible:
		return me.graft2.glove
	if not me.gun.visible:
		return null
	if me.hands.size() > 1:
		return me.hands[side].get_node("right")
	return me.hands[0].get_node("left" if side or me.graft.cradling() and me.graft.braced > 0.5 else "right")

# Where a shoulder is, with that wrist there, both as the player's eyes see the places. side: 1 for the right. The shoulders hang right behind the player's
# eyes whichever way the player looks, never in front of the eyes: the shoulders hung on the player's body once, and looking down the player saw where an arm
# ends. A shoulder comes along when the player reaches for something, as long as the player doesn't see the shoulder.
func socket(side: float, wrist: Vector3) -> Vector3:
	var stance: float = STANCE.get(me.weapon().id, 0.8) * float(me.hands.size() == 1) * (1.0 + me.draw * 0.5)
	if side < 0 and me.edge.how: # the player hangs by the left arm, so the shoulder is up beside the player's ear
		var up: Vector3 = -me.edge.from_shoulder()
		up += (wrist - up).normalized() * clampf(wrist.distance_to(up) - ARM * EASY, 0, GIVES)
		return Vector3(up.x, up.y, maxf(up.z, -0.02))
	var root := Vector3(side * (0.21 - 0.05 * stance), -0.25 + 0.03 * stance * -side, SHOULDER)
	var to := wrist - root
	root += to.normalized() * clampf(to.length() - ARM * EASY, 0, GIVES)
	root = Vector3(root.x, minf(root.y, -0.2), maxf(root.z, -0.05))
	root = root.lerp(LEANS_ON * Vector3(side, 1, 1), props(side))
	return root if side > 0 else me.threshold.leads(me.reach.root(root)) # but with the player's arm in the mystery box the shoulder is in front of the eyes, and `cape` hides where the arm begins

# How much of your weight is on that arm, with the hand flat on the floor (fall.gd).
func props(side: float) -> float:
	return me.fall.raised if me.fall.planted != null and side == me.fall.side() else 0.0

# An arm never stretches. How far a hand has to come back to be on an arm, again as the player's eyes see the place.
func short_of(side: float, wrist: Vector3) -> Vector3:
	var to := socket(side, wrist) - wrist
	return to.normalized() * maxf(to.length() - ARM * TAUT, 0)

# What you can't reach comes nearer until both arms do. If your hands are too far apart for that, one lets go.
func keep_hold() -> void:
	for h in me.grabbing:
		h.position += short_of(1 if h == me.grabbing[0] else -1, h.transform * h.get_child(0).get_meta("wrist"))
	for again in 6:
		var fits := true
		for i in 2:
			var hand := hand_of(i)
			if hand and hand.get_parent() in me.hands:
				var holds: Transform3D = me.gun.transform * hand.get_parent().transform
				var by := short_of(1 - i * 2, holds * hand.transform * grip_of(hand).get_meta("wrist"))
				if by == Vector3.ZERO:
					continue
				fits = false
				if again < 5:
					me.gun.position += by
				else:
					hand.position += holds.basis.inverse() * by
		if fits:
			return

# The shape a hand has right now.
func grip_of(hand: Node3D) -> Node3D:
	return hand.get_child(int(hand.get_child_count() > 1 and hand.get_child(1).visible))

# From your shoulders to your wrists, so the arms fold and unfold whenever a hand moves.
func show_arms() -> void:
	var eyes: Transform3D = me.camera.global_transform
	for i in 2:
		var hand := hand_of(i)
		for n: MeshInstance3D in arms[i]:
			n.visible = hand != null
		if not hand:
			continue
		var side := 1.0 - i * 2
		var grip := grip_of(hand)
		var at := grip.global_transform
		var wrist: Vector3 = at * grip.get_meta("wrist")
		var way: Vector3 = (at.basis * grip.get_meta("way")).normalized()
		var arm := fold(side, wrist, way, palm.basis.y.normalized() if hand == palm and on == "wall" else eyes.basis * (Vector3(side * (3 * props(side) + lifts * (1 - i)), 0, 0) + me.threshold.JUTS * me.threshold.lead() * i)) # the elbow points outwards when the player pushes up from the floor or lifts the gun over the other arm, and ahead into a door
		var taut: float = arm[2]
		arms[i][0].transform = along(arm[0], arm[1], eyes.basis.y, UPPER * taut)
		arms[i][1].transform = along(arm[1], wrist, at.basis.y, FORE * taut)
		for n: MeshInstance3D in arms[i]:
			n.scale.z = taut
		if i:
			var seen := eyes.affine_inverse() * arm[0] as Vector3
			cape.visible = (me.reach.much > 0 or me.threshold.lead() > 0) and seen.z < 0.04
			if cape.visible:
				var collar := eyes * Vector3(seen.x * 0.5 - 0.1, -0.5, maxf(seen.z, -0.4) + 0.36)
				var long: float = collar.distance_to(arm[0])
				cape.transform = along(collar, arm[0], eyes.basis.y, long)
				cape.scale.z = long / SHAPES.cape[0].z * 1.1
		if i and me.edge.how and hand == palm: # the player's wrist, when the sleeve no longer covers the wrist
			me.edge.show_wrist(arms[1][1], wrist)

# How an arm folds with the wrist there and the forearm coming from that way: shoulder, elbow, and how many times too long the arm is.
# off: away from a wall, or the player's elbow would be in the wall.
func fold(side: float, wrist: Vector3, way: Vector3, off := Vector3.ZERO) -> Array:
	var eyes: Transform3D = me.camera.global_transform
	var shoulder: Vector3 = eyes * socket(side, eyes.affine_inverse() * wrist)
	var to := wrist - shoulder
	var far := clampf(to.length(), 0.06, ARM)
	var taut := maxf(to.length() / ARM, 1)
	to = to.normalized()
	# The elbow goes where the wrist would like the elbow, and otherwise down and outwards.
	var bend := (wrist + way * FORE - shoulder) * 1.6 + eyes.basis * Vector3(side * 0.5, -0.4, 0.1) + off * 1.2
	bend = (bend - to * bend.dot(to)).normalized()
	var c := clampf((UPPER * UPPER + far * far - FORE * FORE) / (2 * UPPER * far), -1, 1)
	return [shoulder, shoulder + (to * c + bend * sqrt(1 - c * c)) * UPPER * taut, taut]

# A piece of arm from here to there.
func along(from: Vector3, to: Vector3, up: Vector3, long: float) -> Transform3D:
	var way := (to - from).normalized()
	var x := up.cross(way)
	x = x.normalized() if x.length() > 0.05 else me.basis.x
	return Transform3D(Basis(x, way.cross(x), way), from + way * long / 2)

# --- The gun goes over the left arm ---

const CLEAR := 0.115 # metres between the middle of the arm and the middle of the gun, and one metre of the way the shot goes
const OVER := {by = Vector3(-0.07, 0.2, 0.03), cants = 0.3} # where the gun goes at most, and how far the gun tips to the left

# The left hand holds a post, a railing, a rope or a zombie, and the left arm is before the muzzle: the right hand lifts the gun over the left arm, only as far as
# the gun has to go, with the elbow out, and lowers the gun again when the way is free (the user: never shoot through the arm). The gun keeps pointing where the gun points.
func clears(delta: float) -> void:
	var to := 0.0
	if on != "" and me.gun.visible and me.reloading <= 0 and me.blow > me.blows.BLOW_TIME and me.weapon().stats.get("mode") != "swing" and me.graft.braced <= 0 and me.fall.raised <= 0 and not me.hands_full():
		var arm := left_arm()
		var most := -1.0
		for k in 11:
			var gap := off_arm(over_arm(k / 10.0), arm)
			if gap > most:
				most = gap
				to = k / 10.0
			if gap > CLEAR:
				break
	lifts = move_toward(lifts, lerpf(lifts, to, 1 - exp(-delta * (16 if to > lifts else 8))), delta * 5)
	me.gun.transform = over_arm(lifts)

func over_arm(much: float) -> Transform3D:
	var hip: Transform3D = me.gun.transform
	return Transform3D(hip.basis * Basis(Vector3.BACK, OVER.cants * much), hip.origin + OVER.by * much)

# The left arm as the player's eyes see the arm: shoulder, elbow, wrist and the front of the glove.
func left_arm() -> PackedVector3Array:
	var at: Transform3D = place.call() if place.is_valid() else held
	var grip := palm.get_child(int(grips if place.is_valid() else on == "zombie"))
	var wrist: Vector3 = at * (grip.get_meta("wrist") * 0.9)
	var bones := fold(-1, wrist, (at.basis * grip.get_meta("way")).normalized(), at.basis.y if on == "wall" else Vector3.ZERO)
	return me.camera.global_transform.affine_inverse() * PackedVector3Array([bones[0], bones[1], wrist, at * Vector3(0, 0, -0.05)])

# How near the gun, or the shot in the first metre, comes to that arm.
func off_arm(gun: Transform3D, arm: PackedVector3Array) -> float:
	var muzzle: Vector3 = gun * me.flash_mesh.position
	var way: Vector3 = (me.camera.global_basis.inverse() * me.aim_way() * 8 - muzzle).normalized()
	var least := INF
	for line: Array in [[gun.origin, muzzle], [muzzle, muzzle + way]]:
		for i in 3:
			var near := Geometry3D.get_closest_points_between_segments(line[0], line[1], arm[i], arm[i + 1])
			least = minf(least, near[0].distance_to(near[1]))
	return least

# --- Your shadow ---

# The player's legs, arms and gun throw a shadow already, where the legs, arms and gun really are. The shade is what's in between: a chest that leans, rocks with
# each step and turns after your hips, and a head that looks where you look.
func show_shade(middle: Vector3) -> void:
	var eyes: Transform3D = me.camera.global_transform
	var neck: Vector3 = eyes * Vector3(0, -0.2, 0.12)
	var spine := neck - middle
	var up := spine.normalized()
	var turned: Basis = me.basis * Basis(Vector3.UP, clampf(me.torso.at.y, -0.6, 0.6))
	var back := (turned.z - up * up.dot(turned.z)).normalized()
	var trunk := Basis(up.cross(back), up, back) * Basis(Vector3.BACK, sin(me.bob) * 0.09 * minf(me.pace, 1.3))
	shade.chest.transform = Transform3D(trunk.scaled_local(Vector3(1, spine.length() / SHADE.chest.y, 1)), middle + spine * 0.5)
	shade.shoulders.transform = Transform3D(trunk, neck - up * 0.15)
	shade.head.transform = Transform3D(eyes.basis.orthonormalized(), eyes * Vector3(0, -0.02, 0.07))

# --- What you see ---

# base: where you are at this moment. t: how far between the last two steps.
func show_at(base: Vector3, t: float) -> void:
	show()
	show_hand(t)
	me.graft2.shows_glove()
	me.graft.swaps_hands()
	me.fall.show_hand(t)
	me.hurdle.props()
	keep_hold()
	show_arms()
	me.graft.dress()
	me.graft2.dress()
	var turn := Basis(Vector3.UP, lerp_angle(facing_was, facing, t))
	var high := clampf(minf(me.EYES + me.swayed.y, me.head.position.y + 0.1) + me.camera.position.y - 0.68, 0.14, HIPS + 0.04) # you sit down if your head goes that low
	var middle: Vector3 = base + me.basis.z * (BEHIND + 0.1 * me.dash + (HIPS - high) * 0.35) + me.basis.x * (me.swayed.x * 0.7 + me.lean * 0.14) + Vector3.UP * high
	var lies: float = smoothstep(0, 1, me.ledge.over) if not me.edge.how and not me.edge.helping else 0.0 # on the edge, with your belly on the stone and your legs off the floor
	middle += me.ledge.shift() * Vector3(1, 0, 1) * 0.5 + Vector3.UP * 0.42 * lies
	if me.edge.how:
		middle = me.edge.hips()
	elif me.edge.helping:
		middle = me.edge.helping.hips()
	elif me.flight.how:
		middle = me.flight.hips(base)
	elif me.hurdle.how:
		middle = me.hurdle.hips(base, t)
	elif me.holds.mount():
		middle = me.holds.mount().hips(base)
	elif me.arena.arrival and me.arena.arrival.carries():
		middle = me.arena.arrival.hips()
	var on_back: bool = me.last.lies()
	if on_back:
		middle = base + me.last.hips() - me.position
	hips.transform = Transform3D(turn * Basis(Vector3.RIGHT, -0.14 * me.dash - 1.3 * lies + me.flight.leans() if not on_back else 1.25), middle + Vector3.UP * 0.05)
	show_shade(middle)
	for i in 2:
		var f := feet[i]
		var stand := Basis(Vector3.UP, f.yaw)
		var boot := stand * Basis(Vector3.RIGHT, f.tip)
		var toe := stand * Vector3(0, 0, -0.16)
		var sole: Vector3 = f.was.lerp(f.at, t)
		# The foot rolls over the toes when the heel comes up, and over the heel when the heel comes down.
		var ankle := sole + Vector3.UP * ANKLE if f.tip > 0 else sole + toe + boot * (Vector3(0, ANKLE, 0.16))
		var top := middle + turn.x * (0.1 - i * 0.2) + Vector3.DOWN * 0.02
		if lies > 0:
			ankle = ankle.lerp(top - me.ledge.edge.get("out", Vector3.ZERO) * (0.58 + 0.05 * i) + Vector3.DOWN * (0.36 - 0.08 * i), lies)
			boot = boot * Basis(Vector3.RIGHT, -0.9 * lies)
		var to := ankle - top
		var far := clampf(to.length(), 0.2, THIGH + SHIN - 0.004)
		to = to.normalized()
		var bend := -turn.z - stand.z + turn.x * (0.15 - i * 0.3)
		bend = bend.lerp(Vector3.UP, maxf(lies, me.hurdle.leans()))
		if on_back:
			bend = Vector3.UP + turn.x * (0.3 - i * 0.6)
		bend = (bend - to * bend.dot(to)).normalized()
		var c := clampf((THIGH * THIGH + far * far - SHIN * SHIN) / (2 * THIGH * far), -1, 1)
		var first := to * c + bend * sqrt(1 - c * c)
		var second := (to * far - first * THIGH).normalized()
		var axis := to.cross(bend)
		var upper := Basis(axis, -first, axis.cross(-first))
		var lower := Basis(axis, -second, axis.cross(-second))
		var knee := top + first * THIGH
		legs[i][0].transform = Transform3D(upper, top + first * THIGH * 0.48)
		legs[i][1].transform = Transform3D(lower, knee + second * SHIN * 0.5)
		legs[i][2].transform = Transform3D(boot, knee + second * SHIN + boot * Vector3(0, -0.03, -0.07))
