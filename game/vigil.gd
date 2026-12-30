extends Node
# The fight on a floor the player has come back to in the dark. The fight has the player, and the dead the player left lying there (memory.gd), and nobody else ever
# comes. One Vigil, on that floor and as arena.vigil, knows from the start which of the dead will get up again, so nothing can think the fight is over
# while a body still lies there. arena.memory.stir(site) starts the fight.
#
# First nothing. Then one pair of eyes, far away, and nothing else. Whenever the floor has been dark for a while and the lamp catches, or
# lightning strikes, a body lies nearer than before. Then the dead wake in twos and threes, the furthest first. Every zombie's eyes come on
# at least WARNS before the zombie stands up, the head turns after the player and the hands claw at the floor, and until the zombie stands the player can shoot the head
# off, and the zombie stays down for good. Noise wakes the next zombies sooner. And one body isn't where the player left the body: there's a trail
# of blood to a coffin the player turned down, which is nailed shut, and something knocks in the coffin.

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const ALONE := 3.0 # seconds with only that one pair of eyes
const WARNS := 2.7 # at least so long from a zombie's eyes coming on to the zombie standing
const RUNS := 1.0 # and longer for a runner, who's on you in a second
const CLOSE := 5.0 # metres. Nearer than that you get another second
const RESTS := 4.4 # between one lot and the next
const AT_ONCE := 6 # so many zombies standing, and the rest wait
const HEARS := 0.5 # so much sooner with every shot
const STEALS := Vector2(4.5, 17.0) # how far from the player a body may be to come nearer in the dark, and never nearer than the first
const POUNDS := [0.0, 0.85, 1.5, 1.95, 2.25, 2.5, 2.7] # blows against the lid
const BURSTS := 2.95
const HEARD := 9.0 # metres from the coffin when the zombie inside starts: also if the player goes straight to the steps
const STRIKES := Vector2(6.0, 10.0) # seconds between two flashes of lightning, out in the open

var arena: Node3D
var site: Node
var after := 2.5 # seconds of nothing
var fell := false # the player fell to this floor (last.gd): the first body lies right before the player, and the next bodies are between the player and the stairs
var begun := false
var over := false
var asleep: Array = [] # the furthest first
var awake: Array[Dictionary] = [] # zombies with glowing eyes: {e, t: until the zombie gets up, claws, head: whether there was a head, blinks}
var moved := {} # who has come nearer, and how often
var boxed: Enemy # and who's in the coffin
var coffin: Node3D
var pounds := -1.0 # how long the zombie in the coffin has been pounding
var knocks := 5.0
var next := 0.0 # until the next lot
var lots := 0
var strikes := 5.0
var shooting := false

func _init(from: Node3D, there: Node, wait: float, hurt := false) -> void:
	fell = hurt
	arena = from
	site = there
	after = wait
	name = "vigil"

func busy() -> bool:
	return not over

# How many still lie there.
func left() -> int:
	if over:
		return 0
	return (site.dead.filter(sleeps).size() if not begun else asleep.size()) + awake.size() + int(boxed != null)

static func sleeps(e: Variant) -> bool:
	return is_instance_valid(e) and not e.is_queued_for_deletion() and e.can_rise()

func _physics_process(delta: float) -> void:
	if over or arena.over or arena.level != site.root:
		return
	if not begun:
		after -= delta
		if after > 0 or not site.done:
			return
		begin()
	if not arena.shell or arena.shell.covered.is_empty():
		strikes -= delta
		if strikes <= 0:
			strikes = randf_range(STRIKES.x, STRIKES.y)
			steal(2)
			arena.city.lightning()
	listen()
	asleep = asleep.filter(sleeps) # some have been blown to pieces
	for a in awake.duplicate():
		stir(a, delta)
	for e: Enemy in asleep:
		if e.position.distance_to(arena.player.position) < 2.0 and awake.size() < 3: # the player nearly stepped on the body
			wakes(e)
			break
	next -= delta
	var up: int = arena.alive
	if asleep and (next <= 0 or lots > 1 and up == 0 and awake.is_empty() and next > 0.9):
		if up + awake.size() >= AT_ONCE:
			next = 1.0
		elif next > 0:
			next = 0.9 # the dead don't let the player wait
		else:
			lots += 1
			next = RESTS
			for i in mini(1 + lots / 2 + int(lots > 2), AT_ONCE - up):
				if asleep:
					wakes(asleep.pop_front(), i * 0.35)
	if boxed:
		pound(delta)
	if not asleep and not awake and not boxed:
		over = true
		arena.timer = 0.0 # if no zombie is standing either, the fight is over

func begin() -> void:
	begun = true
	var me: Vector3 = arena.player.position
	asleep = site.dead.filter(func(e: Variant) -> bool: return sleeps(e) and e != boxed)
	asleep.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.position.distance_squared_to(me) > b.position.distance_squared_to(me))
	if boxed and not (is_instance_valid(boxed) and is_instance_valid(coffin)):
		boxed = null
	if fell:
		var steps: Vector3 = arena.stairs_foot()
		var off := func(e: Enemy) -> float: return e.position.distance_to(Geometry3D.get_closest_point_to_segment(e.position, me, steps))
		asleep.sort_custom(func(a: Enemy, b: Enemy) -> bool: return off.call(a) < off.call(b))
		first_face()
		next = ALONE
	for i in asleep.size() if not fell else 0: # the first is a body the player can see from here
		var e: Enemy = asleep[i]
		if not e.pieces[1].has("gone") and e.position.distance_to(me) > CLOSE and in_sight(e):
			asleep.push_front(asleep.pop_at(i))
			break
	if asleep and not fell:
		wakes(asleep.pop_front(), 1.2)
		next = ALONE + 1.0
	for lamp in arena.get_tree().get_nodes_in_group("last_lamps"):
		lamp.catches.connect(steal)

# The player comes to, lying face up, and a body lies right before the player's boots, looking at the player. If there was no body, there is now: the player had
# eyes shut.
func first_face() -> void:
	var p: Node3D = arena.player
	var ahead := -p.basis.z
	var whole: Array = asleep.filter(func(e: Enemy) -> bool: return not e.pieces[1].has("gone") and not e.parts[0].freeze)
	var there: Array = whole.filter(func(e: Enemy) -> bool:
		var to: Vector3 = (e.parts[0].position - p.position) * Vector3(1, 0, 1)
		return to.length() > 2.4 and to.length() < 6.5 and to.normalized().dot(ahead) > 0.8 and arena.ray(p.position + Vector3.UP * 0.5, e.parts[0].position + Vector3.UP * 0.3, Arena.WORLD).is_empty())
	var first: Enemy = there[0] if there else null
	for e: Enemy in whole if not first else []:
		for to: Vector3 in [ahead * 3.6 + ahead.cross(Vector3.UP) * 0.8, ahead * 3.6 - ahead.cross(Vector3.UP) * 0.8, ahead.rotated(Vector3.UP, 0.6) * 3.2, ahead.rotated(Vector3.UP, -0.6) * 3.2, ahead * 2.4, ahead.rotated(Vector3.UP, 0.9) * 2.2, ahead.rotated(Vector3.UP, -0.9) * 2.2]:
			var at: Vector3 = p.position + to
			if arena.map.get(arena.cell_of(at), " ") in ".S" and not arena.grid.is_point_solid(arena.cell_of(at)) and arena.ray(p.position + Vector3.UP * 0.4, at + Vector3.UP * 0.4 + to.normalized() * 0.5, Arena.WORLD).is_empty():
				first = e
				hauled(e, Vector3(at.x, e.parts[0].position.y, at.z), -to.normalized())
				break
		if first:
			break
	if first or asleep:
		wakes(first if first else asleep[0], 0.15)

# A body lies there now, with the head pointing that way.
func hauled(e: Enemy, to: Vector3, way: Vector3) -> void:
	var torso: Vector3 = e.parts[0].position
	var head: Vector3 = (e.pieces[0].node.global_basis.y * Vector3(1, 0, 1)).normalized()
	var turn := Transform3D(Basis(Vector3.UP, head.signed_angle_to(way, Vector3.UP) * 0.85 if head else 0.0), to) * Transform3D(Basis(), -torso)
	for b: RigidBody3D in e.parts:
		b.global_transform = turn * b.global_transform
		b.reset_physics_interpolation()
		b.linear_velocity = way * 0.6
		b.angular_velocity = Vector3.ZERO
		b.sleeping = false

func in_sight(e: Enemy) -> bool:
	var eyes: Vector3 = arena.player.camera.global_position
	return -arena.player.camera.global_basis.z.dot((e.parts[0].position - eyes).normalized()) > 0.6 and arena.ray(eyes, e.parts[0].position + Vector3.UP * 0.3, Arena.WORLD).is_empty()

func wakes(e: Enemy, more := 0.0) -> void:
	asleep.erase(e)
	awake.append({e = e, t = WARNS + more + randf_range(0, 0.5) + RUNS * float(e.kind == "runner") + float(e.position.distance_to(arena.player.position) < CLOSE), claws = randf_range(0.6, 1.2), head = not e.pieces[1].has("gone"), blinks = more + 0.55})

# The zombie's eyes are on. The eyes blink once, and then the eyes stay on the player.
func stir(a: Dictionary, delta: float) -> void:
	var e: Variant = a.e
	if not sleeps(e):
		awake.erase(a)
		return
	if a.head and e.pieces[1].has("gone"): # you were quicker
		awake.erase(a)
		e.raised = true # nobody gets this one up any more
		put_out(e)
		arena.earn(10)
		arena.play("rest_easy")
		return
	var was: float = a.blinks
	a.blinks -= delta
	var first: bool = was > 0.5 and a.blinks <= 0.5
	if first:
		arena.play("eyes_open", e.position, e.throat)
	if first or was > 0 and a.blinks <= 0:
		e.glare(Color("4dff72"), 1.3)
	elif was > 0.36 and a.blinks <= 0.36:
		put_out(e)
	a.t -= delta
	var skull: RigidBody3D = e.pieces[1].get("part")
	if a.blinks < 0.5 and skull and not skull.freeze:
		var face := -skull.global_basis.z
		var to: Vector3 = (arena.player.camera.global_position - skull.global_position).normalized()
		skull.sleeping = false
		skull.angular_velocity = skull.angular_velocity.lerp(face.cross(to).limit_length(1) * 5, 1 - exp(-delta * 9))
	a.claws -= delta
	if a.claws <= 0: # harder and harder
		a.claws = lerpf(0.16, 0.6, clampf(a.t / WARNS, 0, 1)) * randf_range(0.7, 1.4)
		var limb: Variant = e.pieces[[8, 10, 3, 5, 7, 9].pick_random()].get("part")
		if limb and not limb.freeze:
			limb.sleeping = false
			limb.linear_velocity += Vector3(randfn(0, 1.2), randf_range(1.2, 2.6), randfn(0, 1.2))
			limb.angular_velocity += Vector3(randfn(0, 5), randfn(0, 5), randfn(0, 5))
			if randf() < 0.5:
				arena.play("floor_claw", limb.global_position, randf_range(0.84, 1.17))
	if a.t <= 0:
		awake.erase(a)
		arena.play("dead_air", e.position + Vector3.UP * 0.4, e.throat)
		e.rise_again()

static func put_out(e: Enemy) -> void:
	for eye in e.eyes:
		eye.material_override = Arena.matte(Color("15100c"))

# The dead hear every shot.
func listen() -> void:
	var now: bool = arena.player.flash_time > 0.02
	if now and not shooting:
		noise(1)
	shooting = now

func noise(much: float) -> void:
	next -= HEARS * much

# The floor was dark. When the player sees the dead again, one body lies nearer, with a trail behind the body, and the head towards the player.
func steal(many := 1) -> void:
	if not begun or over or lots < 1:
		return
	var me: Vector3 = arena.player.position
	var could: Array = (awake.map(func(a: Dictionary) -> Variant: return a.e) + asleep).filter(func(e: Variant) -> bool:
		return sleeps(e) and not e.parts[0].freeze and moved.get(e, 0) < 3 and Vector2(e.position.x - me.x, e.position.z - me.z).length() > STEALS.x + 1.2 and e.position.distance_to(me) < STEALS.y)
	could.shuffle()
	for e: Enemy in could:
		var torso: Vector3 = e.parts[0].position
		var way := ((me - torso) * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, randf_range(-0.25, 0.25))
		var far := 0.0
		while far < 3.4 and Vector2(torso.x + way.x * (far + 0.4) - me.x, torso.z + way.z * (far + 0.4) - me.z).length() > STEALS.x and arena.grid.is_in_boundsv(arena.cell_of(torso + way * (far + 0.9))) \
				and not arena.grid.is_point_solid(arena.cell_of(torso + way * (far + 0.9))) and arena.map.get(arena.cell_of(torso + way * (far + 0.9)), " ") in ".S":
			far += 0.4
		if far < 1.2 or not arena.ray(torso + Vector3.UP * 0.2, torso + Vector3.UP * 0.2 + way * (far + 0.6), Arena.WORLD).is_empty():
			continue
		moved[e] = moved.get(e, 0) + 1
		hauled(e, torso + way * far, way)
		for k in int(far / 0.35):
			arena.stains.drip(torso + way * k * 0.35 + Vector3(randfn(0, 0.12), 0.3, randfn(0, 0.12)), 0.62)
		arena.play("blood_trail", torso + way * far, 0.9)
		many -= 1
		if many <= 0:
			return

# --- The one in the coffin ---

func pound(delta: float) -> void:
	if not is_instance_valid(coffin) or not sleeps(boxed): # there's too little left of the zombie, or a necromancer has raised the zombie already
		if is_instance_valid(boxed):
			boxed.show()
		boxed = null
		return
	var here := coffin.global_position + Vector3.UP * 1.3
	var far: float = here.distance_to(arena.player.camera.global_position)
	if pounds < 0:
		knocks -= delta
		if far < HEARD and lots > 0 or not asleep and not awake and arena.alive < 2:
			pounds = 0.0
		elif knocks <= 0 and far < 22: # politely, for now
			knocks = randf_range(3.5, 7)
			arena.play("lid_taps", here, randf_range(0.87, 1.0))
			coffin.jolt(0.25)
		return
	var was := pounds
	pounds += delta
	for i in POUNDS.size():
		if was <= POUNDS[i] and pounds > POUNDS[i]:
			var hard := float(i + 1) / POUNDS.size()
			arena.play("lid_blow", here, 1.14 - hard * 0.28, -7 + hard * 7)
			if i > 3:
				arena.play("nail_slip", here, 0.72 + hard * 0.47)
			coffin.jolt(0.35 + hard)
			arena.player.shake = maxf(arena.player.shake, hard * 0.35 * clampf(1.5 - far / 10, 0, 1))
			var dust = arena.burst(here, Color("6a4c30"), int(8 + 14 * hard), 0.06)
			dust.direction = coffin.global_basis.z
			dust.slowest = 1
			dust.fastest = 3 + 4 * hard
	if pounds >= BURSTS:
		burst_out()

func burst_out() -> void:
	var e := boxed
	boxed = null
	var out := coffin.global_basis.z
	var here := coffin.global_position
	coffin.burst_open()
	arena.play("nailstorm", here + Vector3.UP)
	arena.play("unboxed", here + Vector3.UP, e.throat)
	arena.player.shake = maxf(arena.player.shake, 0.9)
	var upright := Basis(e.pieces[0].node.global_basis.orthonormalized().y.cross(Vector3.UP).normalized(), e.pieces[0].node.global_basis.orthonormalized().y.angle_to(Vector3.UP)) if absf(e.pieces[0].node.global_basis.orthonormalized().y.y) < 0.98 else Basis()
	var turn := Transform3D(upright, here + out * 0.75 + Vector3.UP * 0.95) * Transform3D(Basis(), -e.parts[0].position)
	for b: RigidBody3D in e.parts:
		b.global_transform = turn * b.global_transform
		b.reset_physics_interpolation()
	e.show()
	e.keeps = false # the zombie has been standing in the coffin all this time
	e.glare(Color("4dff72"), 1.3)
	e.rise_again()
	e.rotation.y = atan2(-out.x, -out.z)
	e.velocity = out * 5
	e.attack = 1.1
