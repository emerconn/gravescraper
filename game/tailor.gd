extends "res://game/brute.gd"
# THE TAILOR (issue 84, number 49: TINY NIGHT): a tailor of the dead, thin, polite and four metres tall, with a doll's face of porcelain and a needle as long as a lance.
# The curse: stitches of light run over the floor and sew a loop around the player. Get out before the loop pulls tight, or the player is as small as a rat for a while
# (tiny.gd). Then the tailor stamps on the player, or puts a jar over the player, carries the jar up to the face and shakes. What helps a tiny player: tables and stools to
# hide under (a table takes one blow), pistols that lie about and are cannons now (F fires), and the red spool on the tailor's hip: the thread of the curse runs
# there. Shoot the spool, the thread tears, the player grows, and the tailor reels.
# With a player of the usual size the tailor stabs far ahead and sticks in the floor for a moment, and whips the measuring tape around at the height of the knee: jump.
# At two thirds half of the porcelain breaks, and two loops come at once. At one third all of the porcelain is gone, the coat falls, the shears come out, and three loops come.

const Tiny := preload("res://game/tiny.gd")
const Wreck := Boss.Wreck
const Giants := Bodies.Giants
const TALL := 2.25
const ENTERS := {pokes = [0.5, 1.15, 1.8, 2.3], rises = 2.5, out = 3.9, over = 4.9} # seconds
const CURSE := {raises = 0.5, sews = 1.45, over = 2.5, wide = 1.5, lasts = 16.0, again = 11.0} # sews: seconds from the first stitch until the loop pulls tight
const STAB := {back = 0.75, goes = 0.18, far = 7.0, wide = 0.95, stuck = 1.25, hurts = 30}
const TAPE := {winds = 0.65, spins = 0.7, over = 1.8, reach = 7.0, low = 0.25, high = 0.8, hurts = 18}
const STOMP := {lifts = 0.8, lands = 1.0, over = 1.45, wide = 0.6, hurts = 32, reach = 3.0}
const JAR := {comes = 1.0, lands = 1.18, lifts = 1.0, holds = 5.0, wide = 0.42, cracks = 5, hurts = 9}
const RESTS := [1.7, 1.2, 0.8]
const LONG := 3.5 # metres from the tailor to the point of the needle
const SPOOL := 9.0 # hits of a tiny gun that tear the thread
const SHOT := 0.055 # share of the tailor's health that a cannon takes
const ROUNDS := 3 # in each pistol

var curse_in := 2.5 # seconds until the next curse
var again := 0 # stabs still to come
var goal := Vector3.ZERO # on the floor
var from := Vector3.ZERO
var needle: MeshInstance3D
var blades: MeshInstance3D
var tails: MeshInstance3D
var spool := Node3D.new()
var spool_body := AnimatableBody3D.new()
var spool_worn := 0.0
var worn_at := -1 # the step in which the spool was hit last
var thread: MultiMeshInstance3D # from the tiny player to the spool
var tape: Node3D
var jar: Node3D
var cracks := 0
var ammo_was := 0
var shade: MeshInstance3D
var shop: Node3D # what a tailor's shop has, on the floor of the fight: [tables, pistols]
var tables: Array[Dictionary] = []
var pistols: Array[Dictionary] = []

func _ready() -> void:
	size = TALL
	super()
	wind_up = 0.6
	damage = 26
	rising = ENTERS.over
	grips = Vector2.ONE * (ENTERS.over - ENTERS.rises) # no arm goes through the floor, so the tailor turns on the way up
	hunch = 0.3
	charge = 1.4
	hull.shape.radius = 0.5
	Scars.plan(kind, "head", pieces[1].dims)
	tails = Bodies.prop("tails", Giants.tails())
	pieces[HIPS].mesh.add_child(tails)
	pieces[0].mesh.add_child(Bodies.prop("kit", Giants.kit()))
	var pins := Bodies.prop("cushion", Giants.cushion())
	pins.position = Vector3(-0.13, 0.12, 0)
	pieces[8].mesh.add_child(pins)
	needle = Bodies.prop("needle", Giants.needle())
	needle.position = Vector3(0, -0.26, 0.02)
	pieces[10].mesh.add_child(needle)
	blades = Bodies.prop("shears", Giants.shears())
	blades.position = Vector3(0, -0.28, 0)
	blades.hide()
	pieces[8].mesh.add_child(blades)
	spool.position = Vector3(-0.3, 0.02, -0.12) # on the hip, always in sight
	pieces[HIPS].mesh.add_child(spool)
	for b: Array in [[Color("ff2a18"), Vector3(0.13, 0.17, 0.13), 0.0], [null, Vector3(0.17, 0.03, 0.17), 0.1], [null, Vector3(0.17, 0.03, 0.17), -0.1]]:
		spool.add_child(Arena.mesh_box(b[1], Arena.glow(b[0], 1.6) if b[0] else Arena.matte(Color("4c3a26")), Vector3(0, b[2], 0)))
	spool_body.sync_to_physics = false
	spool_body.collision_layer = Arena.ENEMY
	spool_body.collision_mask = 0
	spool_body.set_meta("giant", self) # shots ask `shot`, through worm.gd
	spool_body.add_child(Arena.box_shape(Vector3(0.55, 0.6, 0.55)))
	spool_body.top_level = true
	add_child(spool_body)
	for e in eyes: # light behind the holes of the buttons
		e.scale = Vector3(0.55, 0.55, 1)
	thread = MultiMeshInstance3D.new()
	thread.multimesh = Arena.many_of(Arena.box_mesh(Vector3(0.012, 0.012, 1)), 12)
	thread.material_override = Arena.glow(Color("ff3a20"), 2.4)
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	thread.top_level = true
	thread.hide()
	add_child(thread)

func _physics_process(delta: float) -> void:
	super(delta)
	tends(delta)

func show_as(a: int, b: int, delta: float) -> void:
	super(a & 1, 0, delta)
	chief.open = 1.5 if b else 1.0
	tends(delta)

func shows() -> Array:
	return [int(wild > 0.5), int(act in ["stuck", "reels"])]

# On every machine, in every step.
func tends(delta: float) -> void:
	spool_body.global_transform = Transform3D(Basis(), spool.global_position)
	var me = arena.player
	var mine: bool = me.tiny.on() and me.tiny.by == self
	spool.rotation.y += delta * (9.0 if mine else 0.6)
	if jar:
		in_the_jar(delta)
	thread.visible = mine and health > 0
	if not shop and rising <= 0 and is_inside_tree():
		unpacks()
	for p in pistols: # a pistol turns with a tiny player who stands behind
		if not is_instance_valid(p.node):
			continue
		p.kick = move_toward(p.kick, 0, delta * 3)
		if mine and p.left > 0 and p.at.distance_to(me.position) < 0.75:
			var to: Vector3 = p.node.get_parent().global_basis.inverse() * me.aim_way()
			p.node.quaternion = p.node.quaternion.slerp(Basis.looking_at(to).get_rotation_quaternion(), 1 - exp(-delta * 9))
		p.gun.rotation.x = 0.5 * p.kick
		p.gun.position.z = 0.12 * p.kick

func taken_over() -> void:
	super()
	charge = 1.0
	again = 0
	drops_jar()
	Arena.rid(shade)

func on_knuckles() -> bool:
	return false

# --- How the tailor comes ---

# A needle comes up through the floor, goes down again and comes up a step further, as if the roof were cloth. Then the tailor stands up in the seam.
func climb(delta: float) -> void:
	var before: float = ENTERS.over - rising
	rising -= delta
	var here: float = ENTERS.over - maxf(rising, 0)
	var hole := Vector3(position.x, ground, position.z)
	for k in 4:
		if before < ENTERS.pokes[k] and here >= ENTERS.pokes[k]:
			does("pokes", hole + basis * Vector3(-1.5 + k * 0.75, 0, -0.5 + 0.5 * (k % 2)), Vector3.ZERO, k)
	if before < ENTERS.rises and here >= ENTERS.rises:
		does("rises", hole)
	if before < ENTERS.out and here >= ENTERS.out:
		does("bows", hole)
	var u := smoothstep(ENTERS.rises, ENTERS.out, here)
	position.y = ground - DEPTH * size * 1.15 * (1 - u)
	stride += delta
	var greets := smoothstep(ENTERS.out, ENTERS.out + 0.35, here) * (1 - smoothstep(ENTERS.over - 0.35, ENTERS.over, here)) # a bow, with the needle across the chest
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.69, 0), 0.3)
	turn(HIPS, 0, 0, 0, 0.3)
	turn(0, -0.75 * greets, 0, 0, 0.25)
	turn(1, 0.35 * greets, 0, 0.12 * sin(here * 3), 0.3)
	turn(3, -0.3 * greets, 0, -0.1 - 0.5 * greets, 0.25)
	turn(8, 0.15 + 0.6 * greets, 0, 0, 0.25)
	turn(5, 1.1 * greets, 0, 0.1 - 0.5 * greets, 0.25)
	turn(10, 0.15 + 1.1 * greets, 0, 0, 0.25)
	for k in 2:
		turn(2 + k * 2, 0, 0, 0, 0.3)
		turn(7 + k * 2, 0, 0, 0, 0.3)
	if rising <= 0:
		position.y = ground
		spots.fill(Vector3.INF)

# --- What the tailor does ---

func done() -> void:
	super()
	charge = RESTS[chief.phase] * randf_range(0.8, 1.2)
	chief.open = 1.0

func rams() -> bool:
	return act == "stab"

func choose(far: float) -> String:
	var me = arena.player
	if me.tiny.on():
		if far > STOMP.reach:
			return ""
		return "jar" if randf() < 0.4 and not jar else "stomp"
	if curse_in <= 0 and far > 2.5 and far < 16 and not chief.helpless():
		return "curse"
	if far > 3.2 and far < STAB.far + 1 and is_open(me.position):
		return "stab"
	return "tape" if far < TAPE.reach - 1 else ""

func temper(delta: float) -> bool:
	guard = -9.0
	curse_in -= delta * float(not arena.player.tiny.is_small())
	var to: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
	if act == "walk":
		charge -= delta * (1.6 if arena.player.tiny.on() else 1.0)
		if charge > 0 or not sees or arena.over or arena.player.fall.spared():
			return false
		var what := choose(to.length())
		if what == "":
			charge = 0.25
			return false
		begin(what)
		again = chief.phase if what == "stab" else 0
	var before := t
	t += delta
	match act:
		"curse": curses(before, delta)
		"stab": stabs(before, delta)
		"stuck", "reels": is_stuck(delta)
		"tape": whips(before, delta)
		"stomp": stomps(before, delta)
		"jar": catches(before, delta)
		"turn": change(before, delta)
	return true

# The needle goes up, and stitches of light run over the floor: one loop around the player, and later more, where the player could run to.
func curses(before: float, delta: float) -> void:
	face(arena.player.position - position, delta)
	stand_still(delta)
	if now(before, 0.02):
		does("whispers", position)
	if now(before, CURSE.raises):
		var me: Vector3 = arena.player.position
		does("sews", Vector3(me.x, ground, me.z), position)
		var way: Vector3 = arena.player.velocity * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 0.5 else basis.x
		for k in chief.phase: # beside the first loop, never all around: one side stays free
			var at := me + way.rotated(Vector3.UP, [0.0, 1.9][k]) * CURSE.wide * 2.1
			if arena.is_roof(at):
				does("sews", Vector3(at.x, ground, at.z), position)
	if t > CURSE.over:
		curse_in = CURSE.again
		done()

# Far back, along a line that glints on the floor, and then ahead with the whole body. The needle sticks in the floor.
func stabs(before: float, delta: float) -> void:
	if t < STAB.back - 0.25:
		goal = position + ((arena.player.position - position) * Vector3(1, 0, 1)).limit_length(STAB.far)
		face(goal - position, delta * 2.2)
	stand_still(delta, 12)
	if now(before, STAB.back - 0.25):
		from = position
		does("glints", from, goal)
	if t > STAB.back and t < STAB.back + STAB.goes:
		var fast := maxf(from.distance_to(goal) - LONG, 0.0) / STAB.goes
		going = (goal - from).normalized() * fast
		velocity = Vector3(going.x, velocity.y, going.z)
		move_and_slide()
	if now(before, STAB.back + STAB.goes):
		going = Vector3.ZERO
		does("stabs", from, goal)
		if again > 0 and not arena.player.tiny.on():
			again -= 1
			begin("stab", STAB.back - 0.6)
		else:
			begin("stuck")
			chief.open = 1.5

func is_stuck(delta: float) -> void:
	stand_still(delta, 14)
	if t > (STAB.stuck if act == "stuck" else 2.2):
		done()

# The measuring tape, once all around at the height of the knee.
func whips(before: float, delta: float) -> void:
	face(arena.player.position - position, delta)
	stand_still(delta, 10)
	if now(before, 0.05):
		does("winds", position)
	if now(before, TAPE.winds):
		does("whips", position, basis.x)
	if t > TAPE.over:
		done()

# A shoe as long as a car, for a player who is as small as a rat. The floor gets dark under the sole.
func stomps(before: float, delta: float) -> void:
	face(arena.player.position - position, delta * 1.5)
	stand_still(delta, 12)
	if t < STOMP.lifts - 0.3:
		var off: Vector3 = (arena.player.position + arena.player.velocity * Vector3(1, 0, 1) * 0.25 - position) * Vector3(1, 0, 1)
		goal = position + off.normalized() * clampf(off.length(), 0.8, STOMP.reach)
		goal.y = ground
	if now(before, 0.1):
		does("shades", goal, Vector3.ZERO, STOMP.lands - 0.1)
	if is_instance_valid(shade):
		shade.position = goal + Vector3.UP * 0.02
	var up := smoothstep(0, STOMP.lifts, t) * (1 - smoothstep(STOMP.lands - 0.1, STOMP.lands, t))
	var on := body.global_transform.affine_inverse() * goal
	reach(4, on + Vector3(0, 0.06 + 0.5 * up, 0.12), Vector3(0.2, 0.3, -1), 0.6)
	if now(before, STOMP.lands):
		does("stomps", goal)
	if t > STOMP.over:
		done()

# The left hand puts a jar over the player, and lifts the jar up to the face.
func catches(before: float, delta: float) -> void:
	stand_still(delta, 12)
	if t < JAR.comes - 0.25:
		face(arena.player.position - position, delta * 1.5)
		var off: Vector3 = (arena.player.position - position) * Vector3(1, 0, 1)
		goal = position + off.normalized() * clampf(off.length(), 0.9, STOMP.reach)
		goal.y = ground
	if now(before, 0.1):
		does("takes_jar", goal, Vector3.ZERO, JAR.lands - 0.1)
	if is_instance_valid(shade):
		shade.position = goal + Vector3.UP * 0.02
	if now(before, JAR.lands):
		does("jars", goal)
	if t > JAR.lands + 0.4 and not jar or t > JAR.lands + JAR.lifts + JAR.holds + 0.6:
		done()

# --- How the tailor holds the body meanwhile ---

func bearing(seat: Vector3, lean: Vector3, _go: float) -> Array:
	match act:
		"curse":
			var up := smoothstep(0, CURSE.raises, t) * (1 - smoothstep(CURSE.sews + 0.2, CURSE.sews + 0.5, t))
			lean = lean.lerp(Vector3(0.18, -0.25, 0), up)
			if t > CURSE.raises + CURSE.sews: # pulls the thread tight
				lean = lean.lerp(Vector3(-0.5, 0.5, 0), 1 - smoothstep(CURSE.raises + CURSE.sews + 0.1, CURSE.over, t))
		"stab":
			var back := smoothstep(0, STAB.back - 0.1, t)
			lean = Vector3(0.12, -0.9, 0) * back if t < STAB.back else Vector3(-1.05, 0.55, 0)
			seat += Vector3(0, -0.1, 0.12) * back if t < STAB.back else Vector3(0, -0.2, -0.1)
		"stuck": # both hands pull at the needle
			lean = Vector3(-0.95 + sin(t * 21) * 0.05, 0.3, 0)
			seat.y -= 0.18
		"reels":
			lean = Vector3(0.25 * sin(t * 5), 0.4 * sin(t * 3.4), 0.3 * sin(t * 4.1))
		"tape":
			var turned := smoothstep(TAPE.winds, TAPE.winds + TAPE.spins, t)
			lean = Vector3(-0.2, lerpf(-0.8 * smoothstep(0, TAPE.winds, t), 0.9, turned), 0)
		"stomp":
			var up := smoothstep(0, STOMP.lifts, t) * (1 - smoothstep(STOMP.lands - 0.05, STOMP.lands + 0.1, t))
			lean = Vector3(-0.45, 0.1, 0.16 * up)
			seat += Vector3(-0.1 * up, 0.02 * up, 0.06)
		"jar":
			var low := smoothstep(0.2, JAR.comes, t) * (1 - smoothstep(JAR.lands + 0.2, JAR.lands + JAR.lifts, t))
			lean = lean.lerp(Vector3(-1.25, 0.35, 0), low)
			seat.y -= 0.24 * low
	return [seat, lean]

func uses_arm(k: int, chest: Quaternion, into: Transform3D) -> bool:
	var side := k * 2 - 1.0
	var i := 3 + k * 2
	var raise := func(x: float, y: float, z: float, elbow: float, fast: float) -> void:
		bring(i, chest.inverse() * Quaternion.from_euler(Vector3(x, y, z)), fast)
		turn(i + LOWER, elbow, 0, 0, fast)
	match act:
		"curse":
			if k == 0:
				raise.call(0.9, 0.3, -0.5, 1.4, 0.2) # the other hand leads the thread
			elif t < CURSE.raises + CURSE.sews:
				raise.call(2.7 + 0.12 * sin(t * 9), 0, 0.25, 0.3, 0.3)
			else:
				raise.call(0.2, 0, 0.9, 0.2, 0.5)
			return true
		"stab":
			if k == 1:
				if t < STAB.back:
					raise.call(-0.9, 0, 0.5, 1.7, 0.3)
				else:
					raise.call(1.45, 0, 0, 0.0, 0.8)
			else:
				raise.call(1.0 if t < STAB.back else -0.7, 0, -0.4, 0.4, 0.3)
			return true
		"stuck":
			raise.call(1.1 + sin(t * 21) * 0.08, 0, -side * 0.25, 0.4, 0.5)
			return true
		"tape":
			if k == 1:
				return false
			var turned := smoothstep(TAPE.winds, TAPE.winds + TAPE.spins, t)
			raise.call(0.3, lerpf(-1.4, 1.7, turned), -1.3, 0.1, 0.4)
			return true
		"jar":
			if k == 1:
				return false
			if jar:
				reach(i, into * (jar.global_position + Vector3.UP * 1.0 - basis.x * 0.1), Vector3(side, 0.6, 0.3), 0.7)
			else:
				reach(i, into * (goal + Vector3.UP * (0.6 if t > JAR.comes - 0.3 else 2.2)), Vector3(side, 0.2, 0.3), 0.35)
			return true
		"turn":
			var skull := in_body(pieces[1].node).origin
			if t < 1.6: # both hands go to the face
				reach(i, skull + Vector3(side * 0.16, 0.12 + sin(t * 31 + k) * 0.02, -0.24), Vector3(side, 0, 0.2), 0.4)
			else:
				raise.call(-0.5, 0, side * 1.1, 0.4, 0.3)
			return true
	return false

# --- The phases ---

# First half of the porcelain, then all of the porcelain, with the coat and the shears.
func changes(phase: int, fresh: bool) -> void:
	usual_eyes()
	if phase == 2:
		if not fresh and tails:
			var m := MeshInstance3D.new()
			m.mesh = tails.mesh
			arena.gib_body(m, tails.global_transform, tails.mesh.get_aabb(), basis.z * 2 + Vector3.UP * 2, tails.mesh.surface_get_material(0))
		Arena.rid(tails)
		blades.show()
	if fresh:
		Wounds.maims(self, 1, phase, true)
		return
	drops_jar()
	if lives_here():
		chief.open = 1.0
		begin("turn")
		going = Vector3.ZERO
	var steps := create_tween()
	arena.play("glass_bell", middle() + Vector3.UP, 0.84)
	chief.quake(position, 0.8)
	steps.tween_callback(func() -> void:
		Wounds.maims(self, 1, phase, false, 6)
		arena.play("bell_burst", pieces[1].mesh.global_position, 1.34)
		var china = arena.burst(pieces[1].mesh.global_position, Color("cfc8b8"), 40, 0.06)
		china.fastest = 6
		arena.play("pin_hum", pieces[1].mesh.global_position, 0.87)
		chief.dim_lamps(0.5)).set_delay(1.6)

func change(_before: float, delta: float) -> void:
	stand_still(delta, 10)
	if t >= Boss.CHANGES:
		curse_in = minf(curse_in, 1.0)
		done()
		charge = 0.4

func die() -> void:
	if parts or rising > 0 or position.y < ground - 1 or ending >= 0:
		super()
		return
	drops_jar()
	Arena.rid(shade)
	Arena.rid(tape)
	bow_out()
	Wounds.maims(self, 1, 3, false, 7)
	arena.play("pin_hum", position)
	chief.quake(position, 1.2)
	arena.enemy_died(self)

# Every seam gives, one after the other: the tailor kneels, and falls apart into all the people the tailor is sewn from.
func last_steps(before: float, delta: float) -> void:
	kneeling = smoothstep(0, 0.5, ending)
	stand_still(delta)
	for k in 5:
		var when := 0.5 + k * 0.3
		if before < when and ending >= when:
			arena.play("red_cord", pieces[k].mesh.global_position, 0.85 + k * 0.08)
			arena.spray(pieces[k].mesh.global_position, Vector3.UP + random_direction(), 3.0)
	if ending > 2.1:
		falls_down(-basis.z * 2)
		for i in [3, 5, 2]:
			if not pieces[i].has("gone"):
				lose(i)

func _exit_tree() -> void:
	Arena.rid(shade)
	Arena.rid(tape)
	Arena.rid(shop)
	if jar and is_instance_valid(arena.player) and arena.player.holds.on.get("fist") == self:
		arena.player.holds.end("fist")
	Arena.rid(jar)

# --- The loop ---

# Stitches of light, one after another: from the tailor to the player, and around the place where the player stood. Then the loop pulls tight.
class Loop extends Node3D:
	const AROUND := 26
	const TOWARDS := 16
	const TIGHT := 0.22 # seconds
	var arena: Node3D
	var by: Node3D
	var wide := 1.5
	var from := Vector3.ZERO
	var t := 0.0
	var pulled := false
	var seam := MultiMeshInstance3D.new()

	func _ready() -> void:
		add_to_group("loops")
		seam.multimesh = Arena.many_of(Arena.box_mesh(Vector3(0.05, 0.035, 0.3)), AROUND + TOWARDS, "", 0)
		seam.material_override = Arena.glow(Color("ff5a30"), 3.2)
		seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(seam)
		var glow := Arena.lamp_of(Color("ff5030"), 3.4, 0.0, Vector3.UP * 0.5)
		glow.add_to_group("bare")
		glow.name = "glow"
		add_child(glow)
		lay(1.0)

	# tight: 1 as sewn, 0 pulled together to nothing.
	func lay(tight: float) -> void:
		var off := (from - position) * Vector3(1, 0, 1)
		var start := atan2(off.x, off.z)
		for i in TOWARDS:
			var u := (i + 0.5) / TOWARDS
			var at := off.lerp(off.normalized() * wide * tight, u) + off.cross(Vector3.UP).normalized() * sin(u * 9) * 0.25 * (1 - u)
			seam.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, start + 0.5 * (-1.0 if i % 2 else 1.0)), at + Vector3.UP * 0.03))
		for i in AROUND:
			var a := start + i * TAU / AROUND
			seam.multimesh.set_instance_transform(TOWARDS + i, Transform3D(Basis(Vector3.UP, a + PI / 2 + 0.45 * (-1.0 if i % 2 else 1.0)), Vector3(sin(a), 0, cos(a)) * wide * tight + Vector3.UP * 0.03))

	func _physics_process(delta: float) -> void:
		var before := t
		t += delta
		var sews: float = CURSE.sews
		var all := AROUND + TOWARDS
		var done := clampi(int(all * t / (sews - 0.25)), 0, all)
		if done != seam.multimesh.visible_instance_count:
			seam.multimesh.visible_instance_count = done
			if done > 0 and (done >= TOWARDS or done % 2 == 0):
				var tip := seam.multimesh.get_instance_transform(done - 1).origin
				var near := float(done) / all
				arena.play("lockstitch", to_global(tip), 0.79 + 0.62 * near, -5 + 7 * near)
		(get_node("glow") as OmniLight3D).light_energy = 1.6 * t / sews
		if t < sews:
			return
		lay(1 - smoothstep(0, TIGHT, t - sews))
		if before < sews:
			arena.play("stitch_taut", position)
		if not pulled and t > sews + TIGHT * 0.4:
			pulled = true
			var me = arena.player
			var off: Vector3 = (me.position - position) * Vector3(1, 0, 1)
			if off.length() < wide and absf(me.position.y - position.y) < 0.9 and me.dodged > me.DODGE.safe and not me.fall.spared() and is_instance_valid(by) and by.health > 0:
				me.tiny.begins(by, CURSE.lasts)
		if t > sews + TIGHT + 0.05:
			queue_free()

# --- The tape ---

# Once around the tailor, at the height of the knee, with the end a little behind.
class Tape extends Node3D:
	var arena: Node3D
	var by: Node3D
	var start := 0.0
	var t := 0.0
	var met := false

	func _ready() -> void:
		for k in 14:
			var part := Arena.mesh_box(Vector3(0.52, 0.09, 0.015), Arena.matte(Color("b8a23c") if k % 2 else Color("a08826")))
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(part)
		turns(0.0)

	func turns(u: float) -> void:
		for k in get_child_count():
			var far := 0.5 + k * 0.5
			var a := start + TAU * 1.05 * u - 0.05 * k * sin(PI * minf(u, 1)) # the end comes after
			var high: float = lerpf(1.6, 0.5, minf(k / 5.0, 1)) + 0.04 * sin(k * 1.3 + u * 20)
			(get_child(k) as Node3D).transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, -0.35 if k < 5 else 0.0), Vector3(cos(a) * far, high, -sin(a) * far))

	func _physics_process(delta: float) -> void:
		var was := t / float(TAPE.spins)
		t += delta
		var u := t / float(TAPE.spins)
		turns(u)
		if u > 1.0:
			queue_free()
			return
		var me = arena.player
		var off: Vector3 = (me.position - position) * Vector3(1, 0, 1)
		var a := fposmod(atan2(-off.z, off.x) - start, TAU) / (TAU * 1.05)
		var feet: float = me.position.y - position.y
		if met or a < was or a > u or off.length() > TAPE.reach or feet > TAPE.high - 0.25 or me.tiny.is_small() or arena.ray(position + Vector3.UP * 0.6, me.position + Vector3.UP * 0.6, Arena.WORLD):
			return
		met = true
		if is_instance_valid(by) and by.chief.strikes(TAPE.hurts, position, off.normalized() * 4 + Vector3.UP.cross(off.normalized()) * 6 + Vector3.UP * 2.5):
			arena.play("tape_whip", null, 0.78)

# --- The jar ---

static func glass() -> Material:
	return Arena.Dressing.new({}, 0).glass("a8d8c0", 0.22)

func takes_jar(at: Vector3) -> void:
	drops_jar()
	jar = Node3D.new()
	for side: Array in [[Vector3(0.62, 0.72, 0.02), Vector3(0, 0.36, 0.3)], [Vector3(0.62, 0.72, 0.02), Vector3(0, 0.36, -0.3)], [Vector3(0.02, 0.72, 0.62), Vector3(0.3, 0.36, 0)], [Vector3(0.02, 0.72, 0.62), Vector3(-0.3, 0.36, 0)], [Vector3(0.62, 0.02, 0.62), Vector3(0, 0.73, 0)]]:
		jar.add_child(Arena.mesh_box(side[0], glass(), side[1]))
	Arena.shadeless(jar)
	jar.position = pieces[8].mesh.global_position
	jar.set_meta("goal", at)
	arena.game.add_child(jar)
	cracks = 0
	t_jar = 0.0

var t_jar := 0.0 # seconds since the jar came out
var caught := false # the player at this machine sits in the jar

# Down over the player, up to the face, and shaken there.
func in_the_jar(delta: float) -> void:
	t_jar += delta
	var down: float = JAR.lands - 0.1
	var to: Vector3 = jar.get_meta("goal")
	if t_jar < down:
		jar.position = pieces[8].mesh.global_position.lerp(to, smoothstep(down - 0.35, down, t_jar))
	elif t_jar > down + 0.35: # the hand is flat over the open side now
		var up := smoothstep(down + 0.35, down + JAR.lifts, t_jar)
		var shakes := float(caught) * (0.05 * sin(t_jar * 27) if fmod(t_jar, 1.1) < 0.45 else 0.0)
		jar.position = to.lerp(pieces[1].mesh.global_position - basis.z * 1.05 + Vector3.DOWN * 0.45, up) + Vector3(shakes, shakes * 0.6, 0)
	if not caught:
		return
	var me = arena.player
	if not me.holds.has("fist") or me.down or arena.over or not me.tiny.is_small():
		drops_jar()
		return
	me.dragged = ((jar.global_position + Vector3.UP * 0.03 - me.position) * 14).limit_length(9)
	if me.dragged.length() < 0.05:
		me.dragged = Vector3.UP * 0.05
	var ammo: int = me.weapon().ammo
	if ammo < ammo_was: # every shot goes through the glass
		breaks_glass()
	ammo_was = ammo
	if jar and int(t_jar / 1.1) != int((t_jar - delta) / 1.1) and t_jar > down + JAR.lifts:
		me.hurt(JAR.hurts, jar.global_position + Vector3.UP)
		me.rattle(1.3)
		arena.play("glass_bell", null, 1.12, -5)
	if t_jar > down + JAR.lifts + JAR.holds:
		drops_jar()

func breaks_glass() -> void:
	cracks += 1
	for k in 4:
		var line := Arena.mesh_box(Vector3(0.006, randf_range(0.1, 0.4), 0.006), Arena.glow(Color("dff4ea"), 1.2), Vector3(randf_range(-0.28, 0.28), randf_range(0.1, 0.6), -0.312))
		line.rotation.z = randf() * TAU
		jar.add_child(line)
	arena.play("glass_flaw", null, 0.81 + 0.09 * cracks)
	if cracks >= JAR.cracks:
		drops_jar(true)

func hit() -> bool: # V, against the glass (holds.gd)
	if caught:
		breaks_glass()
	return caught

func let_go() -> void:
	caught = false

# in_face: the player has broken the jar, right before the tailor's eyes.
func drops_jar(in_face := false) -> void:
	if caught:
		caught = false
		arena.player.holds.end("fist")
	if not is_instance_valid(jar):
		jar = null
		return
	var at := jar.global_position + Vector3.UP * 0.35
	arena.only_here(func() -> void:
		for k in 3:
			var bits = arena.burst(at, Color("b8dccb"), 26, [0.05, 0.08, 0.03][k])
			bits.fastest = 6
			bits.gravity = -9)
	arena.play("bell_burst", at)
	jar.queue_free()
	jar = null
	if in_face and health > 0:
		hurt(int(max_health * 0.02))
		if lives_here():
			reels()

func reels() -> void:
	if act == "turn" or ending >= 0:
		return
	begin("reels")
	chief.open = 1.6
	arena.play("pin_hum", pieces[1].mesh.global_position, 1.19)
	trunk.speed.x += 5

# --- The spool and the thread ---

# Shots at the spool, through worm.gd. Only the thread of the player who shoots tears.
func shot(_what: Object, at: Vector3, damage: float, _dir: Vector3) -> void:
	var me = arena.player
	arena.burst(at, Color("ff7a40"), 8, 0.03)
	arena.play("stitch_taut", at, 0.78, -4)
	if not me.tiny.on() or me.tiny.by != self:
		wound(HIPS, Vector3.ZERO, int(damage))
		hurt(int(damage))
		return
	if Engine.get_physics_frames() != worn_at: # a shotgun is one hit
		worn_at = Engine.get_physics_frames()
		spool_worn += clampf(damage / 9.0, 0.6, 3.0)
	arena.hud.hit_marker(true)
	if spool_worn >= SPOOL:
		tears_thread()

func tears_thread() -> void:
	spool_worn = 0.0
	arena.play("red_cord", spool.global_position)
	arena.burst(spool.global_position, Color("ff5a30"), 40, 0.05)
	drops_jar()
	arena.player.tiny.ends()
	if lives_here():
		reels()
	curse_in = CURSE.again

# From the tiny player's back up to the spool, with a little slack.
func _process(_delta: float) -> void:
	if not thread.visible:
		return
	var a: Vector3 = arena.player.position + Vector3.UP * 0.1 + arena.player.basis.z.normalized() * 0.05
	var b := spool.global_position
	var last := a
	for i in 12:
		var u := (i + 1) / 12.0
		var at := a.lerp(b, u) + Vector3.DOWN * 0.35 * sin(PI * u) * minf(a.distance_to(b) / 4, 1) + Vector3(0.02, 0, 0.02) * sin(u * 14 + Time.get_ticks_msec() * 0.006)
		at.y = maxf(at.y, ground + 0.02)
		thread.multimesh.set_instance_transform(i, Transform3D(Basis.looking_at((at - last).normalized(), Vector3.UP if absf((at - last).normalized().y) < 0.98 else Vector3.RIGHT).scaled_local(Vector3(0.15 + u, 0.15 + u, at.distance_to(last))), (at + last) / 2))
		last = at

# --- The shop: what lies about on the floor, and is a town for a tiny player ---

# From the tailor's number, so every machine lays out the same shop.
func unpacks() -> void:
	shop = Node3D.new()
	shop.position = Vector3.UP * ground
	arena.game.add_child(shop)
	var rng := Arena.seeded(tag)
	var free: Array = arena.map.keys().filter(func(c: Vector2i) -> bool:
		return not arena.Floors.kept_clear(c, arena.wave) and [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].all(func(by: Vector2i) -> bool: return arena.map.get(c + by, " ") == ".") and arena.cell_center(c.x, c.y).distance_to(arena.city.middle * Vector3(1, 0, 1)) < 20)
	free.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hash([tag, a]) < hash([tag, b]))
	var used: Array[Vector3] = []
	for what: String in ["table", "pistol", "pistol", "table", "spools", "table", "books", "spools", "table"]:
		for c: Vector2i in free:
			var at: Vector3 = arena.cell_center(c.x, c.y)
			if used.all(func(u: Vector3) -> bool: return u.distance_to(at) > 3.0):
				used.append(at)
				var root := Node3D.new()
				root.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at)
				shop.add_child(root)
				call("puts_" + what, root, rng)
				break

# Boxes that only a tiny player bumps into. [colour, size, middle, turn]
func lays(root: Node3D, all: Array) -> StaticBody3D:
	var solid := StaticBody3D.new()
	solid.collision_layer = Tiny.LAYER
	solid.collision_mask = 0
	root.add_child(solid)
	for b: Array in all:
		var m := Arena.mesh_box(b[1], Arena.matte(Color(b[0])), b[2])
		m.rotation = b[3] if b.size() > 3 else Vector3.ZERO
		root.add_child(m)
		var s := Arena.box_shape(b[1], b[2])
		s.rotation = m.rotation
		solid.add_child(s)
	return solid

# A stool for cutting cloth, as high as a hall. A ruler leans against the edge: a ramp.
func puts_table(root: Node3D, rng: RandomNumberGenerator) -> void:
	var all := [["5a4028", Vector3(1.05, 0.05, 0.75), Vector3(0, 0.43, 0)], ["b8a23c", Vector3(0.09, 0.012, 1.15), Vector3(0.25, 0.23, 0.86), Vector3(0.4, 0, 0)]]
	for x: float in [-0.46, 0.46]:
		for z: float in [-0.31, 0.31]:
			all.append(["46301d", Vector3(0.06, 0.41, 0.06), Vector3(x, 0.205, z)])
	all.append([["6e2626", "3f4a68", "55552f"][rng.randi() % 3], Vector3(0.5, 0.02, 0.4), Vector3(-0.2, 0.465, 0.02), Vector3(0, 0.3, 0)]) # cloth
	tables.append({node = root, body = lays(root, all), at = root.position})

func puts_spools(root: Node3D, rng: RandomNumberGenerator) -> void:
	var all := []
	for k in 3:
		var at := Vector3(rng.randf_range(-0.4, 0.4), 0, -0.45 + k * 0.45)
		var color: String = ["27402f", "2b3358", "c8b98a", "8a8f96"][rng.randi() % 4]
		all.append([color, Vector3(0.15, 0.24, 0.15), at + Vector3.UP * 0.15, Vector3(0, rng.randf(), 0)])
		for y: float in [0.02, 0.28]:
			all.append(["4c3a26", Vector3(0.2, 0.035, 0.2), at + Vector3.UP * y, Vector3(0, rng.randf(), 0)])
	all.append(["b9ad8c", Vector3(0.16, 0.03, 0.16), Vector3(0.5, 0.015, 0.1), Vector3(0, 0.4, 0)]) # a button
	lays(root, all)

func puts_books(root: Node3D, rng: RandomNumberGenerator) -> void:
	var all := []
	for k in 5:
		all.append([["4a1014", "2b3358", "3b2a1a", "27402f", "5a4028"][k], Vector3(0.34, 0.06, 0.24), Vector3(0.05 * k, 0.03 + 0.062 * k, 0.03 * sin(k * 2.0)), Vector3(0, rng.randf_range(-0.3, 0.3), 0)])
	lays(root, all)

# An ordinary pistol on two books. For a tiny player a cannon.
func puts_pistol(root: Node3D, _rng: RandomNumberGenerator) -> void:
	lays(root, [["3b2a1a", Vector3(0.4, 0.05, 0.3), Vector3(0, 0.025, 0)], ["4a1014", Vector3(0.3, 0.05, 0.24), Vector3(0, 0.075, 0), Vector3(0, 0.3, 0)]])
	var gun: Node3D = Arena.Guns.model("revolver")
	gun.scale = Vector3.ONE * 0.8
	var turns := Node3D.new()
	turns.position = Vector3(0, 0.21, 0)
	turns.add_child(gun)
	for hand: String in ["left", "right"]:
		if gun.has_node(hand):
			gun.get_node(hand).hide()
	root.add_child(turns)
	pistols.append({node = turns, gun = gun, at = root.position + Vector3.UP * ground, left = ROUNDS, kick = 0.0})

# The pistol a tiny player can get at, or nothing.
func pistol_near(from_at: Vector3) -> Dictionary:
	for p in pistols:
		if p.left > 0 and is_instance_valid(p.node) and p.at.distance_to(from_at) < 0.75:
			return p
	return {}

# F: the pistol goes off where the player looks.
func fires(p: Dictionary) -> void:
	var me = arena.player
	p.left -= 1
	p.kick = 1.0
	var eye: Vector3 = me.camera.global_position
	var way: Vector3 = me.aim_way()
	var muzzle: Vector3 = p.node.global_position - p.node.global_basis.z.normalized() * 0.32 + Vector3.UP * 0.03
	var hit: Dictionary = arena.ray(eye + way * 0.5, eye + way * 60, Arena.WORLD | Arena.ENEMY)
	var end: Vector3 = hit.position if hit else eye + way * 60
	arena.tracer(muzzle, end, Color("ffd890"), 0.05, 0.12)
	arena.play("floor_cannon")
	me.rattle(2.0)
	me.velocity += -way * Vector3(1, 0, 1) * 1.6 + Vector3.UP * 1.0
	var fire = arena.burst(muzzle, Color("ffb050"), 40, 0.05)
	fire.direction = way
	fire.spread = 18
	fire.fastest = 9
	var flash := Arena.lamp_of(Color("ffc070"), 6.0, 4.0, muzzle)
	flash.add_to_group("bare")
	arena.game.add_child(flash)
	flash.create_tween().tween_property(flash, "light_energy", 0.0, 0.18).finished.connect(flash.queue_free)
	if not hit:
		return
	var who: Variant = hit.collider.get_meta("zombie") if hit.collider.has_meta("zombie") else hit.collider
	if hit.collider == spool_body:
		tears_thread()
	elif who == self:
		arena.spray(end, -way, 4.0)
		chief.sure = true
		hurt(int(max_health * SHOT))
		chief.sure = false
		trunk.speed.x += 6
	elif who is Arena.Enemy:
		arena.spray(end, way, 3.0)
		who.hurt(900)
		arena.hurl(who, way + Vector3.UP * 0.3, 12)
	else:
		arena.holes.bullet(end + way * 0.05, 14, way)

# --- What every player sees and feels of the tailor ---

func shows_shade(at: Vector3, takes: float) -> void:
	Arena.rid(shade)
	shade = Arena.shown(Arena.box_mesh(Vector3(1, 0.02, 1)), arena.pit)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.position = at + Vector3.UP * 0.02
	shade.scale = Vector3(0.3, 1, 0.3)
	arena.game.add_child(shade)
	var grows := shade.create_tween()
	grows.tween_property(shade, "scale", Vector3(1.0, 1, 1.5), takes)
	grows.tween_callback(shade.queue_free)
	shade.rotation.y = rotation.y

# A table over a tiny player takes the blow, once. Returns whether there was one.
func table_takes(at: Vector3) -> bool:
	for table in tables:
		if is_instance_valid(table.node) and table.node.global_position.distance_to(at) < 0.75:
			var root: Node3D = table.node
			for m: Node in root.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D).slice(0, 8):
				arena.gib_body(m.duplicate(), m.global_transform, m.get_aabb(), Vector3(randfn(0, 2.5), randf_range(1, 4), randfn(0, 2.5)), m.material_override)
			root.queue_free()
			table.node = null
			arena.play("table_roof", at)
			return true
	return false

func deed(what: String, at: Vector3, to: Vector3, much: float) -> void:
	var me = arena.player
	var off: Vector3 = (me.position - at) * Vector3(1, 0, 1)
	match what:
		"pokes": # the point of the needle, straight up through the floor and down again
			arena.play("pin_tip", at)
			Wreck.cracks(arena, at + Vector3.UP * 0.01, 0.9, 5)
			chief.quake(at, 0.35 + 0.1 * much)
			var steel := Bodies.prop("needle", Giants.needle())
			steel.scale = Vector3(2.4, 1.5, 2.4) * size # as thick as an arm, or nobody would see what comes up there
			steel.rotation.x = PI
			steel.position = at + Vector3.DOWN * 5.2
			var red := Arena.mesh_box(Vector3(0.012, 1.1, 0.012), Arena.glow(Color("ff3a20"), 2.4), Vector3(0.03, -0.6, 0.0)) # the thread comes along
			steel.add_child(red)
			arena.game.add_child(steel)
			var sparks = arena.burst(at + Vector3.UP * 0.1, Color("ffb050"), 22, 0.04)
			sparks.direction = Vector3.UP
			sparks.fastest = 7
			var goes := steel.create_tween()
			goes.tween_property(steel, "position:y", at.y - 1.2, 0.1)
			goes.tween_interval(0.3)
			goes.tween_property(steel, "position:y", at.y - 5.6, 0.18)
			goes.tween_callback(steel.queue_free)
		"ring":
			puff(at, 2.0)
			chief.ring(at, much)
		"rises":
			Wreck.pit(arena, at, 1.9)
			Wreck.dust(arena, at + Vector3.UP * 0.3, 1.8)
			arena.play("hem_rip", at)
			chief.quake(at, 1.4)
			chief.dim_lamps(0.8)
		"bows":
			arena.play("pin_hum", position + Vector3.UP * 3, 1.05)
			arena.hud.announce(Boss.NAMES[kind], true)
		"whispers":
			arena.play("spool_turn", at + Vector3.UP * 3)
			chief.dim_lamps(0.35)
		"sews":
			var loop := Loop.new()
			loop.arena = arena
			loop.by = self
			loop.wide = CURSE.wide
			loop.from = to
			loop.position = at + Vector3.UP * 0.01
			arena.game.add_child(loop)
		"glints": # a line on the floor, as wide as the needle strikes
			arena.play("needle_flight", at + Vector3.UP * 2)
			var line := Arena.mesh_box(Vector3(0.5, 0.02, 1), arena.pit)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arena.game.add_child(line)
			arena.stretch(line, Vector3(at.x, ground + 0.03, at.z), Vector3(to.x, ground + 0.03, to.z))
			line.create_tween().tween_callback(line.queue_free).set_delay(0.25 + STAB.goes + 0.1)
		"stabs":
			arena.play("needle_stone", to)
			Wreck.cracks(arena, Vector3(to.x, ground + 0.01, to.z), 1.6, 7)
			Wreck.dust(arena, to, 0.8)
			chief.quake(to, 1.0)
			var u := clampf((me.position - at).dot((to - at).normalized()) / maxf(at.distance_to(to), 0.1), 0, 1.08)
			if ((me.position - at.lerp(to, u)) * Vector3(1, 0, 1)).length() < STAB.wide and absf(me.position.y - ground) < 2:
				chief.strikes(STAB.hurts, at, (to - at).normalized() * 6 + Vector3.UP * 2.5, true)
		"winds":
			arena.play("tape_out", at)
		"whips":
			arena.play("tape_whip", at)
			Arena.rid(tape)
			tape = Tape.new()
			tape.arena = arena
			tape.by = self
			tape.start = atan2(-to.z, to.x)
			tape.position = Vector3(at.x, ground, at.z)
			arena.game.add_child(tape)
		"shades":
			shows_shade(at, much)
			arena.play("sole_flex", at + Vector3.UP * 3)
		"stomps":
			Arena.rid(shade)
			arena.play("sole_clap", at)
			Wreck.dust(arena, at, 0.7)
			Wreck.cracks(arena, at + Vector3.UP * 0.01, 0.9, 6)
			chief.quake(at, 1.1)
			if me.tiny.is_small() and off.length() < 3:
				me.body.speed.y -= 2
				if off.length() < STOMP.wide and not table_takes(me.position):
					chief.strikes(STOMP.hurts, at, off.normalized() * 3 + Vector3.UP * 2)
				elif me.is_on_floor(): # the floor jumps
					me.velocity += Vector3.UP * 2.2 + off.normalized() * 1.4
			elif not me.tiny.is_small() and off.length() < 1.0:
				chief.strikes(STOMP.hurts, at, off.normalized() * 5 + Vector3.UP * 2)
		"takes_jar":
			shows_shade(at, much)
			takes_jar(at)
			arena.play("glass_bell", at + Vector3.UP * 2)
		"jars":
			Arena.rid(shade)
			arena.play("glass_seal", at)
			if not jar:
				return
			if me.tiny.is_small() and off.length() < JAR.wide + 0.1 and me.dodged > me.DODGE.safe and not me.down:
				if table_takes(me.position):
					drops_jar()
				elif me.holds.take("fist", self):
					caught = true
					ammo_was = me.weapon().ammo
					arena.play("glass_bell", null, 0.78, -4)
		_:
			super(what, at, to, much)
