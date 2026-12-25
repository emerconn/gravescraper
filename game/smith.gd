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
const TICK := 0.35 # seconds between two burns
const JUMPS := 3 # how often fire goes on from one to the next
const FUSE := 1.7
const ARCS := {reach = 7.5, every = 0.24, lasts = 8.0, most = 12}
const SAW := {reach = 2.3, every = 0.085}
const REELS := {them = 17.0, you = 19.0, most = 3.0} # m/s, and seconds before it gives up

var me: CharacterBody3D
var arena: Node3D
var swing := Vector3.ZERO # of what hangs from the gun, and how fast
var swings := Vector3.ZERO
var fans := 0.0 # 0-1: your left hand is up at the hammer
var flick := false # this reload only turns the magazines over
var stabbed := 9.0 # seconds since you last ran somebody through
var lobbed := 9.0 # and since an urn went off
var clock := 0.0
var fires := [] # who's burning: [who, seconds left, how much it hurts, when it does again, how often it has jumped]
var next_crackle := 0.0
var charges := [] # dynamite: [the bolt, where it is, seconds left, what it does]
var line: Node3D # the bolt on the winch's rope
var hooked: Node3D # who's on it. The bolt may break, but not the rope
var rope: MeshInstance3D
var reeled := 0.0 # seconds it has been pulling
var stopped := 0.0 # and how long it hasn't moved you
var haul := Vector3.ZERO # how it moves you
var reel := 0.0 # how far it has turned
var live := [] # who has a nail with current in it: [who, seconds left, how much it hurts]
var next_arc := 0.0
var battered := Vector3.ZERO # how the lid is knocked about
var next_cut := 0.0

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
	burn(delta)
	fizz(delta)
	wind(delta)
	conduct(delta)
	battered = battered.lerp(Vector3.ZERO, 1 - exp(-delta * 9))
	var g: Dictionary = me.weapon()
	if g.has("away"):
		return
	if has("grinds"):
		grind(delta)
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
	if s.has("dragon"):
		breathe_fire(s)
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
	if s.has("live"):
		electrify(e, maxi(int(s.damage * 0.35), 1))
	if s.has("winch") and rope and not hooked:
		hooked = e
	if s.has("burns") and e.health > 0:
		light(e, s.burns, maxi(int(s.damage * (1.5 if s.has("pellets") else 0.12)), 1))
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

# --- Fire ---

# It burns, and so does whoever it touches. hurts: each time, on top of whatever lit it.
func light(e, secs: float, hurts: int, jumped := 0) -> void:
	for f: Array in fires:
		if is_same(f[0], e):
			f[1] = maxf(f[1], secs)
			f[2] = maxi(f[2], hurts)
			return
	if e.rising > 0 or e.health <= 0:
		return
	fires.append([e, secs, hurts, TICK * randf_range(0.5, 1), jumped])
	arena.city.kaboom.kindle(e, secs * 1.8)
	arena.city.kaboom.flame(e.middle(), 0.24, 12)
	e.cold = 0.0
	if e.skin and e.kind != "floater": # that one has a light of its own
		e.skin.emission = Color("ff4a08")
	if hurts and arena.coop:
		arena.coop.net.tell("lit", [e.tag, secs])

func burn(delta: float) -> void:
	next_crackle -= delta
	for f: Array in fires.duplicate():
		var e = f[0]
		if not is_instance_valid(e) or e.is_queued_for_deletion() or f[1] <= 0:
			fires.erase(f)
			if is_instance_valid(e) and e.skin and e.health > 0 and e.frozen <= 0 and e.kind != "floater":
				e.tint()
			continue
		f[1] -= delta
		f[3] -= delta
		var at: Vector3 = e.pieces.pick_random().mesh.global_position if e.pieces.size() > 1 else e.position + Vector3.UP
		if randf() < delta * 26:
			arena.city.kaboom.flame(at, randf_range(0.14, 0.34), 5)
			if e.skin and e.health > 0 and e.cold <= 0 and e.kind != "floater":
				e.skin.emission_energy_multiplier = randf_range(0.1, 0.45)
		if next_crackle <= 0 and at.distance_to(me.position) < 14:
			next_crackle = 0.42
			arena.play("embers", at, randf_range(0.9, 1.2), 3)
		if f[3] > 0:
			continue
		f[3] = TICK
		if f[2] <= 0 or e.health <= 0:
			continue
		for other in arena.near(e.position, 1.35):
			if f[4] < JUMPS and other != e and randf() < 0.3 and not fires.any(func(o: Array) -> bool: return is_same(o[0], other)):
				light(other, f[1] + 1.5, f[2], f[4] + 1)
		if e.health <= f[2] and e.can_torch() and randf() < 0.6: # runs about in flames
			e.torch = true
			arena.play("burning", e.middle(), clampf(e.throat, 0.8, 1.05))
		e.sliced = true # it doesn't burst
		e.hurt(f[2])
		if e.health <= 0:
			f[1] = maxf(f[1], 3.0)
			if e.pieces.size() >= e.own:
				e.blacken()
		elif not e.slams and randf() < 0.3:
			e.jolt = Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.6), randf_range(-0.4, 0.4))

# An arrow burning where it stuck. Don't walk into it, if you're dead.
func smoulder(arrow: Node3D, delta: float) -> void:
	if randf() < delta * 18:
		arena.city.kaboom.flame(arrow.global_position, 0.13, 4)
	if arrow.stuck_in == null and Engine.get_physics_frames() % 10 == 0:
		for e in arena.near(arrow.global_position + Vector3.DOWN * 0.5, 1.3):
			light(e, arrow.stats.burns, maxi(int(arrow.stats.damage * 0.12), 1))

# A tongue of it, seven metres long. The pellets are only part of it.
func breathe_fire(s: Dictionary) -> void:
	for e in me.in_front("enemies", 7.0):
		var off: Vector3 = e.middle() - me.camera.global_position
		if me.aim_way().angle_to(off) < 0.42 and not arena.ray(me.camera.global_position, e.middle(), Arena.WORLD):
			light(e, s.burns, int(s.damage * 1.5))
	var at: Vector3 = me.flash_mesh.global_position
	var way: Vector3 = me.aim_way()
	for k in 4:
		var fire = arena.burst(at + way * 0.15 * k, [Color("ffb040"), Color("ff6a14"), Color("ff3408"), Color("241c18")][k], [26, 30, 26, 14][k], [0.06, 0.13, 0.2, 0.22][k])
		fire.shine = [4.0, 2.8, 2.2, 0.0][k]
		fire.direction = way
		fire.spread = 13 + k * 3
		fire.slowest = 5
		fire.fastest = [26, 22, 17, 12][k]
		fire.damping = [16, 18, 16, 9][k]
		fire.gravity = 0.8
		fire.life = [0.4, 0.5, 0.6, 1.3][k]
		fire.smallest = 0.4
		fire.shrinks = true
	arena.play("flame", null, 1.2, 1)
	for spot in 2: # and what falls out of it burns on the floor for a moment
		var on: Vector3 = me.position + Vector3(way.x, 0, way.z).normalized() * randf_range(3, 7) + me.basis.x * randf_range(-1, 1)
		me.get_tree().create_timer(0.25 + spot * 0.1, false).timeout.connect(func() -> void: arena.city.kaboom.flame(on + Vector3.UP * 0.1, 0.18, 9))

# --- Dynamite ---

func lay(bolt: Node3D, s: Dictionary) -> void:
	charges.append([bolt, bolt.global_position, FUSE * randf_range(0.9, 1.1), s])
	arena.play("ignite", bolt.global_position, 1.6, -3)

func fizz(delta: float) -> void:
	for c: Array in charges.duplicate():
		if is_instance_valid(c[0]) and not c[0].is_queued_for_deletion():
			c[1] = c[0].global_transform * Vector3(0, 0, 0.3)
		c[2] -= delta
		var spark = arena.burst(c[1], Color("ffd070"), 2, 0.03)
		spark.fastest = 3.5
		spark.life = 0.35
		if int(c[2] * 9) != int((c[2] + delta) * 9):
			arena.play("casing", c[1], 2.0 - c[2] * 0.4, 2)
		if c[2] <= 0:
			charges.erase(c)
			arena.blast(c[1], c[3].tnt, c[3].damage)
			if is_instance_valid(c[0]):
				c[0].queue_free()

# --- Crow feathers ---

# Turns an arrow towards the head it's nearest to pointing at. It goes on to the next once it's through.
func steer(arrow: Node3D, delta: float) -> void:
	var way: Vector3 = arrow.velocity.normalized()
	var best := 0.75
	var to := Vector3.ZERO
	for e in arena.near(arrow.position, 32):
		if e in arrow.done or e.rising > 0:
			continue
		var head: Vector3 = e.pieces[1].mesh.global_position if e.pieces.size() > 1 and not e.pieces[1].has("gone") else e.middle()
		var off: Vector3 = head - arrow.position
		var wide := way.angle_to(off) + off.length() * 0.006
		if wide < best and not arena.ray(arrow.position, head, Arena.WORLD):
			best = wide
			to = off.normalized()
	if to:
		var speed: float = arrow.velocity.length()
		arrow.velocity = way.slerp(to, minf(arrow.stats.seeks * delta / maxf(way.angle_to(to), 0.001), 1)).normalized() * speed + Vector3.UP * arrow.DROP * delta
	var black = arena.burst(arrow.position, Color("0c0c12"), 1, 0.05)
	black.shine = 0
	black.fastest = 0.7
	black.gravity = -0.6
	black.life = 0.8

# --- The winch ---

func pay_out(bolt: Node3D) -> void:
	cut()
	line = bolt
	hooked = null
	reeled = 0
	stopped = 0
	rope = Arena.mesh_box(Vector3(0.018, 0.018, 1), Arena.matte(Color("34383e")))
	arena.game.add_child(rope)

func roped() -> bool:
	return rope != null

func cut() -> void:
	line = null
	hooked = null
	haul = Vector3.ZERO
	if is_instance_valid(rope):
		rope.queue_free()
	rope = null

# As long as you hold the trigger: whoever hangs on the bolt comes to you. If it's a wall, or too heavy, you go there.
func wind(delta: float) -> void:
	haul = Vector3.ZERO
	if not rope:
		return
	var there := is_instance_valid(line) and not line.is_queued_for_deletion()
	if there and line.stuck and not hooked and is_instance_valid(line.stuck_in):
		hooked = line.stuck_in
	var held := is_instance_valid(hooked) and not hooked.is_queued_for_deletion()
	if not there and not held or not has("winch") or not Input.is_action_pressed("shoot") or me.hands_full() or me.fall.helpless() or me.down or reeled > REELS.most:
		cut()
		return
	var hand: Vector3 = me.gun.global_transform * Vector3(-0.046, 0.022, -0.45)
	var end: Vector3 = line.global_position if there else hooked.parts[0].position if hooked.parts else hooked.middle()
	arena.stretch(rope, hand, end, 0.05)
	if there and not line.stuck:
		reel -= delta * 60
		return
	reeled += delta
	reel += delta * 26
	if int(reeled * 11) != int((reeled - delta) * 11):
		arena.play("spin", null, 1.5 + reeled * 0.15, 1)
	me.wrist.speed += Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.8))
	var e = hooked if held else null
	if e and not e.boss and not e.slams:
		var to: Vector3 = me.position - me.basis.z * 1.5 - e.position
		if Vector2(to.x, to.z).length() < 0.9:
			e.hurt(int(60 * sqrt(e.toughness(arena.wave))))
			arena.play("thud", e.position, 0.9, 3)
			me.shake = maxf(me.shake, 0.5)
			me.arms.speed += Vector3(0, -0.8, 1.4)
			cut()
			return
		if not e.parts: # off its feet, or off the wall
			arena.play("rip", e.position, 0.9, 2)
			e.launch(to, 12)
			me.arms.speed.z += 1.5
			return
		var fly := (to.normalized() * REELS.them + Vector3.UP * 1.2)
		e.toss = Vector3(to.x, 0, to.z).normalized() * REELS.them
		for b: RigidBody3D in e.parts:
			b.freeze = false
			b.sleeping = false
			b.linear_velocity = b.linear_velocity.lerp(fly, 0.35)
		return
	var way: Vector3 = end - (me.position + Vector3.UP * 1.1)
	stopped = stopped + delta if reeled > 0.15 and me.get_real_velocity().length() < REELS.you * 0.25 else 0.0
	if way.length() < 1.3 or stopped > 0.12:
		if way.length() < 2.6: # and over the edge of whatever it's in
			me.velocity = Vector3(me.velocity.x * 0.4, 4.5, me.velocity.z * 0.4)
		me.body.speed.y -= 1.2
		cut()
		return
	haul = way.normalized() * REELS.you * smoothstep(-0.05, 0.12, reeled)
	me.dodging = 0
	me.safe = maxf(me.safe, 0.1)

# --- Nails with current in them ---

func electrify(e, hurts: int) -> void:
	for l: Array in live:
		if is_same(l[0], e):
			l[1] = ARCS.lasts
			l[2] = maxi(l[2], hurts)
			return
	live.append([e, ARCS.lasts, hurts])
	if live.size() > ARCS.most:
		live.pop_front()
	next_arc = minf(next_arc, 0.06)

# It runs through everyone who has one, from each to the nearest, and the dead conduct as well.
func conduct(delta: float) -> void:
	live = live.filter(func(l: Array) -> bool: return is_instance_valid(l[0]) and not l[0].is_queued_for_deletion() and l[1] > 0)
	for l: Array in live:
		l[1] -= delta
	next_arc -= delta
	if next_arc > 0 or not live:
		return
	next_arc = ARCS.every * randf_range(0.7, 1.3)
	var done := []
	for l: Array in live:
		var from: Vector3 = chest(l[0])
		var to: Array = []
		var best: float = ARCS.reach
		for other: Array in live:
			var far := from.distance_to(chest(other[0]))
			if not is_same(other[0], l[0]) and other not in done and far < best:
				best = far
				to = other
		done.append(l)
		if not to:
			if live.size() == 1: # nowhere to go
				spark(from, 3)
			continue
		arc(from, chest(to[0]))
		for one: Array in [l, to]:
			spark(chest(one[0]), 6)
			var e = one[0]
			if e.health > 0:
				e.slow = maxf(e.slow, 0.5)
				e.jolt = Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8), randf_range(-0.5, 0.5))
				e.hurt(one[2])
			for b: RigidBody3D in e.parts: # they dance
				if not b.freeze:
					b.sleeping = false
					b.apply_central_impulse((e.random_direction() * 2.4 + Vector3.UP * 1.2) * b.mass)

func chest(e: Node3D) -> Vector3:
	return e.parts[0].position if e.parts else e.middle()

func spark(at: Vector3, many: int, big := 0.04) -> void:
	var s = arena.burst(at, Color("9fe6ff"), many, big)
	s.shine = 3.5
	s.fastest = big * 125
	s.life = 0.35

# Crooked, and never the same way twice.
func arc(from: Vector3, to: Vector3, wide := 0.06, color := Color("8fdcff"), time := 0.11) -> void:
	var many := clampi(int(from.distance_to(to) / 0.9), 2, 9)
	var at := from
	for i in many:
		var next := from.lerp(to, (i + 1.0) / many)
		if i < many - 1:
			next += Vector3(randfn(0, 0.2), randfn(0, 0.2), randfn(0, 0.2))
		arena.tracer(at, next, color, wide * randf_range(0.6, 1.3), time, null, 0.02)
		at = next
	arena.play("gun_tesla", (from + to) / 2, randf_range(1.8, 2.3), -7)

# --- The coffin lid ---

# What gets through of a blow from there.
func blocks(damage: int, from: Vector3) -> int:
	var side := me.to_local(from) * Vector3(1, 0, 1)
	if not has("shield") or side.normalized().z > -0.35 or me.dash > 0.6 or me.weapon().has("away"):
		return damage
	battered = Vector3(randf_range(0.35, 0.6), randf_range(-0.3, 0.3), randf_range(-0.35, 0.35))
	me.shove.speed.z += 1.6
	me.kick.speed += Vector3(0.8, randf_range(-1, 1), randf_range(-1.5, 1.5))
	arena.play("splinter", null, randf_range(1.0, 1.3), -1)
	arena.play("shoulder", null, 1.2, 1)
	var chips = arena.burst(me.gun.global_transform * Vector3(-0.28, 0.0, -0.4), Color("6b4a2a"), 14, 0.035)
	chips.shine = 0
	chips.fastest = 4.0
	return maxi(int(damage * me.weapon().stats.shield), 1)

# --- The meat grinder ---

func grind(delta: float) -> void:
	next_cut -= delta
	if me.spinning < 0.55 or next_cut > 0:
		return
	next_cut = SAW.every
	var s: Dictionary = me.weapon().stats
	var way: Vector3 = -me.basis.z
	var found := false
	for e in me.in_front("enemies", SAW.reach) + me.in_front("bodies", SAW.reach):
		if e.rising > 0 or absf((e.position - me.position).dot(me.basis.x)) > 0.85:
			continue
		found = true
		var at: Vector3 = chest(e)
		arena.spray(at, (Vector3.UP * 0.9 + me.basis.x * randf_range(-0.9, 0.9) - way * 0.2).normalized(), 1.7)
		if e.pieces.size() > 1:
			var i: int = [0, 0, 1, 2, 3, 4, 5].pick_random()
			if not e.pieces[i].has("gone"):
				e.wound(i, Vector3(randf_range(-0.12, 0.12), randf_range(-0.15, 0.15), -0.08), 40)
				if e.is_limb(i) and randf() < 0.4 and not e.slams:
					e.sever(i, (Vector3.UP * 5 + me.basis.x * randf_range(-4, 4)))
					e.lose(i)
		if e.health > 0:
			e.hurt(int(s.damage * 1.3))
			if e.health > 0: # it's caught in them
				e.slow = 0.4
				e.attack = maxf(e.attack, 0.5)
				e.jolt = Vector3(randf_range(-0.6, 0.6), randf_range(-0.7, 0.7), randf_range(-0.5, 0.5))
		elif e.parts:
			e.shove(way * 2 + Vector3.UP * 2)
		break # one at a time, they're thick
	if found:
		me.shake = maxf(me.shake, 0.45)
		me.wrist.speed += Vector3(randfn(0, 1.6), randfn(0, 1.6), randfn(0, 2.2))
		arena.play("grind", null, randf_range(0.8, 1.2), 5)
		arena.play("gore", null, randf_range(0.8, 1.2), -2)
		arena.burst(me.gun.global_transform * Vector3(0, 0.1, -0.7), Color("ffc060"), 5)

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
		if s.has("live") and randf() < delta * 5:
			spark(gun.global_transform * Vector3(-0.01, 0.02, -0.42), 4, 0.008)
		if s.has("shield"):
			gun.get_node("lid").rotation = battered + Vector3(-me.wrist.at.x * 0.5, 0.12, me.wrist.at.z * 0.4)
		if gun.has_node("arm"): # stays with your chest, while the gun moves
			gun.get_node("arm").rotation = Vector3(me.wrist.at.x * -1.2 - me.arms.at.y * 2, me.wrist.at.y * -1.2, 0)
		if s.has("winch"):
			gun.get_node("reel").rotation.x = reel
		if s.has("burns") and s.has("flies") and gun.get_node("mag").visible and gun.get_node("mag").position.length() < 1.0 and randf() < delta * 22:
			arena.city.kaboom.flame(gun.get_node("mag").global_transform * Vector3(-0.026, 0.05, -1.04), 0.06, 3)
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
