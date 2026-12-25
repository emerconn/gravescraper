extends RefCounted
# Finishing off the parasite you've just pulled off your face, with your own hands. You hold it by the neck in front of you, it
# snaps at you, and your other hand comes up with a knife. Then it rears up and shows you its throat for a moment: that's when
# you have to press F. The blade goes in, it writhes, the blade turns by itself, and all at once it hangs there and is dead.
# Press too early or too late and it twists out of your hand, a little weaker (the user's idea, and that you aren't safe meanwhile).
# player.gd calls all of this, leech.gd moves the parasite (dangle), and limbs.gd draws your arms to wherever the hands are.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const DEAF := 0.33 # seconds in which nothing counts, because you were still mashing F
const OPENS := [0.52, 0.98] # when it shows you its throat, somewhere in between
const TELLS := 0.17 # it begins to rear up this much earlier
const LASTS := 0.42 # and holds still this long
# Seconds after you stab: the blade is in, it turns, the thing is dead, the blade is out, it falls, and your gun is back.
const IN := 0.12
const TWIST := 0.36
const DIES := 0.84
const OUT := 1.14
const DROPS := 1.6
const OVER := 1.85
const SLIPS := 0.55 # how long you need when it slipped out
const NECK := Vector3(-0.11, -0.2, -0.62) # where you hold it, as your eyes see it
const THROAT := Vector3(0.04, 0.0, 0.07) # from there to where the blade goes in
const LONG := 0.31 # the blade
const EDGE := Vector3(0, 0.5, -0.87) # which way it points in your fist
const ENTRIES := [Vector3(-0.5, 0.5, -0.7), Vector3(-0.85, 0.2, -0.5), Vector3(-0.2, 0.85, -0.5)] # from below, from the side, or straight up
const READY := Vector3(0.24, -0.2, -0.46)
const BELT := Vector3(0.32, -0.62, -0.2) # where the knife comes from

static var made := {} # built once

var me: CharacterBody3D
var arena: Node3D
var it: Node3D
var how := "" # hold, stab or slip; empty when your hands are free
var t := 0.0 # seconds since that began
var opens := 0.8
var early := false # you missed because you pressed too soon
var entry := Vector3.UP
var hangs := 0.0 # it's never held quite the same way
var arm := Arena.Player.Spring.new(150, 13) # your left arm, which it throws about
var head := Arena.Player.Spring.new(130, 11) # and its head
var at := Vector3.ZERO # your right hand, which way the blade points, and how far it has turned
var way := Vector3.FORWARD
var turned := 0.0
var knife: Node3D
var happened := {}
var next_bite := 0.0
var bites := 0.3

func _init(player: CharacterBody3D) -> void:
	me = player

# It's off. grabbing: your hands are still where they pulled.
func take(leech: Node3D) -> void:
	arena = me.arena
	it = leech
	how = "hold"
	t = 0.0
	opens = randf_range(OPENS[0], OPENS[1])
	entry = ENTRIES.pick_random().normalized()
	hangs = randf_range(-0.25, 0.25)
	arm.at = Vector3(0, 0, 0.2) # it comes away from your face
	arm.speed = Vector3(-0.3, 0, -1.6)
	head.at = Vector3.ZERO
	head.speed = Vector3(3, randf_range(-3, 3), randf_range(-3, 3))
	turned = 0.0
	happened.clear()
	next_bite = 0.2
	at = me.grabbing[0].position
	way = Vector3(-0.3, 0.5, -0.8).normalized()
	knife = blade()
	knife.hide()
	me.grabbing[0].get_child(0).add_child(knife)
	it.taken()

# Whether now is the moment.
func ready() -> bool:
	return how == "hold" and t >= opens and t <= opens + LASTS

func press() -> void:
	if how != "hold" or t < DEAF:
		return
	if not ready():
		miss(true)
		return
	how = "stab"
	t = 0.0

func miss(too_early: bool) -> void:
	early = too_early
	how = "slip"
	t = 0.0
	arena.play("squirm", null, 1.3, 3)
	arena.play("swing" if early else "snap", null, 1.2, 3)
	if is_instance_valid(it) and it.in_hand:
		it.slip()
	it = null
	var side: float = [-1.0, 1.0].pick_random() # it pulled you off balance
	me.neck.speed += Vector3(-2.2, side * 1.4, side * 2.6)
	me.body.speed += Vector3(side * 1.1, -0.7, -0.9)
	me.velocity += me.basis * Vector3(side * 1.6, 0, -1.2)

# Something that happens once, at that time.
func once(when: float) -> bool:
	if t < when or when in happened:
		return false
	happened[when] = true
	return true

func step(delta: float) -> void:
	if how == "":
		return
	t += delta
	var gone: bool = not is_instance_valid(it) or not it.in_hand
	if how != "slip" and (arena.over or me.fall.helpless() or gone and (how == "hold" or t < DROPS)): # something else got it, or you
		if not gone:
			if it.health > 0:
				it.slip()
			else:
				it.drop_dead(Vector3.ZERO)
		how = "slip"
		early = false
		it = null
		t = 0.0
	match how:
		"hold": hold(delta)
		"stab": stab(delta)
		"slip":
			var out := early and t < 0.16 # you stab the air
			move(Vector3(-0.02, -0.06, -0.62) if out else BELT, Vector3(-0.6, 0.3, -0.7) if out else Vector3(0, 0.6, -0.8), delta, 26 if out else 9)
			let_go(delta)
			if t > SLIPS:
				finish()

# Your left hand opens, and goes down out of sight.
func let_go(delta: float) -> void:
	var h: Node3D = me.grabbing[1]
	h.position = h.position.lerp(Vector3(-0.36, -0.7, -0.25), 1 - exp(-delta * 8))

func hold(delta: float) -> void:
	var up := smoothstep(opens - TELLS, opens, t) * (1 - smoothstep(opens + LASTS, opens + LASTS + 0.08, t))
	next_bite -= delta
	bites = maxf(bites - delta / 0.3, 0)
	if next_bite <= 0 and up <= 0: # at your face
		next_bite = randf_range(0.24, 0.42)
		bites = 1.0
		arm.speed += Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.6), randf_range(0.7, 1.3))
		head.speed += Vector3(randf_range(-4, 2), randf_range(-5, 5), randf_range(-5, 5))
		me.neck.speed += Vector3(randf_range(-0.2, 0.5), randf_range(-0.4, 0.4), randf_range(-0.5, 0.5))
		arena.play("snap", null, randf_range(1.15, 1.4), -5)
	if once(0.2):
		knife.show()
		arena.play("lock", null, 1.5, -2)
	if up > 0 and "rears" not in happened:
		happened.rears = true
		arena.play("shriek", null, 1.5, -4)
	carry(delta, Vector3(up * 0.75, 0, hangs) + Vector3(sin(t * 17), sin(t * 13 + 1), sin(t * 11)) * 0.12 * (1 - up), lerpf(1.0, 0.04, up), 0.0)
	it.gape(lerpf(0.08, 0.24, up), lerpf(bites, 0.3, up), t)
	var steady := Vector3(sin(t * 5.1), sin(t * 6.7 + 1), 0) * 0.006
	if t < 0.19:
		move(BELT, Vector3(0, 0.6, -0.8), delta, 16)
	else: # drawn back, waiting for it
		move(READY + steady - way * 0.05 * up, (throat() - at).normalized(), delta, 13)
	if t > opens + LASTS + 0.05:
		miss(false)

func stab(delta: float) -> void:
	var dead := t >= DIES
	if once(IN):
		var from: Vector3 = me.camera.global_transform * throat()
		var out: Vector3 = me.camera.global_basis * (Vector3(0.3, 0.2, 0.1) - entry * 0.7).normalized()
		it.stabbed(THROAT + neck())
		spurt(from, out, 46)
		it.gush(16, Arena.BLOOD, 0.011)
		it.stain(4)
		bloody()
		arm.speed += entry * 2.4
		head.speed += Vector3(9, randf_range(-4, 4), randf_range(-3, 3))
		me.neck.speed += Vector3(1.8, 1.2, -1.4)
		me.body.speed += Vector3(-0.35, 0.3, -1.1)
		me.shake = maxf(me.shake, 0.65)
		arena.play("slice", null, 0.72, 3)
		arena.play("gore", null, 0.9, 5)
	if once(TWIST):
		arena.play("grind", null, 1.25, 7)
		arena.play("shriek", null, 1.75, 5)
		me.neck.speed += Vector3(0.6, -1.0, -2.0)
	for k in 3: # flesh comes off as it turns
		if once(TWIST + 0.05 + k * 0.08):
			it.tear_open(1.1 + k * 0.3)
			spurt(me.camera.global_transform * throat(), me.camera.global_basis * Vector3(randf_range(-0.6, 0.8), 0.3, 0.3), 18)
			spurt(me.camera.global_transform * throat(), me.camera.global_basis * Vector3(randf_range(-0.5, 0.5), 0.5, 0.2), 7, Color("7c1c26"), 0.03)
			it.stain(2)
			arm.speed += Vector3(randf_range(-1.6, 1.6), randf_range(-0.8, 1.0), randf_range(-0.6, 0.6))
			me.shake = maxf(me.shake, 0.4)
	if once(DIES):
		arena.play("plop", null, 0.7, 12)
		it.finish()
	if once(OUT):
		arena.play("rip", null, 1.3)
		spurt(me.camera.global_transform * throat(), me.camera.global_basis * -entry, 26)
		arm.speed += -entry * 1.3
	if once(DROPS):
		arena.play("squirm", null, 0.7)
		var flung := randf() < 0.5
		it.drop_dead(me.velocity + me.camera.global_basis * (Vector3(-3.4, 1.4, -1.8) if flung else Vector3(-0.2, 0, -0.5)))
		it = null
		if flung:
			arm.speed += Vector3(-3, 1, -1)
	if t < DROPS:
		var stiff := smoothstep(IN - 0.02, IN + 0.02, t) * (1 - smoothstep(IN + 0.1, IN + 0.2, t))
		var wild := 0.0 if dead or t < IN else 2.4 if t < TWIST else 3.0
		if wild > 0 and stiff <= 0: # it whips about, and your arm with it
			arm.speed += Vector3(sin(t * 31) * 1.3, sin(t * 23 + 2) * 0.7, sin(t * 27 + 4) * 0.7) * delta * 34
			head.speed += Vector3(sin(t * 29 + 1), sin(t * 37), sin(t * 25 + 3)) * delta * 190
			me.neck.speed += Vector3(sin(t * 23), sin(t * 31), sin(t * 27)) * delta * 7
		carry(delta, Vector3(-0.55, 0.2, signf(hangs) * 0.75) if dead else Vector3(0.35, 0, hangs), wild, stiff)
		if not dead:
			it.gape(0.24 if t < IN else 0.18, 0.3 if stiff > 0 or t < IN else absf(sin(t * 19)), t * (0.3 if stiff > 0 else 1.4))
			if t > TWIST: # the light in them goes
				it.blink(fmod(t * 14, 1) > remap(t, TWIST, DIES, 0.1, 0.95))
		else:
			it.slacken(delta)
	else:
		let_go(delta)
	# The knife
	turned = smoothstep(TWIST, TWIST + 0.12, t) * 0.8 + smoothstep(TWIST + 0.16, TWIST + 0.3, t) * 0.75
	var inside := throat() - entry * (0.075 + LONG * 0.3)
	if t < IN * 0.4:
		move(READY - entry * 0.07, entry, delta, 30)
	elif t < IN:
		at = at.lerp(inside, inverse_lerp(IN * 0.4, IN + delta, t))
		way = way.slerp(entry, 0.5).normalized()
	elif t < OUT:
		at = inside + entry * 0.012 * sin(t * 26) * float(not dead)
		way = entry
	elif t < OUT + 0.1:
		move(inside - entry * 0.32, entry, delta, 26)
	elif t < DROPS: # you look at it for a moment
		turned = 1.55
		move(Vector3(0.12, -0.17, -0.4), Vector3(-0.3, 0.93, -0.2), delta, 11)
	else:
		move(BELT, Vector3(0.1, 0.8, -0.6), delta, 10)
	show_knife()
	if t > OVER:
		finish()

# Holds it there. to: how its head is turned. wild: how hard it fights, 0 when it's dead. stiff: straight as a rod.
func carry(delta: float, to: Vector3, wild: float, stiff: float) -> void:
	var dead: bool = it.health <= 0
	arm.step(Vector3.ZERO if not dead else Vector3(0, -0.12, 0) if t < DIES + 0.13 else Vector3(-0.02, 0.12, 0.02), delta, 0.6 if dead else 1.0) # all its weight at once, and then you hold it up
	arm.at = arm.at.limit_length(0.16)
	head.step(to, delta, 0.35 if dead else 1.0)
	me.grabbing[1].position = me.grabbing[1].position.lerp(neck() + Vector3(-0.13, -0.02, 0.035), 1 - exp(-delta * 30))
	me.grabbing[1].rotation = Vector3(0.45, -0.15, -0.55) + Vector3(0, 0, head.at.z * 0.4)
	it.dangle(neck(), head.at, wild, stiff, delta)

func neck() -> Vector3:
	return NECK + arm.at

func throat() -> Vector3:
	return neck() + THROAT

func move(to: Vector3, points: Vector3, delta: float, fast: float) -> void:
	at = at.lerp(to, 1 - exp(-delta * fast))
	way = way.slerp(points.normalized(), 1 - exp(-delta * fast)).normalized()
	show_knife()

func show_knife() -> void:
	var h: Node3D = me.grabbing[0]
	h.basis = Basis(way, -turned) * Basis.looking_at(way, Vector3(0.25, 1, 0.3)) * Basis.looking_at(EDGE, Vector3.UP).inverse()
	h.position = at

# Blood out of the wound in small blocks: big ones this near would be all you see.
func spurt(from: Vector3, out: Vector3, many: int, color := Arena.BLOOD, size := 0.016) -> void:
	var b = arena.burst(from, color, many, size)
	b.shine = 0
	b.direction = out
	b.spread = 40
	b.slowest = 0.6
	b.fastest = 3.4
	b.smallest = 0.4
	arena.drip(from + out * randf_range(0, 0.6), 0.3)

func bloody() -> void:
	knife.get_child(1).show()

func finish() -> void:
	how = ""
	for h in me.grabbing:
		h.queue_free()
	me.grabbing.clear()
	me.drawn = 0

# --- What it's made of ---

# A big old knife. Its handle goes through your fist, and it points where EDGE says.
static func blade() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	root.basis = Basis.looking_at(EDGE, Vector3.UP)
	for n: String in ["knife", "blood"]:
		var m := MeshInstance3D.new()
		m.mesh = made[n]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = n == "knife"
		root.add_child(m)
	return root

static func make() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var steel := [Arena.matte(Color("3a3f45")), Arena.matte(Color("2c3035")), Arena.matte(Color("4a4a46")), Arena.matte(Color("5a3a26"))] # rust in the last
	var sharp := Arena.matte(Color("aab2b6"))
	var cloth := [Arena.matte(Color("8a7a5c")), Arena.matte(Color("6e5f46")), Arena.matte(Color("5a1a16"))]
	var red := [Arena.matte(Color("6e0606")), Arena.matte(Color("4a0404")), Arena.matte(Color("8a1210"))]
	var root := Node3D.new()
	var wet := Node3D.new()
	const B := 0.0125
	for i in 10: # wrapped, and never quite straight
		root.add_child(Arena.mesh_box(Vector3(0.03, 0.038, 0.0135) * rng.randf_range(0.92, 1.1), cloth[i % 2 if i != 6 else 2], Vector3(0, 0, 0.066 - i * 0.0135)))
	root.add_child(Arena.mesh_box(Vector3(0.032, 0.042, 0.018), steel[1], Vector3(0, 0, 0.08)))
	root.add_child(Arena.mesh_box(Vector3(0.03, 0.105, 0.016), steel[2], Vector3(0, 0, -0.07)))
	var many := roundi(LONG / B)
	for i in many:
		var tip := many - i # its back slopes down to the point
		var high := mini(5, tip)
		for j in high:
			var edge := j == 0
			if edge and i in [5, 11, 12]: # notches
				continue
			var z := -0.08 - i * B
			var y := -0.028 + j * B
			root.add_child(Arena.mesh_box(Vector3(0.006 if edge else 0.012, B, B), sharp if edge else steel[3 if rng.randf() < 0.13 else rng.randi() % 3], Vector3(0, y, z)))
			if i > 3 and rng.randf() < 0.72:
				wet.add_child(Arena.mesh_box(Vector3(0.015, B * rng.randf_range(0.8, 1.15), B * 1.05), red[rng.randi() % 3], Vector3(0, y, z)))
	for i in 9: # and on your glove
		wet.add_child(Arena.mesh_box(Vector3(rng.randf_range(0.012, 0.03), rng.randf_range(0.01, 0.024), rng.randf_range(0.012, 0.03)), red[i % 3], Vector3([-0.044, 0.05][i % 2], rng.randf_range(-0.04, 0.045), rng.randf_range(-0.035, 0.045))))
	made.knife = Arena.merge(root).mesh
	made.blood = Arena.merge(wet).mesh
	root.free()
	wet.free()
	var hole := Node3D.new()
	for i in 11: # a wound: ragged and wet, and black in the middle
		var a := i * TAU / 11
		var far := rng.randf_range(0.024, 0.04)
		hole.add_child(Arena.mesh_box(Vector3(0.02, 0.02, 0.016) * rng.randf_range(0.8, 1.3), red[i % 3], Vector3(cos(a) * far, sin(a) * far * 1.3, rng.randf_range(0, 0.008))))
	hole.add_child(Arena.mesh_box(Vector3(0.05, 0.07, 0.012), Arena.matte(Color("120204")), Vector3.ZERO))
	made.wound = Arena.merge(hole).mesh
	hole.free()
