extends Node3D
# The antenna in the Climber's head (issue #73). The city leaves the antenna there when the Climber falls for the first time. Below half of the health
# the Climber draws lightning with the antenna: the antenna fills with current, marks of blocks light up on the floor around the player, and a second later
# the lightning comes out of the antenna into every mark at once.
# Always fair: there is a lane without marks (`plan`), the marks stay where the marks are, and a helpless player is spared (`helpless` in boss.gd).
# The antenna can be shot off, and then the lightning is over. The antenna has separate health, and lasts for ROUNDS at least.
# Hangs on the mesh of the Climber's head, so everything here is in the small units of giants.gd. climber.gd says when (`storm`), and each machine
# shows all of this alone (`deed`).

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const Wreck := preload("res://game/wreck.gd")
const S := Bodies.Giants.SCALE
const FOOT := Vector3(-0.25, 0.3, -0.15) # on the skull, over the eye the Climber still has
const LEANS := Vector3(-0.2, 0.0, 0.22)
const TALL := 1.0
const BOX := Vector3(0.34, 1.05, 0.26) # what a shot at the antenna meets
const LASTS := 0.16 # share of the Climber's health that the antenna takes
const FELT := 0.25 # share of a shot at the antenna that the Climber feels
const ROUNDS := 3 # of lightning, before the antenna can come off
const BELOW := 0.5 # share of the health from which on the lightning comes
const FAR := 26.0 # metres from the head to the player
const MARKS := [5, 6, 7] # by phase
const WIDE := 0.62 # metres from the middle of a mark to the rim
const AROUND := 4.0 # metres from the player to the furthest mark
const APART := 1.7 # metres from mark to mark
const LANE := 1.3 # metres that the marks stay away from the way out
const WARNS := 1.05 # seconds from the marks to the lightning
const HURTS := 36
const HIGH := 6.0 # metres over a mark where the lightning turns down
const SHOCKS := 2.6 # seconds that an enemy in a mark is held
const BURNS := 0.45 # share of an enemy's health
const BENDS := [[0.0, 0.0], [0.24, 0.2], [0.55, 0.85]] # radians, by how badly the antenna is hurt: in the middle, and near the top
const LIGHT := Color("4d8cff")
const HOT := Color("d8ecff")
const HEAT := [["26364a", 0.6], ["2f62c8", 1.4], ["4d8cff", 2.6], ["8cb8ff", 4.0], ["d8ecff", 6.0]] # the coils, from cold to full

var arena: Node3D
var climber: Node3D
var look := MeshInstance3D.new()
var coils := MeshInstance3D.new()
var lamp := OmniLight3D.new()
var solid := AnimatableBody3D.new()
var stage := 0 # 0 whole, 1 and 2 bent, 3 broken off
var left := 1.0
var rounds := 0 # of lightning so far
var loaded := false # the current is in there, and the lightning still to come
var t := 0.0 # seconds since the current came
var heat := 0.0 # 0-1
var marks: Marks
var hum: Node
var next_arc := 0.0
var landing: Array[Vector3] = [] # marks whose stones still have to fly

func _init(of: Node3D) -> void:
	climber = of
	arena = of.arena

func _ready() -> void:
	position = FOOT
	rotation = LEANS
	add_child(look)
	add_child(coils)
	coils.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.light_color = LIGHT
	lamp.omni_range = 24
	lamp.light_energy = 0
	lamp.hide()
	add_child(lamp)
	solid.sync_to_physics = false
	solid.top_level = true
	solid.collision_layer = 0
	solid.collision_mask = 0
	solid.set_meta("zombie", climber)
	solid.set_meta("outline", true)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = BOX * S
	solid.add_child(shape)
	add_child(solid)
	dress()
	hide()

# --- What the antenna looks like ---

# Where the antenna's middle is that far up, and which way the antenna goes on from there.
static func along(bent: int, y: float) -> Transform3D:
	var at := Transform3D(Basis.IDENTITY, Vector3.UP * minf(y, 0.48))
	if y > 0.48:
		at = at * Transform3D(Basis(Vector3.BACK, BENDS[bent][0]), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3.UP * (minf(y, 0.78) - 0.48))
	if y > 0.78:
		at = at * Transform3D(Basis(Vector3.RIGHT, BENDS[bent][1]), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3.UP * (y - 0.78))
	return at

# The antenna's blocks, or only the blocks that glow once the current is in there.
static func blocks(bent: int, glowing: bool) -> Array:
	var all := []
	var put := func(shines: bool, color: Variant, size: Vector3, y: float, off := Vector3.ZERO, turn := Vector3.ZERO) -> void:
		if shines == glowing:
			var at := along(mini(bent, 2), y) * Transform3D(Basis.from_euler(turn), off)
			all.append([color, size, at.origin, at.basis.get_euler()])
	var steel := ["5c6268", "4a4f55", "6a4a34"] # and some rust
	put.call(false, "3a3d40", Vector3(0.28, 0.05, 0.26), 0.0) # the plate the antenna stood on, bolts and all
	for k in 4:
		put.call(false, "7a7f84", Vector3(0.045, 0.04, 0.045), 0.03, Vector3(0.1 * (k % 2 * 2 - 1), 0, 0.09 * (k / 2 * 2 - 1)))
	var top := 0.3 if bent > 2 else TALL - 0.06
	var y := 0.05
	while y < top: # the mast in short pieces, so a bent mast is bent
		var k := roundi(y * 10)
		var thin := 0.07 if y < 0.48 else 0.05
		put.call(false, steel[k % 3], Vector3(thin, 0.104, thin), y)
		if y < 0.45: # a frame around the lower half
			for n in 4:
				put.call(false, steel[(k + n) % 2], Vector3(0.022, 0.104, 0.022), y, Vector3(0.09 * (n % 2 * 2 - 1), 0, 0.08 * (n / 2 * 2 - 1)))
			put.call(false, steel[(k + 1) % 3], Vector3(0.2, 0.02, 0.02), y + 0.04, Vector3(0, 0, 0.08 * (k % 2 * 2 - 1)))
			put.call(false, steel[k % 2], Vector3(0.02, 0.02, 0.18), y - 0.01, Vector3(0.09 * (k % 2 * 2 - 1), 0, 0))
		y += 0.1
	if bent > 2: # torn off
		for k in 4:
			put.call(false, "8a8f94", Vector3(0.025, 0.12 + 0.04 * (k % 3), 0.02), 0.33, Vector3(0.03 * (k % 2 * 2 - 1), 0, 0.03 * (k / 2 * 2 - 1)), Vector3(0.3 * (k % 2 * 2 - 1), 0, 0.4 * (k / 2 * 2 - 1)))
		return all
	for k in 3: # what keeps the current in
		put.call(false, ["9a4a34", "c8c0ac", "9a4a34"][k], Vector3(0.17, 0.032, 0.17), 0.5 + k * 0.05)
		put.call(true, "", Vector3(0.1, 0.02, 0.1), 0.525 + k * 0.05)
	for k in 5: # arms to all sides, each shorter than the arm below
		var long := 0.36 - k * 0.055
		for side: float in [-1, 1]:
			if bent == 1 and (k * 2 + int(side > 0)) in [1, 4, 7] or bent == 2 and (k * 2 + int(side > 0)) not in [2, 5, 9]: # shot off
				continue
			var hangs := 0.7 if bent == 1 and k == 3 or bent == 2 else 0.0
			var way := (Vector3.RIGHT if k % 2 == 0 else Vector3.BACK) * side
			var turn := Basis(Vector3.UP.cross(way), hangs) if hangs else Basis.IDENTITY
			var size := Vector3(long, 0.03, 0.03) if k % 2 == 0 else Vector3(0.03, 0.03, long)
			put.call(false, steel[k % 2], size, 0.64 + k * 0.06, turn * way * long / 2, turn.get_euler())
			put.call(true, "", Vector3.ONE * 0.055, 0.64 + k * 0.06, turn * way * long, turn.get_euler())
	for k in 3: # a cable that has come loose
		put.call(false, "1a1a1c", Vector3(0.02, 0.13, 0.02), 0.6 - k * 0.11, Vector3(0.09 + 0.02 * k, 0, 0.1), Vector3(0, 0, 0.15 - 0.2 * (k % 2)))
	put.call(true, "", Vector3(0.028, 0.16, 0.028), TALL - 0.03)
	put.call(false, Arena.glow(Color("ff1408"), 4) if bent < 2 else "2a0c0a", Vector3(0.09, 0.08, 0.09), TALL - 0.12) # the light for the aeroplanes
	return all

func dress() -> void:
	look.mesh = Bodies.prop_mesh("antenna%d" % stage, blocks(stage, false))
	look.material_override = null
	coils.visible = stage < 3
	if stage < 3:
		var all := blocks(stage, true)
		for b: Array in all:
			b[0] = Arena.glow(HOT, 1.0)
		coils.mesh = Bodies.prop_mesh("coils%d" % stage, all)
	glows()

func glows() -> void:
	var how: Array = HEAT[clampi(roundi(heat * (HEAT.size() - 1)), 0, HEAT.size() - 1)]
	coils.material_override = Arena.glow(Color(how[0]), how[1])

func tip() -> Vector3:
	return look.global_transform * along(mini(stage, 2), TALL if stage < 3 else 0.35).origin

# Any place on the mast.
func somewhere() -> Vector3:
	var at := along(mini(stage, 2), randf_range(0.1, TALL)) * Vector3(randfn(0, 0.07), 0, randfn(0, 0.07))
	return look.global_transform * at

# --- Whether there is an antenna, and what shots do to the antenna ---

# The Climber comes back up with the antenna in the skull.
func grows() -> void:
	show()
	if climber.health > 0 and stage < 3:
		solid.collision_layer = Arena.ENEMY

func works() -> bool:
	return visible and stage < 3 and climber.health > 0

func follows() -> void:
	var b := global_basis.orthonormalized()
	solid.global_transform = Transform3D(b, global_position + b.y * BOX.y * S / 2)

# Where a shot meets the antenna, seen from the antenna. Null: nowhere.
func meets(from: Vector3, dir: Vector3) -> Variant:
	if not works():
		return null
	var back := global_transform.affine_inverse()
	return AABB(Vector3(-BOX.x / 2, 0, -BOX.z / 2), BOX).intersects_ray(back * from, (back.basis * dir).normalized())

# amount: what a shot at the antenna would do to the Climber. Returns what the Climber feels of the shot.
func takes(amount: int) -> int:
	if climber.lives_here():
		wears(float(amount) / climber.max_health)
	elif arena.coop: # the machine that moves the Climber counts
		arena.coop.net.tell("deed", [climber.tag, "worn", Vector3.ZERO, Vector3.ZERO, 2 + clampf(float(amount) / climber.max_health, 0, 0.9)])
	return maxi(int(amount * FELT), 1)

func wears(share: float) -> void:
	if not works():
		return
	left = maxf(left - share / LASTS, 0.0 if rounds >= ROUNDS else 0.2)
	var now := 0 if left > 0.67 else 1 if left > 0.34 else 2 if left > 0 else 3
	if now > stage:
		climber.does("bends" if now < 3 else "snaps", tip(), Vector3.ZERO, now)

# What a hit on steel looks like, for everybody.
func rings(at: Vector3) -> void:
	arena.shock.sparks(at, 12, 0.05, 7.0, Color("ffc070"))
	arena.play("girder", at, randf_range(1.3, 1.7), -8)
	if stage:
		arena.shock.strand(at, somewhere(), 5, 0.05, 0.2, 1.0, 0.1)

func set_stage(to: int) -> void:
	if to <= stage or to > 3:
		return
	stage = to
	left = minf(left, [1.0, 0.67, 0.34, 0.0][to])
	dress()
	if stage > 2:
		solid.collision_layer = 0

# --- The lightning ---

# Where the marks go: the first where the player stands, the rest around the player, and none on the way out.
func plan(many: int) -> Array[Vector3]:
	var me: CharacterBody3D = arena.player
	var all: Array[Vector3] = []
	var under: Dictionary = arena.ray(me.position + Vector3.UP * 0.5, me.position + Vector3.DOWN * 2.5, Arena.SOLID) # a jump at the right moment ends no lightning
	var here: Variant = floor_at(me.position, under.position.y if under else me.position.y)
	if here == null:
		return all
	var way := way_out(here)
	if way == Vector3.ZERO: # shut in: no lightning rather than lightning without a way out
		return all
	var first: Variant = floor_at(here + (me.velocity * Vector3(1, 0, 1) * 0.2).limit_length(0.7), here.y)
	all.append(first if first != null else here)
	for tries in 90:
		if all.size() >= many:
			break
		var off := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(APART, AROUND)
		if tries < 6 and all.size() < 3: # two where the player looks, because a player who aims at the Climber sees no floor nearer than three metres
			off = (-me.basis.z).rotated(Vector3.UP, randf_range(0.15, 0.6) * (tries % 2 * 2 - 1)) * randf_range(AROUND - 0.7, AROUND)
		var ahead := off.dot(way)
		if ahead > -0.5 and (off - way * ahead).length() < LANE:
			continue
		var at: Variant = floor_at(here + off, here.y)
		if at != null and all.all(func(other: Vector3) -> bool: return other.distance_to(at) > APART):
			all.append(at)
	return all

# The floor there, as high as the player stands, with room for a whole mark. Null: a wall, or nothing.
func floor_at(at: Vector3, high: float) -> Variant:
	var other: bool = arena.rig != null and absf(high - climber.ground) > 0.7 # on a walkway the map says nothing about what is under the player's feet
	for k in 5:
		var by := at + (Vector3.ZERO if k == 0 else Vector3.FORWARD.rotated(Vector3.UP, k * PI / 2) * WIDE * 0.8)
		by.y = high
		if other:
			if arena.ray(by + Vector3.UP * 0.9, by + Vector3.DOWN * 0.9, Arena.SOLID).is_empty():
				return null
		elif not arena.is_roof(by) or arena.map.get(Vector2i(floori(by.x / Arena.CELL), floori(by.z / Arena.CELL))) == "#":
			return null
	var hit: Dictionary = arena.ray(Vector3(at.x, high + 0.9, at.z), Vector3(at.x, high - 1.6, at.z), Arena.SOLID)
	return hit.position if hit and hit.normal.y > 0.7 else null

# A way on which the player gets out of the marks on foot. The longest way, or any of the long ways.
func way_out(here: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var most := 0.0
	var turned := randf() * TAU
	for k in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, turned + k * TAU / 12)
		var far := 0.0
		for d: float in [0.9, 1.7, 2.5, 3.3]:
			if floor_at(here + way * d, here.y) == null or arena.ray(here + Vector3.UP * 0.7, here + Vector3.UP * 0.7 + way * (d + 0.4), Arena.WORLD | Arena.RAILS):
				break
			far = d
		if far >= 1.7 and far > most:
			most = far
			best = way
	return best

func deed(what: String, at: Vector3, much: float) -> void:
	match what:
		"loads": # out of the clouds and the whole tower into the antenna
			loaded = true
			t = 0.0
			lamp.show()
			climber.chief.dim_lamps(much - 0.6)
			climber.chief.quake(at, 0.7)
			arena.play("cord_fault", at, 0.7, 2)
			hum = arena.sounds.play_on("cord_hum", at, 0.5, 5.0, self)
			arena.bits.flare(at, LIGHT, 3.0, 8.0, 0.5)
		"marks":
			if not is_instance_valid(marks) or marks.goes >= 0:
				marks = Marks.new()
				marks.arena = arena
				arena.game.add_child(marks)
				arena.play("arc_jump", at, 0.7, 4)
			marks.add(at)
		"strikes":
			strikes()
		"fizzles": # the Climber lost hold, or was frozen
			ends()
			for k in 3:
				arena.shock.sparks(somewhere(), 14, 0.05, 6.0)
			arena.play("cord_burn", at)
			if is_instance_valid(marks):
				marks.fades()
		"bends":
			set_stage(int(much))
			burst(at)
			arena.play("girder", at, 0.95, 6)
		"snaps":
			snaps(at)

func ends() -> void:
	loaded = false
	arena.hush(hum)
	hum = null

# Pieces of the antenna, sparks and a bang.
func burst(at: Vector3) -> void:
	arena.shock.sparks(at, 40, 0.07, 12.0)
	arena.shock.sparks(at, 30, 0.06, 8.0, Color("ffb050"))
	arena.shock.smoke(at, 10, 0.35)
	arena.bits.flare(at, LIGHT, 3.0, 7.0, 0.4)
	arena.play("cord_fault", at, 1.2, 2)
	for k in 5:
		arena.shock.strand(somewhere(), at + climber.random_direction() * randf_range(1.5, 3.5), 7, 0.1, 0.35, 1.0, randf_range(0.12, 0.3))
	for k in 3:
		var size := Vector3(randf_range(0.7, 1.4), 0.12, 0.12)
		var steel := Arena.matte(Color(["5c6268", "6a4a34", "4a4f55"][k]))
		arena.gib_body(Arena.mesh_box(size, steel), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at), AABB(-size / 2, size), -climber.out() * randf_range(3, 8) + Vector3(randfn(0, 2), randf_range(2, 6), randfn(0, 2)), steel)

# The whole mast comes off, and falls on the roof.
func snaps(at: Vector3) -> void:
	ends()
	if is_instance_valid(marks):
		marks.fades()
	var mast := MeshInstance3D.new()
	mast.mesh = look.mesh
	var from := look.global_transform
	set_stage(3)
	arena.gib_body(mast, from.translated(-climber.out() * 1.2 + Vector3.UP * 0.6), AABB(Vector3(-0.12, 0, -0.12), Vector3(0.24, 0.9, 0.24)), -climber.out() * 7 + Vector3.UP * 3, Arena.flesh)
	burst(at)
	burst(tip())
	arena.city.bolt.glow(0.9, at)
	climber.chief.quake(at, 1.6)
	arena.play("uproot", at, 0.9, 5)
	arena.play("girder", at, 0.7, 8)

# From the antenna to a mark: over whatever stands between, and through whatever lies over the mark. Current runs through steel and wet stone, so what the
# player sees under a ceiling or a walkway comes out of the ceiling. Returns pieces of the way: [from, to].
func way_to(at: Vector3) -> Array:
	var up := at + Vector3.UP * HIGH
	var over: Dictionary = arena.ray(at + Vector3.UP * 0.4, up, Arena.WORLD | Arena.ROOF | Arena.GRATE)
	if not over:
		return [[tip(), up], [up, at]]
	return [[tip(), over.position + Vector3.UP * 0.9], [over.position, at]]

# All marks at once.
func strikes() -> void:
	ends()
	rounds += 1 # on every machine, because another machine may have to move the Climber from now on
	heat = 1.0
	var from := tip()
	var all: Array[Vector3] = []
	var me: CharacterBody3D = arena.player
	var in_mark := false
	if is_instance_valid(marks):
		all = marks.at.duplicate()
		in_mark = marks.holds(me.position)
		marks.queue_free()
	arena.city.bolt.strike(from) # out of the clouds into the antenna, and the picture is black, white and red for a moment
	arena.play("roof_bolt", from, 0.8, 4)
	climber.chief.quake(from, 1.2)
	for at in all:
		var hurried := randf_range(0.2, 0.36)
		for leg: Array in way_to(at):
			var many := clampi(int(leg[0].distance_to(leg[1]) * 0.9), 5, 11)
			arena.shock.strand(leg[0], leg[1], many, 0.3, 0.32, 1.0, hurried, 0.0, 2.6)
			arena.shock.strand(leg[0], leg[1], many, 0.12, 0.6, 1.0, hurried * 0.7)
		for k in 4: # and off to all sides over the floor
			arena.shock.strand(at + Vector3.UP * 0.1, at + Vector3(randfn(0, 1.0), 0.08, randfn(0, 1.0)), 4, 0.07, 0.12, 1.0, randf_range(0.15, 0.4))
		arena.shock.sparks(at + Vector3.UP * 0.1, 26, 0.07, 13.0)
		arena.bits.flare(at + Vector3.UP * 0.4, LIGHT, 2.4, 3.0, 0.45)
		arena.shock.strikes_down(at, WIDE + 0.55, SHOCKS, BURNS)
	if in_mark and not climber.chief.helpless():
		all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(me.position) < b.distance_squared_to(me.position))
		if climber.chief.strikes(HURTS, all[0], ((me.position - all[0]) * Vector3(1, 0, 1)).normalized() * 6 + Vector3.UP * 4.5): # and some of the current stays in the player's arms
			arena.shock.tingles = 1.6
	if all:
		arena.play("cord_fault", all[0], 0.85, 5)
	landing = all

# Stones out of the floor, soot and smoke: a few marks in each step.
func scorches(at: Vector3) -> void:
	var stone := Wreck.rubble_look(arena)
	arena.splat(at + Vector3.UP * 0.01, Vector3.UP, 2.3, Arena.SOOT, 1)
	arena.splat(at + Vector3.UP * 0.012, Vector3.UP, 1.3, Arena.SOOT, 1)
	Wreck.cracks(arena, at + Vector3.UP * 0.014, 1.9, 5)
	Wreck.dust(arena, at, 0.6)
	arena.shock.sparks(at + Vector3.UP * 0.1, 18, 0.06, 7.0, Color("ffb050"))
	arena.shock.smoke(at + Vector3.UP * 0.2, 7, 0.3)
	for k in 2:
		var size := Vector3(randf_range(0.18, 0.4), randf_range(0.14, 0.26), randf_range(0.18, 0.4))
		var rock := Arena.matte((stone * [0.7, 1.0][k]).clamp())
		arena.gib_body(Arena.mesh_box(size, rock), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at + Vector3.UP * 0.35), AABB(-size / 2, size), Vector3(randfn(0, 2.4), randf_range(4, 8.5), randfn(0, 2.4)), rock)
	var cell: Vector2i = arena.cell_of(at)
	if arena.map.get(cell) == "c":
		arena.smash(cell, Vector3.UP)

func _physics_process(delta: float) -> void:
	for k in mini(landing.size(), 2):
		arena.only_here(scorches.bind(landing.pop_back()))
	if not visible:
		return
	t += delta
	var was := heat
	heat = move_toward(heat, smoothstep(0.0, 1.5, t) if loaded else 0.0, delta * (4.0 if loaded else 0.9))
	if heat != was:
		glows()
	if heat <= 0.01 or stage > 2:
		lamp.hide()
		if stage == 2 and randf() < 0.03: # broken, and the current still looks for a way out
			arena.only_here(arena.shock.sparks.bind(somewhere(), 5))
			arena.shock.strand(somewhere(), somewhere(), 5, 0.04, 0.15, 1.0, 0.08)
		return
	next_arc -= delta
	if next_arc <= 0: # where the light comes from jumps about, but the light never goes dark in between: more than three flashes a second make some people ill
		next_arc = lerpf(0.09, 0.035, heat)
		lamp.show()
		lamp.light_energy = 11.0 * heat * arena.hud.Settings.flashes()
		lamp.position = along(mini(stage, 2), randf_range(0.5, 1.0)) * Vector3(randfn(0, 0.12), 0, randfn(0, 0.12))
		crawls()
	if is_instance_valid(hum) and "pitch_scale" in hum:
		hum.pitch_scale = 0.5 + 0.7 * heat

# Sparks and arcs that run up the mast, and out into the air once there is no more room in there.
func crawls() -> void:
	var shock: Node3D = arena.shock
	for k in 2 + int(heat > 0.5):
		var y := randf_range(0.05, 0.75)
		var a := randf() * TAU
		var on := look.global_transform
		var bent := mini(stage, 2)
		var low := on * (along(bent, y) * Vector3(cos(a) * 0.11, 0, sin(a) * 0.11))
		var high := on * (along(bent, y + 0.25) * Vector3(cos(a + 2) * 0.1, 0, sin(a + 2) * 0.1))
		shock.strand(low, high, 5, 0.06 + 0.06 * heat, 0.16, 1.0, 0.09)
	if randf() < heat * 0.8:
		shock.strand(tip(), tip() + climber.random_direction() * randf_range(0.8, 2.6) * heat, 6, 0.09, 0.3, 1.0, 0.1)
	if randf() < 0.4: # down over the skull
		shock.strand(global_position, climber.head_at + climber.random_direction() * 1.9, 6, 0.07, 0.25, 0.9, 0.1)
	if randf() < 0.35:
		arena.only_here(shock.sparks.bind(somewhere(), 7, 0.05, 5.0))
	if randf() < 0.3:
		arena.play("arc_jump", tip(), randf_range(0.7, 1.2), randf_range(-3, 2))
	if is_instance_valid(marks) and marks.at and randf() < 0.7: # the current already feels for the marks
		var at: Vector3 = marks.at.pick_random()
		shock.strand(at + Vector3.UP * 0.05, at + Vector3(randfn(0, 0.3), randf_range(0.6, 1.8), randfn(0, 0.3)), 5, 0.045, 0.14, 0.9, 0.09)

func _exit_tree() -> void:
	if is_instance_valid(arena) and is_instance_valid(hum):
		arena.hush(hum)

# --- The marks on the floor ---

# A black square, a rim of blocks that the current lifts off the floor, and a flash of lightning made of blocks, which fills up until the lightning comes.
class Marks extends Node3D:
	const SIGN := ["..##", ".##.", "####", "..#.", ".#..", "#..."] # from the side of the player
	const BIT := 0.16 # metres, one block of the sign
	const RIM := 16 # every other block stays on the floor, and says how far the mark goes
	const FADES := 0.35
	var arena: Node3D
	var at: Array[Vector3] = []
	var turned: Array[float] = [] # so the player can read the sign
	var bits: Array[Vector3] = []
	var t := 0.0
	var goes := -1.0 # seconds since the marks began to go
	var squares := copies(8)
	var rims := copies(8 * RIM)
	var dim := copies(8 * 14)
	var lit := copies(8 * 14)
	var lamp := OmniLight3D.new()

	func _ready() -> void:
		for y in SIGN.size(): # the lowest first, because the sign fills up from there
			for x in SIGN[y].length():
				if SIGN[SIGN.size() - 1 - y][x] == "#":
					bits.append(Vector3((x - 1.5) * BIT, 0, (SIGN.size() / 2.0 - 0.5 - y) * BIT))
		for kind: Array in [[squares, arena.pit], [rims, Arena.glow(LIGHT, 1.5)], [dim, Arena.glow(Color("1c3a78"), 0.7)], [lit, Arena.glow(HOT, 2.6)]]:
			kind[0].material_override = kind[1]
			add_child(kind[0])
		lamp.light_color = LIGHT
		lamp.omni_range = 7.5
		lamp.light_energy = 0
		lamp.add_to_group("bare") # no shadows
		add_child(lamp)

	static func copies(many: int) -> MultiMeshInstance3D:
		var m := MultiMeshInstance3D.new()
		m.multimesh = MultiMesh.new()
		m.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		m.multimesh.mesh = Arena.box_mesh(Vector3.ONE)
		m.multimesh.instance_count = many
		m.multimesh.visible_instance_count = 0
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3.ONE * -400, Vector3.ONE * 800)
		return m

	func add(place: Vector3) -> void:
		if at.size() >= 8:
			return
		var to: Vector3 = arena.player.camera.global_position - place
		at.append(place)
		turned.append(atan2(to.x, to.z) if Vector2(to.x, to.z).length() > 0.8 else arena.player.rotation.y)
		lamp.position = at.reduce(func(sum: Vector3, p: Vector3) -> Vector3: return sum + p, Vector3.ZERO) / at.size() + Vector3.UP * 1.3
		show_at()

	# Whether the player there stands in a mark.
	func holds(p: Vector3) -> bool:
		return at.any(func(place: Vector3) -> bool: return Vector2(p.x - place.x, p.z - place.z).length() < WIDE + 0.1 and p.y - place.y > -0.8 and p.y - place.y < 1.6)

	func fades() -> void:
		goes = maxf(goes, 0.0)

	func _physics_process(delta: float) -> void:
		t += delta
		if goes >= 0:
			goes += delta
		if goes > FADES or t > WARNS + 4.0: # whatever has become of the Climber
			queue_free()
			return
		if goes < 0 and holds(arena.player.position): # the current is in the player's hands already, so a player who looks elsewhere knows, too
			arena.shock.tingles = maxf(arena.shock.tingles, 0.4)
		show_at()

	func show_at() -> void:
		var there := smoothstep(0.0, 0.14, t) * (1 - smoothstep(0.0, FADES, goes))
		var u := clampf(t / WARNS, 0, 1)
		lamp.light_energy = (1.5 + 4.0 * u) * there * arena.hud.Settings.flashes()
		var full := int(u * bits.size() + 0.5)
		for n in at.size():
			var b := Basis(Vector3.UP, turned[n])
			squares.multimesh.set_instance_transform(n, Transform3D(b.scaled_local(Vector3(WIDE * 2.1, 0.03, WIDE * 2.1) * Vector3(there, 1, there)), at[n] + Vector3.UP * 0.02))
			for k in RIM:
				var rises := k % 2
				var a := k * TAU / RIM + t * 0.7 * rises
				var hops := absf(sin(t * (7 + k % 3) + k * 2.1 + n))
				var up := 0.07 + (0.12 + 1.4 * u * u) * hops * rises * (1.0 if goes < 0 else 0.0)
				var turn := Basis.from_euler(Vector3(t * (k % 3 - 1), a, t) * u * 2 * rises)
				rims.multimesh.set_instance_transform(n * RIM + k, Transform3D((Basis(Vector3.UP, -a) * turn).scaled_local((Vector3.ONE * (0.09 + 0.025 * (k % 3)) if rises else Vector3(0.1, 0.12, 0.17)) * there), at[n] + Vector3(cos(a) * WIDE, up, sin(a) * WIDE)))
			for k in bits.size():
				var place := at[n] + b * bits[k]
				var size := b.scaled_local(Vector3(BIT * 0.92, 0.07, BIT * 0.92) * there)
				var hot := k < full
				lit.multimesh.set_instance_transform(n * bits.size() + k, Transform3D(size if hot else Basis.from_scale(Vector3.ZERO), place + Vector3.UP * (0.08 + 0.03 * sin(t * 30 + k))))
				dim.multimesh.set_instance_transform(n * bits.size() + k, Transform3D(size if not hot else Basis.from_scale(Vector3.ZERO), place + Vector3.UP * 0.06))
		squares.multimesh.visible_instance_count = at.size()
		rims.multimesh.visible_instance_count = at.size() * RIM
		lit.multimesh.visible_instance_count = at.size() * bits.size()
		dim.multimesh.visible_instance_count = at.size() * bits.size()
