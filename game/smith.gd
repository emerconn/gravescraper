extends RefCounted
# What attachments do while you play, beyond the numbers they change (fits.gd has the list). The player calls `step` all the time,
# `pose` once the gun's own parts have moved, `loads` for each shot before it goes off, and `killed` for everyone who dies.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Guns := preload("res://game/guns.gd")
const Lob := preload("res://game/lob.gd")
const EARSHOT := 16.0 # metres you hear the bell from
const STAB := {reach = 3.5, again = 0.3, stays = 14.0} # how far the spike goes, how often it runs someone through, and how long the blood stays on it
# Where the gun is as you stab: [when, where, turned]
const THRUST := [[0.08, Vector3(0.2, -0.2, -0.2), Vector3(0.05, 0.14, -0.15)], [0.14, Vector3(0.04, -0.12, -0.8), Vector3(0.02, 0.05, 0.55)], [0.23, Vector3(0.05, -0.11, -0.78), Vector3(0.05, 0.05, 1.25)], [0.36, Vector3(0.17, -0.2, -0.28), Vector3(-0.06, 0.1, 0.2)]]
const ASH := 5.5 # metres that an urn blows open

var me: CharacterBody3D
var arena: Node3D
var swing := Vector3.ZERO # of what hangs from the gun, and how fast
var swings := Vector3.ZERO
var fans := 0.0 # 0-1: your left hand is up at the hammer
var flick := false # this reload only turns the magazines over
var stabbed := 9.0 # seconds since you last ran somebody through
var lobbed := 9.0 # and since an urn went off
var clock := 0.0

func _init(player: CharacterBody3D) -> void:
	me = player

func has(what: String) -> bool:
	return me.weapon().stats.has(what)

# From the hip, with the trigger held.
func fanning() -> bool:
	return has("fan") and me.aim < 0.3 and me.hands.size() == 1

# Your left hand has something to do.
func busy() -> bool:
	return fans > 0

func step(delta: float) -> void:
	arena = me.arena
	clock += delta
	stabbed += delta
	lobbed += delta
	var g: Dictionary = me.weapon()
	if g.has("away"):
		return
	if has("bayonet"):
		g.bloody = maxf(g.get("bloody", 0.0) - delta, 0)
		charge()
	if Input.is_action_just_pressed("gadget") and not me.hands_full():
		use(g)
	if has("cursed"):
		var had: int = g.get("had", 0)
		if g.ammo > had and (g.get("black", 0) == 0 or g.ammo - had > 1): # nobody knows where it ends up
			g.black = randi_range(1, g.ammo)
		g.had = g.ammo

# One shot, as it's about to go off, with this one already gone from the magazine. Returns what it can do.
func loads(g: Dictionary, s: Dictionary) -> Dictionary:
	swings += Vector3(randf_range(5, 9), 0, randf_range(-4, 4))
	if s.has("tolls") and g.ammo == 0 and not me.endless:
		toll.call_deferred(s.tolls)
	if s.has("switch") and s.has("blast") and g.ammo % 3: # they'd be in each other's way
		s = s.duplicate()
		s.erase("blast")
	if s.has("smothers"):
		feathers(me.flash_mesh.global_position, 3)
	if s.has("cursed") and g.ammo + 1 == g.get("black", 0):
		g.black = 0
		g.had = g.ammo
		s = curse(s)
	return s

# Somebody was hit, and has already been hurt.
func hits(hit: Dictionary, s: Dictionary) -> void:
	var e = hit.collider
	if s.has("smothers") and e.health > 0:
		e.lose_track(s.smothers)
		if arena.coop and not e.lives_here():
			arena.coop.net.tell("smothered", [e.tag, s.smothers])

func killed(e: Node3D) -> void:
	for g: Dictionary in me.guns:
		if g.stats.has("urn") and not g.has("away") and g.get("ash", 0) < g.stats.urn:
			g.ash = g.get("ash", 0) + 1
			gather(e.middle())
			if g.ash == g.stats.urn:
				arena.play("skull", null, 1.2, 1)
				me.kick.speed += Vector3(0.6, 0, 0.5)

# What G does.
func use(g: Dictionary) -> void:
	if not g.stats.has("urn"):
		return
	if g.get("ash", 0) < g.stats.urn or lobbed < 0.5 or me.reloading > 0:
		arena.play("deny")
		return
	g.ash = 0
	launch()

# For the screen: [what it says, how full it is], and full means that G does something.
func gauge() -> Array:
	var g: Dictionary = me.weapon()
	if g.stats.has("urn"):
		return ["URN", float(g.get("ash", 0)) / g.stats.urn]
	return []

# --- Taped magazines ---

# How long this reload takes, as a share of the usual one.
func reloads(g: Dictionary) -> float:
	flick = g.stats.has("taped") and not g.get("turned", false)
	g.turned = flick
	return Guns.FITS[g.fit].quick if flick else 1.0

func tracks(id: String) -> Dictionary:
	return Guns.FITS.tape.reload if flick and has("taped") else Armory.MODELS[id].get("reload", {})

func events(id: String) -> Array:
	return Guns.FITS.tape.events if flick and has("taped") else Armory.MODELS[id].get("events", [])

# --- The pillow ---

func feathers(at: Vector3, many: int) -> void:
	for k in 2: # some are blown ahead, and the rest hang about
		var f = arena.burst(at + me.camera.global_basis * Vector3(randfn(0, 0.03), randfn(0, 0.03), 0.02), Color("efe8d8") if randf() < 0.85 else Color("8a3a30"), many, 0.024)
		f.shine = 0
		f.direction = me.aim_way() + Vector3.UP * 0.35 if k else Vector3.UP * 0.6 + me.camera.global_basis.x * randf_range(-0.8, 0.8)
		f.spread = 50
		f.slowest = 0.3
		f.fastest = 5.0 if k else 1.4
		f.damping = 5.0 if k else 0.8
		f.gravity = -0.45
		f.life = 2.4
		f.smallest = 0.4

# --- The spike ---

# Takes where the gun would be, and returns where it goes.
func thrust(hip: Transform3D) -> Transform3D:
	var poses := [hip]
	for key: Array in THRUST:
		poses.append(Transform3D(Basis.from_euler(key[2]), key[1]))
	poses.append(hip)
	var times: Array = [0.0] + THRUST.map(func(key: Array) -> float: return key[0]) + [me.BLOW_TIME]
	var n := 1
	while n < times.size() - 1 and me.blow > times[n]:
		n += 1
	var t := inverse_lerp(times[n - 1], times[n], me.blow)
	return poses[n - 1].interpolate_with(poses[n], t * t if n == 2 else smoothstep(0, 1, t))

# Whoever is right in front of it, and whoever is behind that one.
func stab(tired: float) -> void:
	var found: Array = me.in_front("enemies", STAB.reach).filter(func(e) -> bool: return e.rising <= 0 and e.is_ahead(me.position - me.basis.z * -0.4, -me.basis.z) and absf((e.position - me.position).dot(me.basis.x)) < 0.75)
	found.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(me.position) < b.position.distance_squared_to(me.position))
	for e in found.slice(0, 2):
		run_through(e, me.weapon().stats.bayonet * tired)
	if not found:
		for e in me.in_front("bodies", STAB.reach): # it's good for the dead as well
			if e.rising <= 0:
				e.limp()
				e.shove(-me.basis.z * 5 + Vector3.UP * 2)
				e.wound(0, Vector3(randf_range(-0.1, 0.1), 0.05, -0.08), 60)
				me.weapon().bloody = STAB.stays
				me.land("hit", 200)

func run_through(e, hurts: float) -> void:
	stabbed = 0
	me.weapon().bloody = STAB.stays
	if not e.boss:
		e.wound(0, Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.15), -0.1), 45)
	e.sliced = true # it makes a hole
	e.hurt(int(hurts * sqrt(e.toughness(arena.wave))))
	arena.spray(e.middle(), -me.basis.z, 2.4) # out of its back
	arena.spray(e.middle(), me.basis.z + Vector3.UP * 0.4, 0.8)
	if e.health > 0:
		e.stagger(-me.basis.z, 12)
	else:
		e.limp()
		e.shove(-me.basis.z * 8 + Vector3.UP * 2.5)
	arena.hud.hit_marker(false)
	arena.play("slice", null, 0.72, 1)
	arena.play("rip", null, 1.1, -2)
	me.land("hit", 200)
	me.shake = maxf(me.shake, 0.7)
	me.kick.speed += Vector3(-1.6, 0.5, 1.6)
	me.body.speed.z += 0.7

# At a full sprint you don't even have to stab.
func charge() -> void:
	if me.dash < 0.8 or stabbed < STAB.again:
		return
	for e in arena.near(me.position - me.basis.z * 1.7, 1.15):
		if e.rising <= 0 and not e.thrown and e.health > 0:
			run_through(e, me.weapon().stats.bayonet * 0.9)
			me.velocity *= 0.8
			me.stamina -= 0.07
			return

# --- The urn ---

# What's left of someone you've killed drifts over to you.
func gather(from: Vector3) -> void:
	var to: Vector3 = me.camera.global_transform * Vector3(0.15, -0.2, -0.7) - from
	for k in 2:
		var ash = arena.burst(from, Color("ff8a2a") if k else Color("8a847a"), 14 - k * 5, 0.05 if k else 0.09)
		ash.shine = 2.0 * k
		ash.direction = to + Vector3.UP * to.length() * 0.18
		ash.spread = 7
		ash.slowest = to.length() * 1.3
		ash.fastest = to.length() * 1.75
		ash.gravity = -1.2
		ash.life = 0.7
		ash.shrinks = true

func launch() -> void:
	lobbed = 0
	var it := Lob.new()
	it.arena = arena
	for part: Array in Guns.FITS.urn.parts:
		if part.size() > 3 and part[3] in ["urn", "ash"]:
			it.add_child(Arena.mesh_box(part[1], Armory.material(part[0], Color.WHITE, 0), part[2] - Guns.FITS.urn.pivots.urn))
	Arena.merge(it)
	it.position = me.camera.global_transform * Vector3(0.1, -0.16, -0.75)
	it.rotation = me.gun.global_rotation
	it.velocity = me.aim_way() * 27 + Vector3.UP * 2.2
	it.spin = Vector3(-9, 0, 2)
	it.trail = Color("b0a898")
	it.lands = scatter
	arena.game.add_child(it)
	arena.play("lob", null, 0.7, 6)
	arena.play("gun_sawed_off", null, 0.7, -6)
	me.recoil[0] = 1.0
	me.kick.speed += Vector3(3.6, randf_range(-1, 1), randf_range(-1.5, 1.5))
	me.shove.speed.z += 2.6
	me.body.speed.z += 0.8
	me.puff(me.camera.global_transform * Vector3(0.1, -0.14, -0.9), 16, 0.09)

# It breaks, and what was in it is still hot. Whoever lives through it can't see a thing.
func scatter(at: Vector3, _hit: Dictionary) -> void:
	arena.blast(at, ASH, int(420 * sqrt(maxf(1, arena.Enemy.toughness(arena.wave)))))
	arena.play("shatter", at, 0.7, 4)
	for k in 3:
		var ash = arena.burst(at + Vector3.UP * (0.3 + k * 0.4), [Color("a39c90"), Color("6e685f"), Color("ff8a2a")][k], [46, 30, 40][k], [0.42, 0.6, 0.06][k])
		ash.shine = 2.6 * float(k == 2)
		ash.direction = Vector3.UP
		ash.spread = 88
		ash.slowest = 1.5
		ash.fastest = [9.0, 6.0, 12.0][k]
		ash.damping = [4.5, 3.5, 3.0][k]
		ash.gravity = [-0.1, -0.05, 0.8][k]
		ash.life = [3.4, 4.2, 2.4][k]
		ash.smallest = 0.4
	for e in arena.near(at, ASH * 1.3):
		e.lose_track(4.5)

# --- The bell ---

# They all stop where they are and turn their heads. Just long enough to reload.
func toll(secs: float) -> void:
	swings += Vector3(26, 0, 12)
	arena.play("hammer", null, 1.9, 5)
	arena.play("wonder", null, 0.6, 1)
	arena.play("thunder", null, 1.7, -9)
	me.shake = maxf(me.shake, 0.5)
	me.kick.speed += Vector3(1.0, 0.4, 0.6)
	for i in 72: # you see it go out over the floor, and past their heads
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 72)
		var ring = arena.burst(me.position + way * 0.9 + Vector3.UP * [0.1, 0.9, 1.7][i % 3], Color("ffc860") if i % 3 else Color("8a7a5a"), 3 if i % 3 else 5, 0.05 if i % 3 else 0.16)
		ring.shine = 1.8 if i % 3 else 0.0
		ring.direction = way
		ring.spread = 3
		ring.slowest = 15
		ring.fastest = 17
		ring.gravity = 0.0
		ring.life = 1.0
		ring.shrinks = true
	hush(me.position, secs)
	if arena.coop:
		arena.coop.net.tell("toll", [me.position, secs])

# Those who live on this machine. The others hear it there.
func hush(at: Vector3, secs: float) -> void:
	for e in arena.near(at, EARSHOT):
		if e.lives_here():
			e.hark(secs * randf_range(0.85, 1.15))

# --- The devil's chamber ---

func curse(s: Dictionary) -> Dictionary:
	s = s.duplicate()
	s.damage *= s.cursed
	s.pierce = s.get("pierce", 0) + 6
	s.knock = 26.0
	s.heavy = true
	s.wide = 0.09
	s.glow = "ff2412"
	arena.play("boom", null, 0.8, -3)
	arena.play("roar", null, 0.62, 2)
	me.shake = maxf(me.shake, 1.3)
	me.kick.speed += Vector3(4.2, randf_range(-1, 1), randf_range(-2, 2))
	me.shove.speed.z += 2.4
	me.body.speed.z += 1.1
	var at: Vector3 = me.flash_mesh.global_position
	var way: Vector3 = me.aim_way()
	for k in 3:
		var fire = arena.burst(at + way * k * 0.25, [Color("ff2412"), Color("5a0804"), Color("18100f")][k], [26, 18, 22][k], [0.07, 0.1, 0.14][k])
		fire.shine = [3.0, 0.8, 0.0][k]
		fire.direction = way
		fire.spread = 26
		fire.slowest = 2
		fire.fastest = 11 - k * 3
		fire.damping = 6
		fire.gravity = 0.6
		fire.life = 0.5 + k * 0.45
		fire.shrinks = true
	return s

# Which cartridge is the black one, counted from the last. 0 if it's gone.
func black() -> int:
	return me.weapon().get("black", 0) if has("cursed") and me.reloading <= 0 else 0

# --- What you see of them ---

# t: how far the reload is, below 0 if there's none.
func pose(delta: float, t: float) -> void:
	var s: Dictionary = me.weapon().stats
	var on: bool = fanning() and me.held_for > 0.05 and t < 0 and me.weapon().ammo > 0
	fans = move_toward(fans, float(on), delta * (11 if on else 6))
	for gun: Node3D in me.hands:
		if s.has("tolls"):
			dangle(gun.get_node("bell"), delta / me.hands.size())
		if fans > 0: # the edge of it slaps the hammer back, and goes round again
			var left: Node3D = gun.get_node("left")
			var back: float = me.recoil[0]
			left.position = left.position.lerp(Vector3(-0.012, 0.115 + 0.035 * sin(back * PI), lerpf(-0.075, 0.105, back)), fans)
			left.rotation = left.rotation.lerp(Vector3(0.5 - back * 0.7, 0.35, -0.5), fans)
			Armory.grasp(left, true)
		if s.has("smothers"): # it's blown up from inside, and sinks together again
			var full: float = me.recoil[0]
			gun.get_node("pillow").scale = Vector3(1 + full * 0.22, 1 + full * 0.28, 1 - full * 0.12)
			gun.get_node("pillow").rotation.z = sin(clock * 23) * 0.05 * full
		if s.has("bayonet"):
			gun.get_node("gore").visible = me.weapon().get("bloody", 0.0) > 0
		if s.has("urn"):
			var full: float = float(me.weapon().get("ash", 0)) / s.urn
			var comes := smoothstep(0.7, 1.3, lobbed) # the next one slides into the cradle
			gun.get_node("urn").visible = comes > 0
			gun.get_node("urn").position.z += 0.16 * (1 - comes) # from under your hand
			gun.get_node("ash").visible = full > 0
			gun.get_node("ash").scale = Vector3.ONE * lerpf(0.86, 1.0, full) * (1 + 0.05 * sin(clock * 9) * float(full >= 1))
			gun.get_node("ash").position.z = gun.get_node("urn").position.z
		if s.has("cursed"):
			var black_one: Node3D = gun.get_node("black")
			var drum: Node3D = gun.get_node("drum")
			var left_to_go: int = me.weapon().ammo - me.weapon().get("black", 0)
			black_one.visible = t < 0 and me.weapon().get("black", 0) > 0 and left_to_go < 6
			black_one.position = drum.position
			black_one.rotation.z = (left_to_go + smoothstep(0, 1, me.recoil[0])) * PI / 3

# Hangs straight down, swings with your steps and turns, and rings against itself when you shoot.
func dangle(thing: Node3D, delta: float) -> void:
	var down: Vector3 = (thing.get_parent().global_basis.orthonormalized().inverse() * Vector3.DOWN).normalized()
	swings += Vector3(me.wrist.speed.x * 1.6 + me.arms.speed.z * 5, 0, me.wrist.speed.y * -1.8 + me.arms.speed.x * 5) * delta * 9
	swings += (swing * -120 - swings * 3.2) * delta
	swing = (swing + swings * delta).limit_length(1.2)
	thing.basis = Basis.from_euler(swing) * (Basis(Quaternion(Vector3.DOWN, down)) if down.y < 0.9 else Basis.IDENTITY)
