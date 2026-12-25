extends Node3D
# Your own body: arms from your shoulders to whatever your hands hold, legs that walk under you when you look down, the shadow
# you cast, and a left hand that lets go of a light gun to hold a railing, lean on a wall or keep a zombie off you.
# `step` decides 60 times a second where your feet go, `show_at` draws it all for every frame in between.
# Everything here is placed in the world, not on you, so a foot stays where it was put down.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Armory := preload("res://game/armory.gd")
const THIGH := 0.44
const SHIN := 0.43
const ANKLE := 0.1
const HIPS := 0.92 # how high they are
const BEHIND := 0.18 # your eyes are in front of your hips
const TOES := 0.02 # and your feet a little less
const REACH := 0.6 # a foot further off than this has to come along
const SHAPES := { # size, and how many blocks
	hips = [Vector3(0.35, 0.32, 0.21), Vector3i(8, 7, 5)], thigh = [Vector3(0.18, 0.48, 0.2), Vector3i(4, 11, 5)],
	shin = [Vector3(0.15, 0.44, 0.17), Vector3i(4, 10, 4)],
	upper = [Vector3(0.082, 0.082, 0.33), Vector3i(6, 6, 22)], fore = [Vector3(0.068, 0.068, 0.3), Vector3i(5, 5, 21)], boot = [Vector3(0.14, 0.15, 0.32), Vector3i(4, 4, 8)]}
const LIGHT := ["pistol", "revolver", "sawed_off", "smg"] # guns you can hold in one hand; the rest need both
const UPPER := 0.3 # from your shoulder to your elbow
const FORE := 0.28 # and on to your wrist
const ARM := UPPER + FORE - 0.012 # never quite straight
const SHOULDER := 0.12 # how far your shoulders are behind your eyes
const GIVES := 0.17 # and how far one comes along when you reach for something
const TAUT := 1.05 # it may be drawn this much longer than it is before the gun has to come nearer
const EASY := 0.95 # share of your arm you use to lean on something, so the elbow stays bent
# How far you turn into what you hold. A pistol you hold square in front of you.
const STANCE := {pistol = 0.1, revolver = 0.1, bow = 0.75, minigun = 0.45, gravity = 0.45, tesla = 0.55, scythe = 0.3}
const CLOTH := Color("39424a")
const SLEEVE := Color("45432f")
const LEATHER := Color("4c3524")

var me: CharacterBody3D
var feet: Array[Dictionary] = [] # right and left. at: where it is, was: a step ago, down: standing on it, t: how far through the air, from: where it left, yaw, tip: its toes up or down
var facing := 0.0 # your hips, which turn after your eyes
var facing_was := 0.0
var bob_was := 0.0
var hips: MeshInstance3D
var legs: Array[Array] = [[], []] # thigh, shin and boot of each
var shade := MeshInstance3D.new() # what throws your shadow: the rest of you, never seen itself

var palm := Node3D.new() # your left hand while it isn't on the gun. Its face is down, and it points ahead
var arms: Array[Array] = [[], []] # right and left: the upper arm and the forearm
var out := 0.0 # how far it has gone from the gun to what it touches, 0-1
var on := "" # rail, wall or zombie
var spot := Transform3D() # where it belongs
var held := Transform3D() # and where it is, on its way there
var held_was := Transform3D()
var quiet := 9.0 # seconds since you last shot
var look_again := 0
var tired := 0.0 # seconds until it tries again, after something got out of reach

func _init(player: CharacterBody3D) -> void:
	me = player
	top_level = true
	hide() # until you've been put somewhere
	hips = part("hips", 0)
	for i in 2:
		for n: String in ["thigh", "shin", "boot"]:
			legs[i].append(part(n, i))
		for n: String in ["upper", "fore"]:
			arms[i].append(part(n, i))
			arms[i][-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		feet.append({at = Vector3.ZERO, was = Vector3.ZERO, down = false, t = 1.0, from = Vector3.ZERO, yaw = 0.0, tip = 0.0, phase = 0.0})
	var rest := Node3D.new()
	for b: Array in [[Vector3(0.44, 0.42, 0.26), Vector3(0, 0.36, 0)], [Vector3(0.25, 0.27, 0.27), Vector3(0, 0.72, -0.05)], [Vector3(0.1, 0.1, 0.55), Vector3(0.2, 0.44, -0.3)],
			[Vector3(0.42, 0.1, 0.1), Vector3(0, 0.42, -0.5)], [Vector3(0.07, 0.1, 0.75), Vector3(0.17, 0.46, -0.7)]]:
		rest.add_child(Arena.mesh_box(b[0], Arena.matte(Color.BLACK), b[1]))
	shade.mesh = Arena.merge(rest).mesh
	rest.free()
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(shade)
	Armory.shape(palm, "open", -1)
	palm.hide()
	add_child(palm)

func part(name: String, side: int) -> MeshInstance3D:
	var d: Vector3i = SHAPES[name][1]
	var piece := {size = SHAPES[name][0], dims = d, solid = PackedByteArray(), paint = PackedColorArray(), root = Vector3.ZERO}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([name, side])
	for i in d.x * d.y * d.z:
		var c := Vector3i(i % d.x, i / d.x % d.y, i / (d.x * d.y))
		var out := c.x if side else d.x - 1 - c.x # 0 on the outside of the leg
		var color: Variant = call("paint_" + name, c, d, out, side)
		piece.solid.append(int(color != null))
		piece.paint.append(color * Color(Color.WHITE * rng.randf_range(0.82, 1.14), 1) if color != null else Color.BLACK)
	var m := MeshInstance3D.new()
	m.mesh = Gore.mesh_of(Gore.arrays(Gore.snapshot(piece, piece.solid)))
	m.material_override = Arena.coat
	add_child(m)
	return m

# Each of these gives the colour of a block, or null for none. The front is z 0.

func paint_hips(c: Vector3i, d: Vector3i, _out: int, _side: int) -> Variant:
	var edge := (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1)
	if edge or c.y < 2 and c.x in [3, 4]:
		return null
	if c.y == 3: # the belt, with shells in it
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
	if c.y < 5: # boots, laced
		return Color("b8a076") if c.z == 0 and c.y % 2 else LEATHER * (0.6 if c.y == 4 else 0.85)
	if c.y < 7 and (c.x + c.z * 3 + side) % 4 == 0:
		return Color("2e2418") # mud
	return CLOTH * (0.85 if out == 0 else 1.0)

func paint_boot(c: Vector3i, d: Vector3i, _out: int, _side: int) -> Variant:
	if (c.x == 0 or c.x == d.x - 1) and (c.z == 0 or c.z == d.z - 1) or c.y == 3 and c.z < 4 or c.y == 2 and c.z < 2:
		return null
	if c.y == 0:
		return Color("1a1613") if c.z != 5 else null # there's a heel
	if c.z < 2: # the toe cap
		return LEATHER * 1.35
	if c.y == 2 and c.z == 2 or c.y == 3 and c.z == 4:
		return Color("b8a076") if c.x in [1, 2] else LEATHER
	return LEATHER

# Arms run along z, from the end that's nearer to you. The outside is at `out` 0.

func paint_upper(c: Vector3i, d: Vector3i, out: int, _side: int) -> Variant:
	if (c.x == 0 or c.x == d.x - 1) and (c.y == 0 or c.y == d.y - 1):
		return null
	if c.z in [6, 7] and out == 0: # a badge, half torn off
		return Color("8a7a4a") if c.y in [2, 3] else SLEEVE
	return SLEEVE * (0.8 if c.z == 17 or c.z == 15 and c.y > 2 else 1.0) # it creases towards the elbow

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
	touch(delta)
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
	var low := clampf((1.1 - me.head.position.y) / 0.6, 0, 1) # on your back, with your feet out in front of you
	var stairs := signf(me.climb) * float(absf(me.climb) > 0.5)
	var lead := minf(speed * hold / beat / 2, 0.36 if stairs else 0.5)
	for i in 2:
		var f := feet[i]
		var side := 1.0 - i * 2
		var under := me.basis.z * TOES + turn.x * side * 0.11
		var phase := fposmod(me.bob - PI * (1 - i), TAU) # 0 as it lands
		var came_round: bool = phase < f.phase
		f.phase = phase
		f.was = f.at
		if (f.at - here).length() > 3: # you've been put somewhere else
			f.at = here + under
			f.was = f.at
			f.down = false
			f.t = 1.0
		if me.in_air > 0.04 or low > 0: # they hang
			var hang := under + me.basis.z * (0.02 + 0.2 * i) - flat * 0.03 + Vector3.UP * (0.2 + 0.1 * i)
			if low > 0:
				hang = under + me.basis.z * (-0.34 + 0.1 * i) * low + turn.x * side * 0.08 + Vector3.UP * 0.05 * low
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

# What a foot stands on. On the stairs that's the middle of a step, and never over an edge.
func floor_at(at: Vector3, here: Vector3) -> Vector3:
	var arena: Node3D = me.arena
	if arena.next and absf(me.climb) > 0.5:
		var well: Rect2 = arena.stairwell(arena.wave)
		if well.has_point(Vector2(at.x, at.z)):
			var run: float = well.size.y / arena.STEPS
			at.z = well.position.y + (floorf((at.z - well.position.y) / run) + 0.5) * run
	for back in [0.0, 0.5, 0.8]:
		var spot := at.lerp(here, back)
		var hit: Dictionary = arena.ray(Vector3(spot.x, here.y + 0.7, spot.z), Vector3(spot.x, here.y - 0.9, spot.z), Arena.WORLD)
		if hit:
			return hit.position
	return Vector3(here.x, here.y, here.z)

# --- Your left hand ---

# A gun you can hold in one hand leaves the other free, unless it has something to do.
func hand_free() -> bool:
	return me.hands.size() == 1 and me.weapon().id in LIGHT and me.gun.visible and me.reloading <= 0 and me.blow > me.BLOW_TIME and me.aim <= 0 and me.dash < 0.2 \
		and not me.leech and me.drawn > me.DRAW and not me.arena.over and me.in_air < 0.3 and me.head.position.y > 1.2

func touch(delta: float) -> void:
	quiet = 0.0 if me.held_for > 0 or me.flash_time > 0 else quiet + delta
	look_again -= 1
	tired -= delta
	held_was = held
	if not hand_free():
		on = ""
	elif look_again <= 0:
		look_again = 3
		find()
	out = move_toward(out, float(on != ""), delta / (0.15 if on == "zombie" else 0.24))
	if me.velocity.length() > 1.5: # it slides along with you, and catches on things
		held.origin += Vector3(me.velocity.x, 0, me.velocity.z) * delta
		spot.origin += Vector3(me.velocity.x, 0, me.velocity.z) * delta
	held = held.interpolate_with(spot, 1 - exp(-delta * (24 if on == "zombie" else 15)))

# Something to put it on: a zombie that's nearly on you, or what's next to you on the left.
func find() -> void:
	var arena: Node3D = me.arena
	var shoulder: Vector3 = me.camera.global_transform * socket(-1, Vector3.ZERO)
	var was := on
	var ideal := spot
	on = ""
	var nearest := 2.2
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = e.position - me.position
		var dist := Vector2(to.x, to.z).length()
		if dist < nearest and absf(to.y) < 1 and to.dot(-me.basis.z) > dist * 0.6 and e.pieces and e.health > 0 and e.rising <= 0 and not e.crawling and not e.thrown and e.frozen <= 0:
			nearest = dist
			on = "zombie"
			var way: Vector3 = (e.position + Vector3.UP * 1.3 * e.size - shoulder).normalized()
			var up := (Vector3.UP + me.basis.x * -0.35 - way * way.dot(Vector3.UP)).normalized()
			ideal = facing_it(shoulder + way * clampf(dist - 0.45, 0.3, 0.56), way, up)
	if on == "" and quiet > 0.9 and tired <= 0 and me.velocity.length() < 5.5:
		for ahead: Vector3 in [Vector3(-0.62, 0, -0.78), Vector3(-0.2, 0, -0.98), Vector3(-0.9, 0, -0.43)]: # the first one you can reach
			var from := me.position + Vector3.UP * 0.95 + me.basis.x * -0.1
			var way: Vector3 = me.basis * ahead
			var hit: Dictionary = arena.ray(from, from + way, Arena.WORLD | Arena.FENCE)
			if not hit or absf(hit.normal.y) > 0.3:
				continue
			var what := ""
			var there := spot
			var into: Vector3 = -hit.normal
			var top: Dictionary = arena.ray(hit.position + into * 0.12 + Vector3.UP * 0.85, hit.position + into * 0.12 + Vector3.DOWN * 0.15, Arena.WORLD)
			if top and top.position.y > hit.position.y - 0.1: # something low: a hand on top of it
				what = "rail"
				there = facing_it(top.position - into * 0.05, Vector3.DOWN, (into + way * 0.4).normalized())
			elif arena.ray(from, from + way * 1.1, Arena.WORLD): # a wall
				what = "wall"
				var high: Vector3 = hit.position + Vector3.UP * (0.36 + clampf(me.camera.rotation.x, -0.4, 0.4) * 0.5)
				var along_it := (high - shoulder).slide(into).normalized() # the way your arm goes, so the wrist hardly bends
				there = facing_it(high - into * 0.03, into, (Vector3.UP * 0.7 + along_it * Vector3(1, 0, 1)).slide(into).normalized())
			else: # only the invisible fence. In a gap a real railing stands there, on a kerb, but not above it or above a parapet
				var ground: float = arena.floor_y(maxi(arena.wave, 1))
				var kerb: Dictionary = arena.ray(hit.position + into * 0.3, hit.position + into * 0.3 + Vector3.DOWN * 1.5, Arena.WORLD)
				if kerb and kerb.position.y < ground + Arena.KERB_H + 0.1 and absf(me.position.y - ground) < 0.25:
					what = "rail"
					there = facing_it(Vector3(hit.position.x, ground + 1.14, hit.position.z) + into * 0.3, Vector3.DOWN, (into + way * 0.4).normalized())
			if what and too_far(there) < (0.04 if what == was else 0.005):
				on = what
				ideal = there
				break
	if was in ["rail", "wall"] and on == "":
		tired = 0.5
	# It stays where you put it until you've gone too far.
	if on != was or on == "zombie" or me.velocity.length() > 1.5 or ideal.origin.distance_to(spot.origin) > 0.32 or too_far(spot) > 0.04:
		spot = ideal
	if out <= 0:
		held = spot

# How many metres you're short of putting your left hand there, with your elbow still a little bent.
func too_far(at: Transform3D) -> float:
	var wrist: Vector3 = me.camera.global_transform.affine_inverse() * (at * (palm.get_child(0).get_meta("wrist") * 0.9))
	return wrist.distance_to(socket(-1, wrist)) - ARM * EASY

# A hand here, with its face this way and pointing that way.
func facing_it(at: Vector3, way: Vector3, ahead: Vector3) -> Transform3D:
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
	var e := smoothstep(0, 1, out)
	var from: Transform3D = me.gun.global_transform * me.hands[0].transform * left.transform
	var to := held_was.interpolate_with(held, t)
	var turn := from.basis.orthonormalized().get_rotation_quaternion().slerp(to.basis.orthonormalized().get_rotation_quaternion(), e)
	var at := from.origin.lerp(to.origin, e) + Vector3.UP * sin(e * PI) * 0.05
	# It's all you've got between you and its teeth. On a wall it only shakes when you drag it along.
	var shiver := 0.003 if on == "zombie" else 0.0025 * minf(me.velocity.length() / 4, 1)
	at += Vector3(0, randfn(0, shiver), 0)
	palm.transform = Transform3D(Basis(turn).scaled(Vector3.ONE * lerpf(0.65, 0.9, e)), at)
	palm.position += me.camera.global_basis * short_of(-1, me.camera.global_transform.affine_inverse() * (palm.transform * palm.get_child(0).get_meta("wrist")))

# --- Your arms ---

# What each hand is doing at the moment, or null if it isn't there: on a parasite, touching something, or on the gun.
func hand_of(side: int) -> Node3D:
	if me.grabbing:
		return me.grabbing[side]
	if side and palm.visible:
		return palm
	if not me.gun.visible:
		return null
	if me.hands.size() > 1:
		return me.hands[side].get_node("right")
	return me.hands[0].get_node("left" if side else "right")

# Where a shoulder is, with that wrist there, both as your eyes see them. side: 1 for the right. They hang right behind your
# eyes whichever way you look, never in front of them: they hung on your body once, and looking down you saw where an arm
# ends. A shoulder comes along when you reach for something, as long as you don't see it.
func socket(side: float, wrist: Vector3) -> Vector3:
	var stance: float = STANCE.get(me.weapon().id, 0.8) * float(me.hands.size() == 1) * (1.0 + me.draw * 0.5)
	var root := Vector3(side * (0.21 - 0.05 * stance), -0.25 + 0.03 * stance * -side, SHOULDER)
	var to := wrist - root
	root += to.normalized() * clampf(to.length() - ARM * EASY, 0, GIVES)
	return Vector3(root.x, minf(root.y, -0.2), maxf(root.z, -0.05))

# An arm is as long as it is. What a hand has to come back by to be on one, again as your eyes see it.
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
		var shoulder: Vector3 = eyes * socket(side, eyes.affine_inverse() * wrist)
		var to := wrist - shoulder
		var far := clampf(to.length(), 0.06, ARM)
		var taut := maxf(to.length() / ARM, 1)
		to = to.normalized()
		# The elbow goes where the wrist would like it, and otherwise down and outwards.
		var bend := (wrist + way * FORE - shoulder) * 1.6 + eyes.basis * Vector3(side * 0.5, -0.4, 0.1)
		if hand == palm and on == "wall": # and never into the wall
			bend += palm.basis.y.normalized() * 1.2
		bend = (bend - to * bend.dot(to)).normalized()
		var c := clampf((UPPER * UPPER + far * far - FORE * FORE) / (2 * UPPER * far), -1, 1)
		var elbow := shoulder + (to * c + bend * sqrt(1 - c * c)) * UPPER * taut
		arms[i][0].transform = along(shoulder, elbow, eyes.basis.y, UPPER * taut)
		arms[i][1].transform = along(elbow, wrist, at.basis.y, FORE * taut)
		for n: MeshInstance3D in arms[i]:
			n.scale.z = taut

# A piece of arm from here to there.
func along(from: Vector3, to: Vector3, up: Vector3, long: float) -> Transform3D:
	var way := (to - from).normalized()
	var x := up.cross(way)
	x = x.normalized() if x.length() > 0.05 else me.basis.x
	return Transform3D(Basis(x, way.cross(x), way), from + way * long / 2)

# --- What you see ---

# base: where you are at this moment. t: how far between the last two steps.
func show_at(base: Vector3, t: float) -> void:
	show()
	show_hand(t)
	keep_hold()
	show_arms()
	var turn := Basis(Vector3.UP, lerp_angle(facing_was, facing, t))
	var high := clampf(minf(me.EYES + me.swayed.y, me.head.position.y + 0.1) + me.camera.position.y - 0.68, 0.14, HIPS + 0.04) # you sit down if your head goes that low
	var middle: Vector3 = base + me.basis.z * (BEHIND + 0.1 * me.dash + (HIPS - high) * 0.35) + me.basis.x * (me.swayed.x * 0.7 + me.lean * 0.14) + Vector3.UP * high
	hips.transform = Transform3D(turn * Basis(Vector3.RIGHT, -0.14 * me.dash), middle + Vector3.UP * 0.05)
	shade.transform = Transform3D(me.basis * Basis(Vector3.RIGHT, -0.2 * me.dash), middle)
	for i in 2:
		var f := feet[i]
		var stand := Basis(Vector3.UP, f.yaw)
		var boot := stand * Basis(Vector3.RIGHT, f.tip)
		var toe := stand * Vector3(0, 0, -0.16)
		var sole: Vector3 = f.was.lerp(f.at, t)
		# It rolls over its toes when the heel comes up, and over its heel when it comes down.
		var ankle := sole + Vector3.UP * ANKLE if f.tip > 0 else sole + toe + boot * (Vector3(0, ANKLE, 0.16))
		var top := middle + turn.x * (0.1 - i * 0.2) + Vector3.DOWN * 0.02
		var to := ankle - top
		var far := clampf(to.length(), 0.2, THIGH + SHIN - 0.004)
		to = to.normalized()
		var bend := -turn.z - stand.z + turn.x * (0.15 - i * 0.3)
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
