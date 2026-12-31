extends "res://game/enemy.gd"
# The two kinds that fight by ritual. Both keep away from the player, then stop, float and raise both arms, under a beam that the player can see from
# anywhere on the floor. Any hit breaks the ritual off for a while, and so does the ritualist's death.
# The summoner makes every other zombie faster, tougher and stronger, more and more for as long as the ritual goes on.
# The necromancer pulls bodies back together, with any limbs that still lie around, and the bodies get up again just as the bodies are.
# With nobody left to do the ritual for, summoners and necromancers come for the player like any other zombie. And if the player comes too near, both turn on the player: a scream, and then
# both hands, fast, until the player has got away.

const Staff := preload("res://game/staff.gd")
const Doll := preload("res://game/doll.gd")
const RITES := { # full: seconds until the ritual is complete. first and again: seconds before the ritual starts, and after the ritual was broken off
	summoner = {color = "ff1020", full = 6.0, first = 1.5, again = 5.0},
	necromancer = {color = "18ff4a", full = 3.6, first = 2.5, again = 6.0},
}
const FAR := 18.0 # how far away bodies can be
const FLOAT := 0.32
const CORNERED := 4.2 # with the player this near, the summoner or necromancer stops being careful
const FIERCE := {secs = 3.5, fast = 2.3} # the summoner or necromancer goes for the player for so long after the player was so near

var rite: Dictionary
var fierce := 0.0 # seconds left of that
var usual := 0.0 # how fast the zombie is otherwise
var glow_of: Arena.Paint
var circle: MeshInstance3D # on the floor
var beam: MeshInstance3D
var threads := MultiMeshInstance3D.new() # to every zombie the ritual works on
var bends := {} # a zombie or body: where the line has to go to get around what's in between
var up_next := 0 # whose line is worked out next
var skulls: Array[MeshInstance3D] = []
var lamp := OmniLight3D.new()
var working_on: Array = []
var revivals := {} # body: how the body is being put together
var look_again := 0.0
var chant := 0.0
var incantation: Node
var current: Node
var staff: Node3D # in the necromancer's right hand. Without the staff the necromancer raises nobody
var doll: Node3D # that hangs from the hand of two summoners in three
var born := Engine.get_physics_frames()

func _ready() -> void:
	super()
	rite = RITES[kind]
	attack = rite.first
	shy = 9.0
	lame = -1
	hunch = 0.42 if kind == "necromancer" else 0.08
	add_to_group(kind + "s")
	dress()
	glow_of = Arena.glow(Color(rite.color), 1.1) # brighter and the glow only looks white
	circle = Bodies.prop("circle" + kind, ring())
	beam = Arena.mesh_box(Vector3(0.12, 60, 0.12), glow_of, Vector3(0, 32, 0))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	threads.multimesh = Arena.many_of(Arena.box_mesh(Vector3.ONE), 260, "", 0)
	threads.material_override = glow_of
	threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	threads.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 2000, 400))
	threads.top_level = true
	threads.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF # a piece belongs to another line as soon as there are more lines, and would fly over there
	lamp.light_color = Color(rite.color)
	lamp.omni_range = 9
	lamp.position.y = 2.2
	for k in 3:
		var skull := Arena.shown(Bodies.model("walker", k, "head").mesh, Arena.flesh)
		skull.scale = Vector3.ONE * 0.5
		skull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skulls.append(skull)
	for part: Node3D in [circle, beam, threads, lamp] + skulls:
		part.hide()
		add_child(part)

# --- What the ritual does ---

func keeps_back(dist: float) -> bool:
	return dist < SHOOT_RANGE and not alone() and fierce <= 0 and not final and not storms

func fights() -> bool:
	return crawling or final or storms or fierce > 0 or casting < 0 and alone()

func turn_on_you(delta: float) -> void:
	if crawling and fierce > 0: # the zombie lost a leg in the attack
		fierce = 0.0
		speed = usual
	if parts or health <= 0 or rising > 0 or crawling or frozen > 0 or arena.over:
		return
	var off: Vector3 = arena.player.position - position
	var far := Vector2(off.x, off.z).length()
	if far < CORNERED and absf(off.y) < 2 and sees and not arena.player.fall.spared():
		if fierce <= 0:
			if casting >= 0:
				stop_casting()
			attack = 0.1
			usual = speed
			speed = usual * FIERCE.fast
			glare(Color("ff2a10"), 1.5)
			trunk.speed += Vector3(-7, randf_range(-2, 2), 0)
			arena.play("wrath", position, throat)
		fierce = FIERCE.secs
	elif fierce > 0:
		fierce -= delta * (1.0 if far < 8 else 4.0)
		if fierce <= 0:
			speed = usual
			usual_eyes()
			attack = maxf(attack, 1.2)

# Nobody left to help, or no staff to help with.
func alone() -> bool:
	return unarmed() or subjects().is_empty()

func unarmed() -> bool:
	return kind == "necromancer" and not is_instance_valid(staff)

# Every zombie or body the ritual could work on now.
func subjects() -> Array:
	if kind == "summoner":
		return get_tree().get_nodes_in_group("enemies").filter(func(e) -> bool: return e != self and e.kind != "summoner" and e.rising <= 0)
	var all: Array = arena.near(position, FAR, "bodies").filter(func(e) -> bool: return e.can_rise() and e.visible) # not the one in the coffin (vigil.gd)
	all.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
	return all.slice(0, 3 + maxi(arena.wave - 8, 0) / 4)

func _physics_process(delta: float) -> void:
	if is_instance_valid(staff) and pieces[10].has("gone"): # cut or shot away. A necromancer that was put together without the arm (memory.gd, debt.gd) never had the staff
		drops_staff(Vector3.UP * 2, health > 0 and Engine.get_physics_frames() - born > 2)
	if is_instance_valid(doll) and pieces[10].has("gone"):
		drops_doll()
	if clutch: # nobody casts anything with a fist round the throat
		super(delta)
		return
	turn_on_you(delta)
	super(delta)
	if parts or health <= 0 or rising > 0 or is_queued_for_deletion():
		return
	body.position.y = move_toward(body.position.y, FLOAT if casting >= 0 else 0.0, delta * 0.7)
	if not crawling:
		if getting_up <= 0:
			hull.position.y = 0.9 * size + body.position.y
		if casting < 0 and fierce <= 0 and attack <= 0 and frozen <= 0 and reeling <= 0 and getting_up <= 0 and not arena.over and not storms and not alone():
			begin_cast()

func begin_cast() -> void:
	if casting >= 0 or attack > 0 or crawling or unarmed():
		return
	casting = 0
	look_again = 0
	chant = 0
	strike = 9.0
	if lives_here() or kind == "summoner": # the bodies a necromancer raises have to be the same on every player's machine
		working_on = subjects()
	for part: Node3D in [circle, beam, threads, lamp] + skulls:
		part.show()
	current = arena.sounds.play_on("beam", mouth(), 0.7)

func cast(delta: float) -> void:
	casting += delta
	unseen = 0
	if crawling:
		stop_casting()
		return
	var t := clampf(casting / rite.full, 0, 1)
	look_again -= delta
	if is_instance_valid(current):
		current.pitch_scale = 0.68 + 0.55 * t
	chant -= delta
	if chant <= 0:
		chant = 1.15
		# A second throat answers between calls.
		var reply := int(casting / 1.12) % 2 == 1
		var verse := ("refrain" if reply else "procession") if kind == "summoner" else ("wake_dead" if reply else "dirge")
		incantation = arena.play(verse, mouth(), (0.78 if reply else 0.96) + t * 0.15)
	circle.global_position = Vector3(position.x, position.y + 0.04, position.z)
	circle.rotation.y += delta * (0.6 + t * 2.4)
	circle.scale = Vector3.ONE * smoothstep(0, 0.5, casting) * (1 + sin(casting * 5) * 0.03)
	beam.scale = Vector3(1, 1, 1) * Vector3(0.5 + t + sin(casting * 23) * 0.2, 1, 0.5 + t + sin(casting * 19) * 0.2)
	lamp.light_energy = 1.5 + t * 2.5 + sin(casting * 17) * 0.4
	for k in skulls.size():
		var a := casting * (1.6 + t) + k * TAU / 3
		skulls[k].position = Vector3(cos(a) * 0.95, 1.5 + sin(casting * 2.2 + k * 2) * 0.22, sin(a) * 0.95)
		skulls[k].rotation = Vector3(0, -a - PI / 2, 0)
	if casting <= delta * 1.5: # the ring and the skulls begin where the ring and the skulls are now
		for part: Node3D in [circle, beam] + skulls:
			part.reset_physics_interpolation()
	if kind == "summoner":
		inspire(t)
	else:
		reassemble(delta, t)
	if casting >= 0:
		draw_threads(t)

func show_as(a: int, _b: int, delta: float) -> void:
	if not a or crawling:
		stop_casting()
		return
	attack = 0
	begin_cast()
	casting = maxf((a - 1) / 20.0 - delta, 0)
	cast(delta)

func inspire(t: float) -> void:
	if look_again > 0:
		return
	look_again = 0.2
	working_on = subjects()
	if working_on.is_empty():
		stop_casting()
	for e in working_on:
		e.excite(0.4 + 0.6 * t)

# See revival.gd.
func reassemble(delta: float, t: float) -> void:
	for i in range(working_on.size() - 1, -1, -1):
		var e = working_on[i]
		if is_instance_valid(e) and e.can_rise():
			if e not in revivals:
				revivals[e] = Revival.new(e)
				if arena.coop:
					arena.coop.net.tell("raise", [tag, e.tag, revivals[e].base, revivals[e].facing])
			arena.only_here(revivals[e].step.bind(t, delta))
		else: # blown up, or gone
			working_on.remove_at(i) # by number: what's freed can't be looked for
			if e in revivals:
				arena.only_here(revivals[e].drop)
				revivals.erase(e)
	if not lives_here():
		return
	if working_on.is_empty():
		stop_casting()
		attack = 1.0
		return
	if t >= 1:
		for e in working_on:
			arena.only_here(revivals[e].finish)
		revivals.clear()
		arena.play("unearth", mouth(), throat)
		stop_casting()
		attack = rite.again + 1.5

# Any hit that hurts the summoner or necromancer.
func spoil() -> void:
	arena.burst(mouth(), Color(rite.color), 36, 0.048)
	arena.play("sever_rite", mouth())
	stop_casting()
	attack = rite.again
	reeling = maxf(reeling, 0.5)
	jolt += Vector3(0.5, 0, 0)

func stop_casting() -> void:
	if casting < 0:
		return
	if is_instance_valid(arena):
		arena.hush(current)
		arena.hush(incantation)
	super()
	for part: Node3D in [circle, beam, threads, lamp] + skulls:
		part.hide()
	for e in working_on:
		if is_instance_valid(e) and kind == "summoner":
			e.excite(0)
	for revival in revivals.values(): # the revival wasn't done
		revival.drop()
	revivals.clear()
	working_on.clear()
	bends.clear()

# The hand comes off with the staff, and the player can take the staff (staff.gd).
func drops_staff(speed_now: Vector3, falls := true) -> void:
	if not is_instance_valid(staff):
		return
	var at := staff.global_transform
	staff.hide()
	staff.queue_free()
	staff = null
	if casting >= 0:
		spoil()
	if not pieces[10].has("gone"):
		Wounds.remove_piece(self, 10)
	if falls and position.y > ground - 2: # not on the way down to the street
		at.origin.y = maxf(at.origin.y, ground + 0.4) # out of the ground, if the necromancer still was in the grave
		Staff.lies(arena, Staff.Club.code_of(self, 1), at, speed_now, tag)

# The player can take the doll, and do to enemies what the summoner did (doll.gd).
func drops_doll() -> void:
	if not is_instance_valid(doll):
		return
	if position.y > ground - 2 and not is_queued_for_deletion():
		var at := doll.global_position
		Doll.lies(arena, Doll.FACES, Vector3(at.x, maxf(at.y, ground + 0.4), at.z), kick * 0.4 + Vector3.UP * 2, tag)
	doll.queue_free()
	doll = null

func sever(i: int, speed_now: Vector3) -> void:
	if i in [5, 10]:
		drops_doll()
	if i in [5, 10] and is_instance_valid(staff):
		drops_staff(speed_now)
		if i == 10:
			arena.play("rip", position)
			return
	super(i, speed_now)

func die() -> void:
	stop_casting()
	drops_staff(kick * 0.5 + Vector3.UP * 1.5)
	drops_doll()
	remove_from_group(kind + "s")
	super()

# The necromancer or summoner is gone, or the whole game is, or the floor is taken apart (mason.gd), and then even the zombie's own parts may be gone already.
func _exit_tree() -> void:
	if casting < 0:
		return
	casting = -1.0
	arena.hush(current)
	arena.hush(incantation)
	for e: Variant in working_on:
		if is_instance_valid(e) and e.is_inside_tree() and kind == "summoner":
			e.excite(0)
	for revival in revivals.values():
		revival.drop()
	revivals.clear()
	working_on.clear()

# Crooked, trembling lines of light. The lines go around walls and crates (the user), so each line has corners, and one line is worked
# out again each time: the lines reach for one body after another.
func draw_threads(t: float) -> void:
	var from := mouth() + Vector3.UP * 0.5
	if working_on:
		up_next = (up_next + 1) % working_on.size()
		for k in working_on.size(): # a body without a line comes first
			if is_instance_valid(working_on[k]) and working_on[k] not in bends:
				up_next = k
				break
		if is_instance_valid(working_on[up_next]):
			bends[working_on[up_next]] = corners(from, heart(working_on[up_next]))
	var n := 0
	for e in working_on:
		if not is_instance_valid(e) or e not in bends:
			continue
		var points: Array = [from] + bends[e] + [heart(e)]
		var last := from
		for c in range(1, points.size()):
			var far: float = points[c - 1].distance_to(points[c])
			var many := clampi(ceili(far / 1.8), 2, 6) if points.size() > 2 else 4
			var strays := 0.3 if points.size() == 2 else 0.13 # not into the wall that the line goes around
			for k in many:
				if n >= threads.multimesh.instance_count:
					break
				var u := (k + 1.0) / many
				var at: Vector3 = points[c - 1].lerp(points[c], u) + (Vector3(sin(casting * 9 + k * 2 + n), sin(casting * 7 + k * 3) + 1.2, cos(casting * 8 + k + n)) * strays * sin(u * PI) if k < many - 1 else Vector3.ZERO)
				var long := maxf(last.distance_to(at), 0.01)
				var wide := (0.018 + 0.022 * t) * (1 + sin(casting * 31 + k + n) * 0.4)
				var way := (at - last) / long
				var turned := Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT)
				threads.multimesh.set_instance_transform(n, Transform3D(turned * Basis.from_scale(Vector3(wide, wide, long)), (last + at) / 2))
				last = at
				n += 1
	threads.global_transform = Transform3D.IDENTITY
	threads.multimesh.visible_instance_count = n

func heart(e: Node3D) -> Vector3:
	return e.pieces[0].mesh.global_position if e.pieces[0].has("mesh") else e.position

# Where a line has to turn on the way there. None if nothing is in between.
func corners(from: Vector3, to: Vector3) -> Array:
	return around(arena, from, to, position)

# The same for anything that flows from one place to another, like the blood that runs into the last zombie (rush.gd): the corners the line goes by, or none
# if nothing is in between. walks: from where on the floor the way is looked for.
static func around(where: Node3D, from: Vector3, to: Vector3, walks: Vector3) -> Array:
	if is_clear(where, from, to):
		return []
	var high := walks.y + 1.5
	var steps: Array = where.path(walks, to).map(func(c: Vector2i) -> Vector3: return where.cell_center(c.x, c.y) + Vector3.UP * high)
	var all := []
	var at := from
	var i := 0
	while i < steps.size() and all.size() < 8 and not is_clear(where, at, to):
		var best := i
		for k in range(steps.size() - 1, i, -1): # as far as the line can go straight
			if is_clear(where, at, steps[k]):
				best = k
				break
		at = steps[best]
		all.append(at)
		i = best + 1
	if not is_clear(where, at, to): # nobody could walk there: over the walls
		return [Vector3(from.x, high + where.WALL_H, from.z), Vector3(to.x, high + where.WALL_H, to.z)]
	return all

# With some room on both sides.
static func is_clear(where: Node3D, from: Vector3, to: Vector3) -> bool:
	var aside := (to - from).cross(Vector3.UP).normalized() * 0.22
	return where.ray(from + aside, to + aside * 0.2, Arena.WORLD).is_empty() and where.ray(from - aside, to - aside * 0.2, Arena.WORLD).is_empty()

# --- How the summoner and the necromancer move ---

func walk() -> void:
	super()
	if kind == "necromancer" and casting < 0 and strike > 2: # leans on the staff
		turn(5, 0.35 + sin(stride) * 0.12, 0, 0.12, 0.4)
		turn(10, 1.2, 0, 0, 0.4)

func cast_pose() -> void:
	var up := smoothstep(0, 0.7, casting)
	var shake := sin(casting * 26) * 0.05 * up
	turn(HIPS, 0, sin(casting * 1.3) * 0.12, 0, 0.2)
	turn(0, 0.28 * up + shake, 0, shake, 0.2)
	turn(1, 0.6 * up, sin(casting * 2.1) * 0.35, sin(casting * 1.7) * 0.2, 0.2)
	for k in 2:
		var side := 1.0 if k else -1.0
		if kind == "summoner": # both arms high and wide
			turn(3 + k * 2, 2.5 * up + shake, 0, side * (0.75 + sin(casting * 2 + k) * 0.12), 0.2)
			turn(8 + k * 2, 0.35, 0, 0, 0.2)
		elif k: # the staff up, the other hand hauling at something heavy
			turn(5, 1.7 * up, 0, 0.3, 0.2)
			turn(10, 0.9 + shake, 0, 0, 0.2)
		else:
			turn(3, 1.2 + casting / rite.full * 0.9, 0, -0.35 + shake * 2, 0.2)
			turn(8, 0.5 + sin(casting * 5) * 0.3, 0, 0, 0.2)
		turn(2 + k * 2, 0.15 + sin(casting * 1.9 + k * 2) * 0.12, 0, side * 0.06, 0.15) # feet off the floor
		turn(7 + k * 2, -0.45 - sin(casting * 1.6 + k) * 0.15, 0, 0, 0.15)

# --- What the ritual looks like ---

# A circle of runes with a star inside.
func ring() -> Array:
	var all := []
	var lit := Arena.glow(Color(RITES[kind].color), 1.1)
	for k in 24:
		var a := k * TAU / 24
		all.append([lit, Vector3(0.36, 0.015, 0.035), Vector3(cos(a), 0, sin(a)) * 1.45, Vector3(0, -a - PI / 2, 0)])
		if k % 2:
			all.append([lit, Vector3([0.05, 0.14, 0.09][k % 3], 0.015, 0.2), Vector3(cos(a), 0, sin(a)) * 1.22, Vector3(0, -a + k * 0.7, 0)])
	var points := 5 if kind == "summoner" else 3
	for k in points:
		var a := k * TAU / points
		var b := a + (TAU * 2 / 5 if points == 5 else TAU / 3)
		var from := Vector3(cos(a), 0, sin(a)) * 1.05
		var to := Vector3(cos(b), 0, sin(b)) * 1.05
		all.append([lit, Vector3(from.distance_to(to), 0.015, 0.03), (from + to) / 2, Vector3(0, -atan2(to.z - from.z, to.x - from.x), 0)])
	return all

func dress() -> void:
	var cloth: String = {summoner = "2c0b12", necromancer = "10211a"}[kind]
	var dark: String = {summoner = "1a070c", necromancer = "0a1511"}[kind]
	const BONE := "9c8f69"
	var skirt := []
	for k in 10: # long rags all the way round
		var a := k * TAU / 10
		var long := 0.56 + 0.12 * (k * 7 % 5) / 5.0
		skirt.append([cloth if k % 2 else dark, Vector3(0.17, long, 0.03), Vector3(cos(a) * 0.23, -long / 2 + 0.05, sin(a) * 0.17), Vector3(0, PI / 2 - a, 0)])
	pieces[HIPS].mesh.add_child(Bodies.prop("skirt" + kind, skirt))
	if kind == "summoner": # a stag's skull for a face
		var skull := [[BONE, Vector3(0.17, 0.11, 0.2), Vector3(0, -0.07, -0.27)], ["84774f", Vector3(0.09, 0.05, 0.24), Vector3(0, -0.01, -0.28)], ["6b5f40", Vector3(0.12, 0.09, 0.1), Vector3(0, -0.09, -0.4)], [BONE, Vector3(0.36, 0.06, 0.1), Vector3(0, 0.13, -0.19)],
			["5c5136", Vector3(0.18, 0.03, 0.17), Vector3(0, -0.14, -0.26)], ["7c7049", Vector3(0.1, 0.09, 0.05), Vector3(0, 0.09, -0.225)], ["1a070c", Vector3(0.012, 0.16, 0.03), Vector3(0.04, 0.2, -0.155), Vector3(0, 0, 0.3)],
			["84774f", Vector3(0.3, 0.09, 0.26), Vector3(0, 0.17, -0.04)], [BONE, Vector3(0.24, 0.08, 0.2), Vector3(0, 0.25, -0.03)], ["1a070c", Vector3(0.03, 0.03, 0.02), Vector3(-0.03, -0.08, -0.45)], ["1a070c", Vector3(0.03, 0.03, 0.02), Vector3(0.03, -0.08, -0.45)]]
		for side: float in [-1, 1]:
			for b: Array in [[0.3, 0.16, 0.36, 0.6], [0.34, 0.3, 0.6, 0.15], [0.2, 0.2, 0.52, -0.5], [0.22, 0.42, 0.66, 0.9], [0.18, 0.27, 0.82, -0.35], [0.15, 0.38, 0.5, 1.2]]: # long, out, up, slant
				skull.append([BONE if b[0] > 0.25 else "746842", Vector3(0.035, b[0], 0.035), Vector3(side * b[1], b[2], 0.02), Vector3(0.12, 0, -side * b[3])])
		pieces[1].mesh.add_child(Bodies.prop("stag", skull))
		pieces[0].mesh.add_child(Bodies.prop("mantle", [[dark, Vector3(0.64, 0.12, 0.4), Vector3(0, 0.22, 0.01)], [cloth, Vector3(0.5, 0.75, 0.05), Vector3(0, -0.14, 0.18)], [BONE, Vector3(0.05, 0.1, 0.03), Vector3(-0.1, 0.13, -0.19)], [BONE, Vector3(0.05, 0.12, 0.03), Vector3(0, 0.11, -0.19)], [BONE, Vector3(0.05, 0.1, 0.03), Vector3(0.1, 0.13, -0.19)]]))
		if tag % 3:
			doll = Doll.Look.new()
			doll.position = Vector3(0, -0.2, -0.02)
			pieces[10].mesh.add_child(doll)
	else: # a hood, a cloak and a staff with a light in a ribcage
		pieces[1].mesh.add_child(Bodies.prop("hood", [[cloth, Vector3(0.48, 0.09, 0.46), Vector3(0, 0.235, 0.0)], [cloth, Vector3(0.48, 0.5, 0.08), Vector3(0, -0.01, 0.235)], [cloth, Vector3(0.05, 0.46, 0.44), Vector3(-0.225, 0.0, 0.01)], [cloth, Vector3(0.05, 0.46, 0.44), Vector3(0.225, 0.0, 0.01)],
			[dark, Vector3(0.3, 0.1, 0.3), Vector3(0, 0.31, 0.07)], [dark, Vector3(0.15, 0.1, 0.2), Vector3(0, 0.36, 0.17), Vector3(-0.4, 0, 0)]]))
		pieces[0].mesh.add_child(Bodies.prop("cloak", [[cloth, Vector3(0.72, 0.13, 0.46), Vector3(0, 0.22, 0.02)], [dark, Vector3(0.7, 0.95, 0.05), Vector3(0, -0.24, 0.23), Vector3(-0.08, 0, 0)]]))
		staff = Staff.Look.wood()
		pieces[10].mesh.add_child(staff)
