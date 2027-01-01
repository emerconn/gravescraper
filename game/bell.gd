extends Node3D
# The bell that hangs on every ordinary floor: on a gallows at the parapet, on the wall indoors, on a davit on a rig. Put a bullet
# in the bell, or hit the bell, and everybody this floor has left comes now, and half as many again who hear the bell from further down. Half of the enemies go to
# the bell first, one on top of the other, and the others straight for the player. The bell's swing is the clock: slower and slower, and with every
# stroke all the lamps flinch. Everybody dead before the bell hangs still, and the player may take one more coffin. Ringing has to be a bet: a player who rings
# the bell as soon as possible must die of the ringing more often than a player who never rings. With fewer than half of the enemies still to come the bell is dumb, or
# the player would ring the bell for the last enemy.
# rush.gd decides what the bell does to the floor. This file is the bell, and what the enemies around the bell do.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Shade := preload("res://game/shade.gd")
const LONG := 8.0 # seconds the bell swings,
const EACH := 0.8 # and for each one who comes
const MORE := 0.5 # times as many as were left come as well,
const MAD := 1.35 # times as fast as the enemies would be otherwise,
const HURRY := 2.9 # and nobody on two legs any slower than that: with walkers you'd only have to walk away from,
const TO_BELL := 0.6 # and so many of all the enemies go to the bell first
const LISTENS := 2.0 # before the enemies come
const HALF := 0.5 # share of a floor that has to be still to come
const WIDE := 0.4 # the bell's radius, before the bell is made bigger
const BIG := {gallows = 1.32, fire = 1.12, ship = 1.2}
const PIVOT := {gallows = 3.1, fire = 3.05, ship = 2.95} # how high the bell hangs
const DEEP := {gallows = 1.0, fire = 0.66, ship = 0.85} # and how far out over the floor
const SWINGS := 1.05 # radians, at first
const REACH := 2.1 # metres from under the bell: near enough to get hold of the bell
const STAYS := 1.6 # seconds each enemy stays at least,
const ALL_GO := 8.0 # and until so long after the ringing began, and then all the enemies come for the player
const KNOWS := 3.6 # metres; near enough to read the bell's tag

var known: bool: # you've rung one, in any of your games
	get: return arena.hud.learnt("bell") > 0

var arena: Node3D
var look := "gallows"
var number := 0
var stands := false # on the roof, and not on the parapet
var bronze := Node3D.new() # what swings
var clapper := Node3D.new()
var rope := Node3D.new()
var hard := StaticBody3D.new() # what a shot meets
var lamp := OmniLight3D.new()
var beacon: MeshInstance3D # the red lamp over the one indoors
var rung := false
var dumb := false
var total := 1.0
var left := 0.0 # seconds until the bell hangs still
var turn := 0.0 # where the bell is in the swing
var angle := 0.0
var wobble := 0.0 # from being hit
var wobbles := 0.0
var tongue := 0.0 # the clapper comes after the bell
var clock := randf() * 9
var strokes := 0
var blown := false # by this KABOOM
var ranks := [] # the tags of the enemies who are at the bell,
var ranked := 0 # and in which step that was

# Whether a floor has one.
static func hangs(tower: int, n: int) -> bool:
	return n % Arena.BOSS_EVERY != 0 and not Arena.Goals.of(tower, n) and Floors.plan_of(tower, n) not in ["crane", "bowels", "rift", "shaft"] and not Floors.slabbed(tower, n)

# Hangs the bell up, where the player sees the bell when the player comes. Takes the bell's cell.
static func hang(from: Node3D, root: Node3D, plan: Dictionary, n: int, taken: Dictionary) -> void:
	var shell := Floors.shell(from.tower_seed, n)
	var rng := Arena.seeded(hash("%d/%d/bell" % [from.tower_seed, n]))
	var frame := Arena.Rig.of(from.tower_seed, n)
	var gates: Dictionary = frame.get("gates", {})
	var decks: Dictionary = frame.get("decks", {})
	var arrive: Vector2 = Vector2(Arena.stairs_of(n - 1).cells.get_center()) if n > 1 else Vector2(8, Arena.ROWS - 2)
	var best := []
	var most := -INF
	for at: Vector2i in plan if n == 1 else {}: # the first one you ever see stands right in front of you
		var to := Vector2(at) - arrive
		var worth := -absf(to.length() * Arena.CELL - 9) * 2 - absf(absf(atan2(to.x, -to.y)) - 0.45) * 12 + rng.randf()
		if worth > most and not Floors.kept_clear(at, n) and range(9).all(func(k: int) -> bool: return plan.get(at + Vector2i(k % 3 - 1, k / 3 - 1), " ") == "."):
			most = worth
			best = [at, Vector2i(0, -1)]
	for at: Vector2i in plan if not best else {}:
		if plan[at] != "." or at in taken or Floors.kept_clear(at, n):
			continue
		for way in Floors.WAYS:
			var beside := Vector2i(way.y, way.x)
			if plan.get(at + way, " ") != ("#" if shell == "inside" else " ") or [at, way] in gates or [at + beside, at - beside, at - way].any(func(c: Vector2i) -> bool: return plan.get(c, " ") not in ".S"):
				continue
			if [at, at - way].any(func(c: Vector2i) -> bool: return Vector3i(c.x, 1, c.y) in decks): # the bell would hang in a walkway
				continue
			if shell != "inside" and [at + beside + way, at - beside + way].any(func(c: Vector2i) -> bool: return plan.get(c, " ") != " "): # no corners: the lamps are in the corners
				continue
			var to := Vector2(at) - arrive
			var worth := -absf(to.length() * Arena.CELL - 12) + rng.randf() * 5 + (4.0 if (Vector2(way)).dot(to.normalized()) > 0.5 else 0.0) # the bell faces the player
			if range(1, 9).all(func(k: int) -> bool: return plan.get(Vector2i((arrive + to * k / 9.0).round()), " ") not in "#D"): # and nothing is in between
				worth += 5
			if worth > most:
				most = worth
				best = [at, way]
	if best.is_empty():
		return
	var new_bell = load("res://game/bell.gd").new()
	new_bell.arena = from
	new_bell.number = n
	new_bell.name = "bell"
	new_bell.look = {open = "gallows", inside = "fire", rig = "ship"}[shell]
	new_bell.stands = plan.get(best[0] + best[1], " ") == "."
	new_bell.position = from.cell_center(best[0].x, best[0].y) + Vector3(best[1].x, 0, best[1].y) * (1.0 - DEEP[new_bell.look])
	new_bell.rotation.y = atan2(-best[1].x, -best[1].y) # the bell looks into the wall
	taken[best[0]] = best[1]
	root.add_child(new_bell)
	new_bell.build()

# At once, and not when the bell is shown: some floors are made ready and never come.
func build() -> void:
	var paint := Arena.Dressing.new({}, 0)
	call("build_" + look, paint)
	Arena.batch(self, paint.boxes)
	var high: float = PIVOT[look]
	bronze.position.y = high
	bronze.scale = Vector3.ONE * BIG[look]
	add_child(bronze)
	paint.boxes = []
	cast(paint)
	Arena.batch(bronze, paint.boxes)
	bronze.add_child(clapper)
	paint.boxes = []
	paint.add(Vector3(0.05, 0.58, 0.05), Vector3(0, -0.4, 0), paint.paint("2c2a26", 0.7))
	paint.add(Vector3(0.15, 0.17, 0.15), Vector3(0, -0.72, 0), paint.paint("3a3834", 0.8))
	Arena.batch(clapper, paint.boxes)
	rope.position = Vector3(0, -0.8, 0)
	clapper.add_child(rope)
	paint.boxes = []
	for k in 4: # a rope to pull the bell by, that nobody needs any more
		paint.add(Vector3(0.045, 0.16, 0.045), Vector3(0, -0.08 - k * 0.15, 0), paint.paint("8a7348"))
	paint.add(Vector3(0.09, 0.09, 0.09), Vector3(0, -0.68, 0), paint.paint("7a6440"))
	Arena.batch(rope, paint.boxes)
	hard.collision_layer = Arena.ROOF # whatever flies meets the bell, and the player does, but no enemy: enemies would stand there forever
	hard.set_meta("bell", self)
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = WIDE + 0.06
	shape.shape.height = 0.86
	shape.position.y = -0.43
	hard.add_child(shape)
	bronze.add_child(hard)
	add_child(lamp)
	add_child(Shade.new(bronze, 0.02)) # the wind always moves the bell a little

# Rings of blocks, wider and wider, with a lip.
func cast(paint: RefCounted) -> void:
	var colors: Array = {gallows = ["7a5a26", "8c6a2e", "6a5128", "5a6a4c"], fire = ["b01c12", "c22a18", "9a160e", "c22a18"], ship = ["c89a3c", "d8ac4a", "b98a30", "caa04a"]}[look]
	const RINGS := [[-0.1, 0.15, 0.09], [-0.18, 0.21, 0.1], [-0.28, 0.25, 0.12], [-0.4, 0.27, 0.13], [-0.52, 0.29, 0.13], [-0.63, 0.32, 0.11], [-0.72, 0.36, 0.09], [-0.8, 0.41, 0.09]]
	for i in RINGS.size():
		var r: Array = RINGS[i]
		var many := 12 if i > 1 else 8
		for k in many:
			var a := (k + 0.5 * (i % 2)) * TAU / many
			var color: String = colors[(k * 5 + i * 3) % 4]
			if look == "fire" and i == 4: # a white band
				color = "d8d2c0"
			elif i == 5 and look != "fire":
				color = colors[2]
			paint.add(Vector3(TAU * r[1] / many * 1.12, r[2], 0.06), Vector3(sin(a) * r[1], r[0], cos(a) * r[1]), paint.paint(color, 0.75), Vector3(0, a, 0))
	paint.add(Vector3(0.24, 0.08, 0.24), Vector3(0, -0.05, 0), paint.paint(colors[0], 0.75))
	for side: float in [-1, 1]:
		paint.add(Vector3(0.07, 0.2, 0.09), Vector3(side * 0.08, 0.06, 0), paint.paint("2c2a26", 0.7))
	paint.add(Vector3(0.34, 0.12, 0.16), Vector3(0, 0.16, 0), paint.paint("3a2c1c")) # the yoke the bell turns with

# -z is outwards, over the parapet. An old gallows, with the noose still hanging there.
func build_gallows(paint: RefCounted) -> void:
	var wood: Array = ["4a3622", "3c2b1a", "54402a"]
	var out: float = -DEEP.gallows - 0.3
	paint.add(Vector3(0.28, 4.2, 0.28), Vector3(0, 1.7, out), paint.paint(wood[0]))
	paint.add(Vector3(0.34, 0.2, 0.34), Vector3(0, Arena.PARAPET_H + 0.1, out), paint.paint("2c2f30", 0.6))
	paint.add(Vector3(0.22, 0.24, 2.5), Vector3(0, 3.55, out + 1.05), paint.paint(wood[1]))
	paint.add(Vector3(0.15, 0.15, 1.3), Vector3(0, 3.04, out + 0.52), paint.paint(wood[2]), Vector3(-0.8, 0, 0))
	paint.add(Vector3(0.32, 0.12, 0.32), Vector3(0, 3.84, out), paint.paint(wood[2]), Vector3(0, 0.3, 0))
	for z: float in [-0.09, 0.09]:
		paint.add(Vector3(0.36, 0.07, 0.05), Vector3(0, 3.4, z), paint.paint("2c2a26", 0.7))
	for side: float in [-1, 1]: # the irons the bell turns in
		paint.add(Vector3(0.06, 0.34, 0.14), Vector3(side * 0.27, 3.28, 0), paint.paint("2c2a26", 0.7))
	for k in 5: # a noose at the end of the beam
		paint.add(Vector3(0.04, 0.12, 0.04), Vector3(0, 3.38 - k * 0.11, 1.0), paint.paint("8a7348"))
	for k in 8:
		var a := k * TAU / 8
		paint.add(Vector3(0.1, 0.04, 0.04), Vector3(sin(a) * 0.12, 2.7 + cos(a) * 0.15, 1.0), paint.paint("8a7348"), Vector3(0, 0, -a))
	lantern(paint, Vector3(0, 2.95, out + 0.34), Color("ffb050"))
	if not stands:
		return
	for k in 4: # the gallows' feet, and what holds the feet down
		var a := k * PI / 2 + PI / 4
		var foot := Vector3(sin(a), 0, cos(a))
		paint.add(Vector3(0.2, 0.18, 1.15), Vector3(0, 0.09, out) + foot * 0.55, paint.paint(wood[k % 3]), Vector3(0, a, 0))
		paint.add(Vector3(0.13, 0.13, 1.25), Vector3(0, 0.62, out) + foot * 0.42, paint.paint(wood[(k + 1) % 3]), Vector3(0.95, a, 0))
		paint.add(Vector3(0.3, 0.24, 0.26), Vector3(0, 0.14, out) + foot * 1.05, paint.paint(["6a6a64", "5a5c56"][k % 2]), Vector3(0, a + 0.3 * k, 0))
	Arena.hard(self, [[Vector3(0, 1.9, out), Vector3(0.28, 3.8, 0.28)]])

func build_fire(paint: RefCounted) -> void:
	var back: float = -DEEP.fire + 0.02
	paint.add(Vector3(0.7, 1.1, 0.06), Vector3(0, 2.6, back), paint.paint("8a120c", 0.3))
	paint.add(Vector3(0.56, 0.96, 0.05), Vector3(0, 2.6, back + 0.03), paint.paint("2a1614", 0.2))
	for y: float in [2.2, 3.02]:
		paint.add(Vector3(0.6, 0.05, 0.05), Vector3(0, y, back + 0.06), paint.paint("d8d2c0"))
	paint.add(Vector3(0.12, 0.12, DEEP.fire + 0.3), Vector3(0, 3.32, back + (DEEP.fire + 0.3) / 2), paint.paint("3c4146", 0.8))
	paint.add(Vector3(0.08, 0.08, 0.62), Vector3(0, 3.07, back + 0.26), paint.paint("3c4146", 0.8), Vector3(-0.72, 0, 0))
	for side: float in [-1, 1]:
		paint.add(Vector3(0.05, 0.3, 0.1), Vector3(side * 0.22, 3.15, 0), paint.paint("3c4146", 0.8))
	lantern(paint, Vector3(0, 3.6, back + 0.2), Color("ff3018"))

func build_ship(paint: RefCounted) -> void:
	var out: float = -DEEP.ship - 0.3
	paint.add(Vector3(0.18, 3.5, 0.18), Vector3(0, 1.5, out), paint.paint("c8941c", 0.4))
	paint.add(Vector3(0.36, 0.1, 0.36), Vector3(0, Arena.PARAPET_H + 0.05, out), paint.paint("2a2e32", 0.6))
	for k in 4: # the davit's arm bends over
		var a := k * 0.42
		paint.add(Vector3(0.16, 0.16, 0.42), Vector3(0, 3.2 + sin(a + 0.2) * 0.2, out + 0.1 + k * 0.33), paint.paint(["c8941c", "1c1e20"][k % 2], 0.4), Vector3(-0.5 + k * 0.17, 0, 0))
	for side: float in [-1, 1]:
		paint.add(Vector3(0.05, 0.36, 0.12), Vector3(side * 0.24, 3.12, 0), paint.paint("565d64", 0.8))
	paint.add(Vector3(0.52, 0.06, 0.1), Vector3(0, 3.32, 0), paint.paint("565d64", 0.8))
	lantern(paint, Vector3(0, 2.6, out + 0.2), Color("ffc860"))

func lantern(paint: RefCounted, at: Vector3, color: Color) -> void:
	beacon = Arena.mesh_box(Vector3(0.15, 0.2, 0.15), Arena.glow(color, 3.0), at)
	add_child(beacon)
	for y: float in [-0.13, 0.13]:
		paint.add(Vector3(0.21, 0.04, 0.21), at + Vector3.UP * y, paint.paint("1c1e20", 0.6))
	lamp.position = at + Vector3(0, -0.1, 0.5)
	lamp.light_color = color
	lamp.light_energy = 2.2
	lamp.omni_range = 7.0

func middle() -> Vector3:
	return bronze.global_transform * Vector3(0, -0.45, 0)

# Where the enemies stand who want the bell.
func under() -> Vector3:
	return global_position + global_basis.z * 0.25

# What the bell stands on is in the way of everybody.
func stands_on() -> Vector3:
	return global_position - global_basis.z * (DEEP.gallows + 0.3)

# Whether enemies still come to the bell.
func calls() -> bool:
	return left > 0 and left > total * 0.2

# --- Being hit ---

# A shot, a blade, a fist, or an enemy who was thrown.
func struck(at: Vector3, way: Vector3) -> void:
	wobbles += (3.4 if not dumb else 1.6) * (1.0 if (global_basis.inverse() * way).x > 0 else -1.0)
	arena.burst(at, Color("ffd070"), 12)
	if arena.quiet or arena.rush.bell != self or arena.next:
		arena.play("bell_hammer", at, 1.24)
		return
	if dumb:
		arena.play("stop_bell", at, 1.1)
		return
	if not rung and not arena.rush.leads(): # what the bell does, the player who leads has to say (rings)
		arena.play("bell_hammer", at, 0.91)
	elif rung:
		arena.play_for_all("bell_hammer", at, 1.36, -5)
	arena.rush.ring()

# The bell begins to swing.
func swing(secs: float) -> void:
	rung = true
	arena.hud.learn.call("bell")
	total = secs
	left = secs
	turn = PI / 2 - 0.5
	strokes = 0
	arena.play("bell_hammer", middle())
	stroke(1.0)

# There's hardly any enemy left to call: the bell's clapper falls out.
func fall_silent() -> void:
	if rung or dumb:
		return
	dumb = true
	if not clapper.is_visible_in_tree():
		return
	clapper.hide()
	var iron := Arena.mesh_box(Vector3(0.15, 0.6, 0.15), Arena.matte(Color("3a3834")))
	arena.gib_body(iron, Transform3D(Basis(), clapper.global_position + Vector3.DOWN * 0.55), AABB(Vector3(-0.08, -0.3, -0.08), Vector3(0.16, 0.6, 0.16)), Vector3(randfn(0, 0.5), -1, 0) + global_basis.z * 0.6, Arena.matte(Color("3a3834")))
	arena.play("drop_clapper", clapper.global_position)

# The clapper meets the bell: the player hears the stroke, every lamp flinches, and the sound goes out over the floor.
func stroke(much: float) -> void:
	strokes += 1
	var at := middle()
	# Only the clapper sets the rhythm. Keep the last strokes audible as the swing slows.
	var toll := "fire_bell" if look == "fire" else "ship_bell" if look == "ship" else "gallows_bell"
	arena.play(toll, at, lerpf(0.96, 1.01, much), lerpf(-3, 4, much))
	arena.rush.dip = maxf(arena.rush.dip, 0.35 + 0.65 * much)
	arena.player.rattle(0.75 * much * clampf(1.3 - at.distance_to(arena.player.position) / 26, 0.25, 1))
	arena.only_here(wave.bind(at, much))

func wave(at: Vector3, much: float) -> void:
	var many := 44 if strokes < 2 else 22
	for i in many:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / many)
		var ring = arena.burst(at + way * 0.5, Color("ffc860"), 3, 0.05 + 0.06 * much)
		ring.shine = 1.8 * much
		ring.direction = way
		ring.spread = 3
		ring.slowest = 13
		ring.fastest = 15
		ring.gravity = 0.0
		ring.life = 0.35 + 0.65 * much
		ring.shrinks = true
	for i in 18 if strokes < 2 else 0: # and along the floor, as if the roof had been hit
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * (i + 0.5) / 18)
		var dust = arena.burst(under() + way * 0.8 + Vector3.UP * 0.12, Color("5a5249").darkened(randf() * 0.4), 11, 0.26)
		dust.direction = way + Vector3.UP * 0.1
		dust.spread = 9
		dust.slowest = 3
		dust.fastest = 15
		dust.damping = 13
		dust.gravity = 0.4
		dust.life = 1.1
		dust.shrinks = true
	for i in 8 if strokes < 2 else 3: # and rust comes down
		var rust = arena.burst(at + Vector3(randfn(0, 0.2), 0.3, randfn(0, 0.2)), Color("6a4020"), 6, 0.05)
		rust.direction = Vector3.DOWN
		rust.slowest = 0.3
		rust.fastest = 2.5

func _physics_process(delta: float) -> void:
	clock += delta
	var due: float = arena.city.kaboom.due(global_position)
	if due < 0 and due > -1 and not blown:
		swept()
	blown = due < 0 and due > -5
	wobbles += (-wobble * 60 - wobbles * 3.2) * delta
	wobble += wobbles * delta
	if left > 0:
		if arena.city.kaboom.since > arena.City.Kaboom.ARRIVES + arena.player.fall.TIMES.down.over + 1: # no enemy comes while the player is on the ground, so the time doesn't count
			left -= delta
		var share := clampf(left / total, 0, 1)
		var before := turn
		turn += lerpf(2.1, 5.4, share) * delta
		var most := SWINGS * pow(share, 0.62) + 0.03
		angle = sin(turn) * most
		if floori(before / PI - 0.5) != floori(turn / PI - 0.5): # at the end of a swing
			stroke(share)
		if left <= 0:
			hangs_still()
	else: # a little, in the wind
		var wind: float = 0.02 + 0.05 * arena.city.now.wind * (1 - arena.cover)
		angle = lerpf(angle, (sin(clock * 1.13) + 0.5 * sin(clock * 1.9 + 1)) * wind, minf(delta * 3, 1))
	bronze.rotation = Vector3(0, 0, angle + wobble * 0.05)
	tongue = lerpf(tongue, -angle * 1.25, 1 - exp(-delta * 7))
	clapper.rotation.z = clampf(tongue - angle * 0.3, -0.42, 0.42)
	rope.rotation.z = clampf(-angle - clapper.rotation.z + sin(clock * 1.7) * 0.05, -1.2, 1.2)
	lamp.light_energy = 2.2 + 3.5 * arena.rush.dip if left > 0 else 2.2
	if arena.rush.bell == self and not rung and not dumb and not arena.next and Engine.get_physics_frames() % 3 == 0: # an enemy the player has thrown hits the bell
		for e in arena.near(middle() + Vector3.DOWN * 0.9, 1.2):
			if e.parts and (e.goals or e.thrown) and e.parts[0].linear_velocity.length() > 9:
				struck(middle(), e.parts[0].linear_velocity.normalized())
				return

func hangs_still() -> void:
	left = 0.0
	arena.play("stop_bell", middle())
	if not arena.next:
		arena.play("spent_bell", middle())
		arena.hud.announce("THE BELL HANGS STILL")

# A KABOOM gives the bell a new push. The push only counts if the bell was swinging.
func swept() -> void:
	wobbles += 9
	if left > 0:
		left = total
		stroke(1.0)

# --- What the bell's tag says ---

func can_read() -> bool:
	var off: Vector3 = arena.player.position - under()
	return arena.rush.bell == self and Vector2(off.x, off.z).length() < KNOWS and absf(off.y) < 2 and left <= 0 and not arena.next

# Until the player has read the tag once, the player is shown the way there.
func wants_you() -> bool:
	if can_read():
		arena.rush.told = true
	return not known and not arena.rush.told and number < 4 and not dumb and not rung and arena.rush.bell == self and arena.rush.mood == "lull" and not arena.next

func prompt() -> String:
	if not can_read() or rung:
		return ""
	if known: # the player only wants to hit the bell
		var off: Vector3 = middle() - arena.player.camera.global_position
		return "[V] RING THE BELL" if not dumb and off.length() < 2.6 and off.normalized().dot(-arena.player.camera.global_basis.z) > 0.8 else ""
	return "TOO LATE. THE BELL HAS LOST THE TONGUE" if dumb else "SHOOT THE BELL: ALL ENEMIES COME NOW"

func details() -> Array[String]:
	var all: Array[String] = []
	if not known and dumb and number > 1:
		all.append("ring the next one before the last enemies come")
	elif not known and not dumb: # you've never seen a coffin on the first floor
		all.append("more enemies, all at once. All dead before the bell hangs still: one more coffin" if number > 1 else "all enemies at once, and half as many again")
	return all

# --- The enemies who want the bell ---

# An enemy is under the bell: the enemy reaches for the bell, and enemies who come later climb on top. Moves the enemy instead of the enemy's own step. False once the enemy
# has had enough, or while the enemy is still on the way.
func mob(e: Node3D, delta: float) -> bool:
	if Vector2(e.called.x - under().x, e.called.z - under().z).length() > 1.5: # another noise calls that enemy: a thrown bell (loose.gd), a phone (shredder.gd). A bell that hung still once sent everybody back
		return false
	var off: Vector3 = (under() - e.position) * Vector3(1, 0, 1)
	var to_you: Vector3 = arena.player.position - e.position
	if not calls() or e.final or e.health < e.max_health and e.at_bell > 0.4 or to_you.length() < 3.0 or e.at_bell > STAYS and total - left > ALL_GO + (e.tag % 100) / 90.0:
		lets_go(e)
		return false
	if off.length() > REACH or e.crawling and off.length() > 1.4:
		return false
	e.at_bell += delta
	if e.crawling or e.boss or e.kind == "brute":
		return false
	var step := Engine.get_physics_frames()
	if ranked != step: # once for all the enemies
		ranked = step
		var here := under()
		ranks = arena.get_tree().get_nodes_in_group("enemies").filter(func(o: Node3D) -> bool: return o.called != Vector3.INF and o.rising <= 0 and not o.parts and ((here - o.position) * Vector3(1, 0, 1)).length() < REACH).map(func(o: Node3D) -> int: return o.tag)
		ranks.sort()
	var rank := ranks.bsearch(e.tag) # the later enemies go higher, and the enemies never quite agree about the order
	var layer := 0 if rank < 4 else 1 if rank < 8 else 2
	var around: float = rank * 2.4 + sin(clock * 0.7 + e.tag % 7) * 0.4
	var spot: Vector3 = under() + Vector3(sin(around), 0, cos(around)) * [0.95, 0.62, 0.3][layer]
	spot -= global_basis.z * minf((spot - under()).dot(global_basis.z) + 0.35, 0) # nobody stands in the parapet
	var high: float = arena.floor_y(number) + [0.0, 0.72, 1.3][layer] + (0.06 * sin(clock * 5 + e.tag % 9) if layer else 0.0)
	var want: Vector3 = spot - e.position
	want.y = 0
	e.velocity = want.limit_length(1) * 3.2 + Vector3.UP * (clampf((high - e.position.y) * 6, -5, 3.4) if layer else e.velocity.y - 18 * delta)
	e.move_and_slide()
	var at_bell: Vector3 = middle() - e.position
	if (step + e.tag) % 2: # twenty enemies in a heap are enough work: each enemy only moves the arms and legs in every other step
		return true
	delta *= 2
	e.face(at_bell, delta)
	e.shamble(maxf(want.length(), 0.25) * delta * 2)
	if layer: # knees and elbows into the enemies below
		e.turn(e.HIPS, -0.5, sin(clock * 3 + e.tag % 5) * 0.2, sin(clock * 4 + e.tag % 6) * 0.2, 0.5)
		for k in 2:
			e.turn(2 + k * 2, 0.9 + sin(clock * 6 + k * 3 + e.tag % 8) * 0.5, 0, (k * 2 - 1) * 0.35, 0.5)
			e.turn(7 + k * 2, -1.2, 0, 0, 0.5)
	var into: Transform3D = e.body.global_transform.affine_inverse()
	for k in 2: # both hands for the bell, one after the other
		var grabs := middle() + Vector3(sin(clock * 5 + k * 2.6 + e.tag % 10) * 0.35, sin(clock * 7.3 + k * 2 + e.tag % 11) * 0.3 - 0.1, cos(clock * 4.1 + k) * 0.2)
		e.reach(3 + k * 2, into * grabs, Vector3(k * 2 - 1.0, -0.3, 0.6), 0.6)
	e.turn(1, clampf(atan2(at_bell.y - 1.4, 0.8), -0.3, 0.9), 0, sin(clock * 3 + e.tag % 4) * 0.3, 0.5)
	if randf() < 0.024:
		wobbles += randfn(0, 1.0)
		arena.play("bell_scuff", middle(), randf_range(0.78, 1.1))
	return true

func lets_go(e: Node3D) -> void:
	e.called = Vector3.INF
	e.at_bell = 0.0
	if e.position.y > e.ground + 0.3:
		e.stumble_on()
