extends RefCounted
# What attachments do while the player plays, beyond the numbers the attachments change (fits.gd has the list). player.gd calls `step` all the time,
# `pose` once the gun's own parts have moved, `loads` for each shot before the shot goes off, and `killed` for every enemy that dies.

const Arena := preload("res://game/arena.gd")
const Ice := preload("res://game/ice.gd")
const Armory := preload("res://game/armory.gd")
const Guns := preload("res://game/guns.gd")
const Chain := preload("res://game/chain.gd")
const Kit := preload("res://game/kit.gd")
const Lob := preload("res://game/lob.gd")
const Trail := preload("res://game/trail.gd")
const Deaths := preload("res://game/deaths.gd")
const HOT := 4.0 # seconds that cartridges out of the mystery box set an enemy on fire for
const EARSHOT := 16.0 # metres you hear the bell from
const STAB := {reach = 3.5, again = 0.3, stays = 14.0} # how far the spike goes, how often the spike runs an enemy through, and how long the blood stays on the spike
# Where the gun is as you stab: [when, where, turned]
const THRUST := [[0.08, Vector3(0.2, -0.2, -0.2), Vector3(0.05, 0.14, -0.15)], [0.14, Vector3(0.04, -0.12, -0.8), Vector3(0.02, 0.05, 0.55)], [0.23, Vector3(0.05, -0.11, -0.78), Vector3(0.05, 0.05, 1.25)], [0.36, Vector3(0.17, -0.2, -0.28), Vector3(-0.06, 0.1, 0.2)]]
const ASH := 5.5 # metres that an urn blows open
const TICK := 0.35 # seconds between two burns
const JUMPS := 3 # how often fire goes on from one to the next
const FUSE := 1.7
const ARCS := {reach = 7.5, every = 0.24, lasts = 8.0, most = 12}
const SAW := {reach = 2.3, every = 0.085}
const STONE := {lasts = 7.0, fast = 38.0, wide = 1.5}
const THROW := {out = 23.0, back = 29.0, wide = 1.75}
const TIED := {free = 0.12, most = 0.6} # radians the player can look away from the scythe while the scythe is out there: easily, and at all
const LINKS := 130
const SMOKE := 2.3 # metres
const ICE := {most = 26, wide = 2.8, again = 2.6} # patches, how big a patch gets, and seconds before an enemy can slip again
const REELS := {enemy = 17.0, you = 19.0, most = 3.0} # m/s, and seconds before the winch gives up

var me: CharacterBody3D
var arena: Node3D
var swing := Vector3.ZERO # of what hangs from the gun, and how fast
var swings := Vector3.ZERO
var fans := 0.0 # 0-1: your left hand is up at the hammer
var flick := false # this reload only turns the magazines over
var stabbed := 9.0 # seconds since the player last ran an enemy through
var lobbed := 9.0 # and since an urn went off
var clock := 0.0
var fires := [] # enemies that burn: [the enemy, seconds left, how much the fire hurts, when the fire hurts again, how often the fire has jumped]
var next_crackle := 0.0
var charges := [] # dynamite: [the bolt, where the bolt is, seconds left, what the blast does]
var line: Node3D # the bolt on the winch's rope
var hooked: Node3D # the enemy on the bolt. The bolt may break, but not the rope
var rope: MeshInstance3D
var reeled := 0.0 # seconds the winch has been pulling
var stopped := 0.0 # and how long the winch hasn't moved the player
var haul := Vector3.ZERO # how the winch moves the player
var reel := 0.0 # how far the reel has turned
var live := [] # enemies that have a nail with current inside: [the enemy, seconds left, how much the current hurts]
var next_arc := 0.0
var battered := Vector3.ZERO # how the lid is knocked about
var next_cut := 0.0
var jar := 0.0 # shots in the jar
var veers := 0.0 # which way the vane points, and how fast the vane turns
var veering := 0.0
var next_squeak := 0.0
var next_clink := 0.0
var saw_pitch := 0.0
var stone: Node3D # the stone that floats in front of the player, and once the stone is thrown:
var stone_for := 0.0
var flying := [] # stones on the way: [the stone, how fast, what the stone does, which enemies the stone hit, metres left]
var sickle: Node3D # the scythe, when the scythe is out there
var away := {} # and where the scythe is, which way the scythe goes, how far still, whether the scythe is coming back, which enemies the scythe cut
var links: MultiMeshInstance3D
var lobs := [] # urns in the air
var rope_end := Vector3.ZERO
var clouds := [] # of incense: [where, seconds left, how much the cloud hurts, when the cloud hurts again]
var glazed := [] # ice on the floor: [what the player sees, seconds left, how wide, whether a friend made the ice]
var slipped := {} # enemies that fell on the ice, and when

func _init(player: CharacterBody3D) -> void:
	me = player

# What attachments sound like, friends hear as well, from where the sound is.
func sound(what: String, at: Variant = null, pitch := 1.0, louder := 0.0) -> void:
	arena.play(what, at, pitch, louder)
	if arena.coop and not arena.quiet and not arena.apart and what != "deny" and (at == null or what not in arena.Coop.SPOKEN): # the sounds in SPOKEN tell friends already
		arena.coop.net.tell("heard", [what, at if at != null else me.position + Vector3.UP * 1.3, float(pitch), float(louder)])

func has(what: String) -> bool:
	return me.weapon().stats.has(what)

# From the hip, with the trigger held.
func fanning() -> bool:
	return has("fan") and me.aim < 0.3 and me.hands.size() == 1 and me.one.much <= 0

# Your left hand has something to do.
func busy() -> bool:
	return fans > 0

func step(delta: float) -> void:
	arena = me.arena
	clock += delta
	stabbed += delta
	lobbed += delta
	arena.only_here(burn.bind(delta))
	me.glutton.step(delta)
	me.bones.step(delta)
	fizz(delta)
	wind(delta)
	conduct(delta)
	battered = battered.lerp(Vector3.ZERO, 1 - exp(-delta * 9))
	carry_stone(delta)
	fly_stones(delta)
	reel_in(delta)
	smoke(delta)
	melt(delta)
	if not has("jar"):
		jar = 0
	var g: Dictionary = me.weapon()
	if g.has("away") or me.suit:
		return
	var spin: float = me.spinning if has("grinds") else 0.0
	if spin > 0.14 and saw_pitch <= 0.14:
		sound("saw_up")
	saw_pitch = spin
	if has("grinds"):
		grind(delta)
	if has("mills"):
		mill(delta)
	if has("thrown") and Input.is_action_just_pressed("aim") and not sickle and not me.hands_full() and me.drawn > 0.3 and me.blows.slash > me.blows.SLASH_TIMES[2]:
		throw_scythe(g)
	if has("bayonet"):
		g.bloody = maxf(g.get("bloody", 0.0) - delta, 0)
		charge()
	if Input.is_action_just_pressed("gadget") and not me.hands_full():
		use(g)
	if has("cursed"):
		var had: int = g.get("had", 0)
		if g.ammo > had and (g.get("black", 0) == 0 or g.ammo - had > 1): # nobody knows where the black cartridge ends up
			g.black = randi_range(1, g.ammo)
		g.had = g.ammo

# One shot, as the shot is about to go off, with the round already gone from the magazine. Returns what the shot can do.
func loads(g: Dictionary, s: Dictionary) -> Dictionary:
	swings += Vector3(randf_range(5, 9), 0, randf_range(-4, 4))
	if g.id == "glutton":
		s = me.glutton.loads(g, s)
	if s.has("tolls") and g.ammo == 0 and not me.endless:
		toll.call_deferred(s.tolls)
	if s.has("switch") and s.has("blast") and g.ammo % 3: # the blasts would be in the way of one another
		s = s.duplicate()
		s.erase("blast")
	if s.has("dragon"):
		breathe_fire(s)
	if s.has("storms"):
		g.volts = g.get("volts", 0) + 1
		if g.volts >= s.storms:
			g.volts = 0
			s = s.duplicate()
			s.sky = true
	if s.has("jar"):
		s = discharge(g, s)
	if s.has("smothers"):
		feathers(me.flash_mesh.global_position, 3)
	if s.has("cursed") and g.ammo + 1 == g.get("black", 0):
		g.black = 0
		g.had = g.ammo
		s = curse(s)
	g.burning = g.get("hot", 0) > 0 # cartridges out of the mystery box (reach.gd)
	if g.burning:
		g.hot -= 1
		s = s.duplicate()
		s.burns = maxf(s.get("burns", 0.0), HOT)
		s.glow = "ff6a1a"
		s.wide = maxf(s.get("wide", 0.02), 0.035)
	return s

# An enemy was hit, and has already been hurt.
func hits(hit: Dictionary, s: Dictionary) -> void:
	me.bones.hits(hit, s)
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
	me.glutton.killed(e)
	me.bones.killed()
	for g: Dictionary in me.guns:
		if g.stats.has("urn") and not g.has("away") and g.get("ash", 0) < g.stats.urn:
			g.ash = g.get("ash", 0) + 1
			gather(e.middle())
			if g.ash == g.stats.urn:
				sound("urn_full")
				me.kick.speed += Vector3(0.6, 0, 0.5)
				if not g.has("knows"): # once, so the player knows what the urn is for
					g.knows = true
					arena.hud.announce("THE URN IS FULL\nG fires the urn")

# What G does.
func use(g: Dictionary) -> void:
	if g.stats.has("stomach"):
		me.glutton.throws_up(g)
	if g.stats.has("rolls"):
		me.bones.rolls(g)
	if g.stats.has("wheel") and (arena.ropes.yanked > 0 or not arena.ropes.yanks()):
		sound("deny")
	if not g.stats.has("urn"):
		return
	if g.get("ash", 0) < g.stats.urn or lobbed < 0.5 or me.reloading > 0:
		sound("deny")
		return
	g.ash = 0
	launch()

# For the screen: [what the gauge says, how full the gauge is, and the key that sets the attachment off when the gauge is full, or "" if the attachment goes off alone].
func gauge() -> Array:
	var g: Dictionary = me.weapon()
	if g.stats.has("urn"):
		return ["URN", float(g.get("ash", 0)) / g.stats.urn, "G"]
	if g.stats.has("rolls"):
		return ["BONES", float(g.get("rolled", 0)) / me.bones.ROLLS, "G"]
	if g.stats.has("stomach"):
		return ["STOMACH", me.glutton.fed(g), "G"]
	if g.stats.has("wheel"):
		return ["WHEEL", 1 - clampf(arena.ropes.yanked / arena.ropes.YANKS, 0, 1), "G"]
	if g.stats.has("storms"):
		return ["VANE", float(g.get("volts", 0)) / (g.stats.storms - 1), ""]
	if g.stats.has("jar"):
		return ["JAR", jar / g.stats.jar, ""]
	return []

# --- Taped magazines ---

# How long this reload takes, as a share of the usual one.
func reloads(g: Dictionary) -> float:
	if g.id == "glutton":
		me.glutton.begins_reload()
	flick = g.stats.has("taped") and not g.get("turned", false)
	g.turned = flick
	return Guns.FITS[g.fit].quick if flick else 1.0

func tracks(id: String) -> Dictionary:
	if me.one.alone() and id == "pistol":
		return me.one.BELT
	if id == "glutton" and me.glutton.feasts():
		return me.glutton.FEAST
	return Guns.FITS.tape.reload if flick and has("taped") else Armory.MODELS[id].get("reload", {})

func events(id: String) -> Array:
	if me.one.alone() and id == "pistol":
		return me.one.EVENTS
	if id == "glutton" and me.glutton.feasts():
		return me.glutton.TEARS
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

# Takes where the gun would be, and returns where the gun goes.
func thrust(hip: Transform3D) -> Transform3D:
	var poses := [hip]
	for key: Array in THRUST:
		poses.append(Transform3D(Basis.from_euler(key[2]), key[1]))
	poses.append(hip)
	var times: Array = [0.0] + THRUST.map(func(key: Array) -> float: return key[0]) + [me.blows.BLOW_TIME]
	var n := 1
	while n < times.size() - 1 and me.blow > times[n]:
		n += 1
	var t := inverse_lerp(times[n - 1], times[n], me.blow)
	return poses[n - 1].interpolate_with(poses[n], t * t if n == 2 else smoothstep(0, 1, t))

# The enemy right in front of the spike, and the enemy behind that enemy.
func stab(tired: float) -> void:
	var found: Array = me.blows.in_front("enemies", STAB.reach).filter(func(e) -> bool: return (e.rising <= 0 or e.vaults) and e.is_ahead(me.position - me.basis.z * -0.4, -me.basis.z) and absf((e.position - me.position).dot(me.basis.x)) < 0.75)
	found.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(me.position) < b.position.distance_squared_to(me.position))
	for e in found.slice(0, 2):
		run_through(e, me.weapon().stats.bayonet * tired)
	if not found:
		for e in me.blows.in_front("bodies", STAB.reach): # the spike is good for the dead as well
			if e.rising <= 0:
				e.limp()
				e.shove(-me.basis.z * 5 + Vector3.UP * 2)
				e.wound(0, Vector3(randf_range(-0.1, 0.1), 0.05, -0.08), 60)
				me.weapon().bloody = STAB.stays
				me.shots.land("hit", 200)

func run_through(e, hurts: float) -> void:
	stabbed = 0
	me.weapon().bloody = STAB.stays
	if not e.boss:
		e.wound(0, Vector3(randf_range(-0.08, 0.08), randf_range(-0.05, 0.15), -0.1), 45)
	e.sliced = true # the spike makes a hole
	e.hurt(int(hurts * sqrt(e.toughness(arena.wave))))
	arena.spray(e.middle(), -me.basis.z, 2.4) # out of the enemy's back
	arena.spray(e.middle(), me.basis.z + Vector3.UP * 0.4, 0.8)
	if e.health > 0:
		e.stagger(-me.basis.z, 12)
	else:
		e.limp()
		e.shove(-me.basis.z * 8 + Vector3.UP * 2.5)
	arena.hud.hit_marker(false)
	sound("impale", null, 0.96)
	me.shots.land("hit", 200)
	me.rattle(0.7)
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

# What's left of an enemy the player has killed drifts over to the player.
func gather(from: Vector3) -> void:
	sound("ashes", null, randf_range(0.84, 1.17))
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
	var flying_urn := Lob.new()
	flying_urn.arena = arena
	flying_urn.add_child(thing("urn", "", arena))
	flying_urn.position = me.camera.global_transform * Vector3(0.1, -0.16, -0.75)
	flying_urn.rotation = me.gun.global_rotation
	flying_urn.velocity = me.aim_way() * 27 + Vector3.UP * 2.2
	flying_urn.spin = Vector3(-9, 0, 2)
	flying_urn.trail = Color("b0a898")
	flying_urn.lands = scatter
	arena.game.add_child(flying_urn)
	lobs.append(flying_urn)
	sound("clay_launch")
	me.recoil[0] = 1.0
	me.kick.speed += Vector3(3.6, randf_range(-1, 1), randf_range(-1.5, 1.5))
	me.shove.speed.z += 2.6
	me.body.speed.z += 0.8
	me.puff(me.camera.global_transform * Vector3(0.1, -0.14, -0.9), 16, 0.09)

# The urn breaks, and the ash inside is still hot. An enemy that lives through the blast can't see a thing.
func scatter(at: Vector3, _hit: Dictionary) -> void:
	arena.blast(at, ASH, int(420 * sqrt(maxf(1, arena.Enemy.toughness(arena.wave)))))
	sound("pottery", at)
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

# The enemy burns, and so does every enemy the burning enemy touches. hurts: each time, on top of whatever lit the fire.
func light(e, secs: float, hurts: int, jumped := 0) -> void:
	for f: Array in fires:
		if is_same(f[0], e):
			f[1] = maxf(f[1], secs)
			f[2] = maxi(f[2], hurts)
			return
	if e.rising > 0 or e.health <= 0:
		return
	arena.play("catch_fire", e.middle(), randf_range(0.84, 1.16), 0.0, e)
	fires.append([e, secs, hurts, TICK * randf_range(0.5, 1), jumped])
	arena.only_here(arena.city.kaboom.kindle.bind(e, secs * 1.8)) # every player's game lights the fire alone
	arena.only_here(arena.city.kaboom.flame.bind(e.middle(), 0.24, 12))
	e.cold = 0.0
	if e.skin and e.kind != "floater": # a floater has a light of the floater's own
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
		var on: Variant = e.pieces.pick_random().mesh if e.pieces.size() > 1 else null # a piece may have come off and gone by now
		var at: Vector3 = on.global_position if is_instance_valid(on) else e.position + Vector3.UP
		if randf() < delta * 26:
			arena.city.kaboom.flame(at, randf_range(0.14, 0.34), 5)
			if e.skin and e.health > 0 and e.cold <= 0 and e.kind != "floater":
				e.skin.emission_energy_multiplier = randf_range(0.1, 0.45)
		if next_crackle <= 0 and at.distance_to(me.position) < 14:
			next_crackle = randf_range(0.33, 0.92)
			if not is_instance_valid(arena.blaze.roar):
				arena.play("crackle", at, randf_range(0.81, 1.21), minf(fires.size() - 1, 5), e)
		if f[3] > 0:
			continue
		f[3] = TICK
		if f[2] <= 0 and e.health <= 0 and f[4] == 0 and e.pieces.size() >= e.own: # a friend's fire killed the enemy
			f[4] = 1
			f[1] = maxf(f[1], 3.0)
			e.blacken()
		arena.rest.scorched(e.position, 1.1)
		if f[2] <= 0 or e.health <= 0:
			continue
		for other in arena.near(e.position, 1.35):
			if f[4] < JUMPS and other != e and randf() < 0.3 and not fires.any(func(o: Array) -> bool: return is_same(o[0], other)):
				light(other, f[1] + 1.5, f[2], f[4] + 1)
		if e.health <= f[2] and Deaths.can_torch(e) and randf() < 0.6: # runs about in flames
			e.torch = true
			sound("charred", e.middle(), clampf(e.throat, 0.8, 1.05))
		e.sliced = true # the enemy doesn't burst
		e.hurt(f[2])
		if e.health <= 0:
			f[1] = maxf(f[1], 3.0)
			if e.pieces.size() >= e.own:
				e.blacken()
		elif not e.slams and randf() < 0.3:
			e.jolt = Vector3(randf_range(-0.5, 0.5), randf_range(-0.6, 0.6), randf_range(-0.4, 0.4))

# An arrow burning where the arrow stuck. The dead should not walk into the fire.
func smoulder(arrow: Node3D, delta: float) -> void:
	if randf() < delta * 18:
		arena.city.kaboom.flame(arrow.global_position, 0.13, 4)
	if arrow.stuck_in == null and Engine.get_physics_frames() % 10 == 0:
		arena.rest.scorched(arrow.global_position, 1.0)
		for e in arena.near(arrow.global_position + Vector3.DOWN * 0.5, 1.3):
			light(e, arrow.stats.burns, maxi(int(arrow.stats.damage * 0.12), 1))

# A tongue of fire, seven metres long. The pellets are only part of the shot.
func breathe_fire(s: Dictionary) -> void:
	for far: float in [1.5, 3.0, 4.5, 6.0]:
		arena.rest.scorched(me.camera.global_position + me.aim_way() * far, 0.4 + far * 0.25, 0.4)
	for e in me.blows.in_front("enemies", 7.0):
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
	sound("dragon_breath")
	for spot in 2: # and what falls out of the fire burns on the floor for a moment
		var on: Vector3 = me.position + Vector3(way.x, 0, way.z).normalized() * randf_range(3, 7) + me.basis.x * randf_range(-1, 1)
		me.soon(0.25 + spot * 0.1, func() -> void: arena.city.kaboom.flame(on + Vector3.UP * 0.1, 0.18, 9))

# --- Dynamite ---

func lay(bolt: Node3D, s: Dictionary) -> void:
	charges.append([bolt, bolt.global_position, FUSE * randf_range(0.9, 1.1), s])
	sound("wick", bolt.global_position)

func fizz(delta: float) -> void:
	for c: Array in charges.duplicate():
		if is_instance_valid(c[0]) and not c[0].is_queued_for_deletion():
			c[1] = c[0].global_transform * Vector3(0, 0, 0.3)
		c[2] -= delta
		var spark = arena.burst(c[1], Color("ffd070"), 2, 0.03)
		spark.fastest = 3.5
		spark.life = 0.35
		# Sparks get closer together near the charge.
		if int(c[2] * (14 - c[2] * 2.6)) != int((c[2] + delta) * (14 - (c[2] + delta) * 2.6)):
			sound("fizzing", c[1], 1.54 - c[2] * 0.47)
		if c[2] <= 0:
			charges.erase(c)
			arena.blast(c[1], c[3].tnt, c[3].damage)
			Arena.rid(c[0])

# --- Crow feathers ---

# Turns an arrow towards the head the arrow is nearest to pointing at. The arrow goes on to the next head once the arrow is through.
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
	if arrow.from_friend:
		return
	var black = arena.burst(arrow.position, Color("0c0c12"), 1, 0.05)
	black.shine = 0
	black.fastest = 0.7
	black.gravity = -0.6
	black.life = 0.8

# --- The winch ---

func pay_out(bolt: Node3D) -> void:
	sound("payout")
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
	Arena.rid(rope)
	rope = null

# As long as the player holds the trigger: the enemy that hangs on the bolt comes to the player. If the bolt is in a wall, or in a boss that is too heavy, the player goes there.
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
	var hand: Vector3 = me.gun.global_transform * REEL
	var end: Vector3 = line.global_position if there else hooked.parts[0].position if hooked.parts else hooked.middle()
	arena.stretch(rope, hand, end, 0.05)
	rope_end = end
	if there and not line.stuck:
		reel -= delta * 60
		return
	if reeled == 0:
		sound("cable_snap", end)
	reeled += delta
	reel += delta * 26
	if int(reeled * 11) != int((reeled - delta) * 11):
		sound("hauling", null, 0.86 + reeled * 0.15)
	me.wrist.speed += Vector3(randfn(0, 0.5), randfn(0, 0.5), randfn(0, 0.8))
	var e = hooked if held else null
	if e and not e.boss and not e.slams:
		var to: Vector3 = me.position - me.basis.z * 1.5 - e.position
		if Vector2(to.x, to.z).length() < 0.9:
			e.hurt(int(60 * sqrt(e.toughness(arena.wave))))
			sound("rope_slam", e.position)
			me.rattle(0.5)
			me.arms.speed += Vector3(0, -0.8, 1.4)
			cut()
			return
		if not e.parts: # off the enemy's feet, or off the wall
			sound("wrench", e.position)
			e.launch(to, 12)
			me.arms.speed.z += 1.5
			return
		var fly := (to.normalized() * REELS.enemy + Vector3.UP * 1.2)
		e.toss = Vector3(to.x, 0, to.z).normalized() * REELS.enemy
		for b: RigidBody3D in e.parts:
			b.freeze = false
			b.sleeping = false
			b.linear_velocity = b.linear_velocity.lerp(fly, 0.35)
		return
	var way: Vector3 = end - (me.position + Vector3.UP * 1.1)
	stopped = stopped + delta if reeled > 0.15 and me.get_real_velocity().length() < REELS.you * 0.25 else 0.0
	if way.length() < 1.3 or stopped > 0.12:
		if way.length() < 2.6: # and over the edge of whatever the bolt is in
			me.velocity = Vector3(me.velocity.x * 0.4, 4.5, me.velocity.z * 0.4)
		me.body.speed.y -= 1.2
		cut()
		return
	haul = way.normalized() * REELS.you * smoothstep(-0.05, 0.12, reeled)
	me.dodging = 0
	me.safe = maxf(me.safe, 0.1)

# --- Nails with current inside ---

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

# The current runs through every enemy with a nail, from each to the nearest, and the dead conduct as well.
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
			for b: RigidBody3D in e.parts: # the parts dance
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
	sound("mains", (from + to) / 2, randf_range(0.92, 1.09))

# --- The coffin lid ---

# What gets through of a blow from there.
func blocks(damage: int, from: Vector3) -> int:
	var side := me.to_local(from) * Vector3(1, 0, 1)
	if not has("shield") or side.normalized().z > -0.35 or me.dash > 0.6 or me.weapon().has("away"):
		return damage
	battered = Vector3(randf_range(0.35, 0.6), randf_range(-0.3, 0.3), randf_range(-0.35, 0.35))
	me.shove.speed.z += 1.6
	me.kick.speed += Vector3(0.8, randf_range(-1, 1), randf_range(-1.5, 1.5))
	sound("boards", null, randf_range(0.86, 1.12))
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
	for e in me.blows.in_front("enemies", SAW.reach) + me.blows.in_front("bodies", SAW.reach):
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
			if e.health > 0: # the enemy is caught in the saw
				e.slow = 0.4
				e.attack = maxf(e.attack, 0.5)
				e.jolt = Vector3(randf_range(-0.6, 0.6), randf_range(-0.7, 0.7), randf_range(-0.5, 0.5))
		elif e.parts:
			e.shove(way * 2 + Vector3.UP * 2)
		break # one enemy at a time, because bodies are thick
	if found:
		me.rattle(0.45)
		me.wrist.speed += Vector3(randfn(0, 1.6), randfn(0, 1.6), randfn(0, 2.2))
		sound("shred", null, randf_range(0.83, 1.11))
		arena.burst(me.gun.global_transform * Vector3(0, 0.1, -0.7), Color("ffc060"), 5)

# --- The weather vane ---

# The real thing, all the way down from the clouds.
func strike_down(at: Vector3, s: Dictionary) -> void:
	var under: Dictionary = arena.ray(at + Vector3.UP, at + Vector3.DOWN * 6, Arena.SOLID)
	if under:
		at = under.position
	arena.city.lightning(at)
	if arena.coop:
		arena.coop.net.tell("sky", [at, false])
	sound("lightning", at)
	arena.blast(at + Vector3.UP * 0.6, 5.5, s.damage * 2)
	spark(at + Vector3.UP * 0.4, 50, 0.09)
	for e in arena.near(at, 4):
		light(e, 3.0, maxi(int(s.damage * 0.06), 1))
	me.rattle(1.5)
	veering += 30

# --- The jar ---

func charge_up(most: int, delta: float) -> void:
	var before := int(jar)
	jar = minf(maxf(jar, 1.0) + delta / 0.4, most)
	if int(jar) != before:
		sound("jar_full" if jar >= most else "jar_step", null, 0.72 + jar * 0.13, -7 + jar * 1.7)
		me.kick.speed += Vector3(0.3, randf_range(-0.5, 0.5), 0) * jar

func discharge(g: Dictionary, s: Dictionary) -> Dictionary:
	var many := clampi(int(jar), 1, g.ammo + 1)
	jar = 0
	if many == 1:
		return s
	if not me.endless:
		g.ammo -= many - 1
	s = s.duplicate()
	s.damage = int(s.damage * pow(many, 1.25))
	s.chain += 4 * (many - 1)
	s.wide = 0.07 * many
	me.rattle(0.25 * many)
	me.kick.speed += Vector3(1.1, 0, randf_range(-1, 1)) * many
	me.shove.speed.z += 0.7 * many
	spark(me.flash_mesh.global_position, 10 * many, 0.02)
	sound("discharge", null, 0.94, -5 + many * 1.7)
	return s

# Black and smoking.
func fry(e) -> void:
	if e.pieces.size() < e.own or e.boss:
		return
	arena.later.append([e.get_instance_id(), "blacken", []])
	var fumes = arena.burst(chest(e), Color("2a2622"), 5, 0.13)
	fumes.shine = 0
	fumes.direction = Vector3.UP
	fumes.fastest = 1.2
	fumes.gravity = -0.4
	fumes.life = 1.6
	fumes.shrinks = true

# --- The bone mill ---

const GRINDS := 20 # cuts a warhead takes, which is a second and a half: enough to see what you're doing

func mill(delta: float) -> void:
	next_cut -= delta
	if next_cut > 0 or not me.caught:
		return
	next_cut = 0.07 # one enemy after another, in turn
	var up: Array = me.caught.filter(func(e) -> bool: return is_instance_valid(e) and e.held > 0)
	if not up:
		return
	var e = up[int(clock / 0.07) % up.size()]
	if not e is Arena.Enemy: # a warhead. The saw grinds on the warhead just the same, until the warhead has had enough
		spark(e.position + Vector3(randfn(0, 0.15), randfn(0, 0.15), randfn(0, 0.15)), 16, 0.05)
		var depth := clampf(float(e.get_meta("ground", 0)) / GRINDS, 0, 1)
		if depth < 1:
			sound("mill_steel", e.position, lerpf(0.69, 1.57, depth), lerpf(-6, 2, depth))
		else:
			sound("cut_through", e.position)
		e.set_meta("ground", e.get_meta("ground", 0) + 1)
		if e.get_meta("ground") > GRINDS:
			e.shot()
		return
	var hurts := int(me.weapon().stats.damage * 0.3)
	arena.spray(chest(e), e.random_direction(), 1.6)
	if e.pieces.size() > 1:
		var i: int = [0, 1, 2, 3, 4, 5].pick_random()
		if not e.pieces[i].has("gone"):
			e.wound(i, Vector3(randf_range(-0.12, 0.12), randf_range(-0.15, 0.15), randf_range(-0.1, 0.1)), 35)
			if e.is_limb(i) and randf() < 0.35:
				e.sever(i, e.random_direction() * 5)
				e.lose(i)
	if e.health > 0:
		e.sliced = true
		e.hurt(hurts)
	sound("grind_bone", chest(e), randf_range(0.81, 1.14))

# --- The gravestone ---

func tear_out(at: Vector3) -> void:
	var under: Dictionary = arena.ray(at + Vector3.UP * 1.5, at + Vector3.DOWN * 8, Arena.SOLID)
	var from: Vector3 = under.position if under else me.position - me.basis.z * 4
	if from.distance_to(me.position) > 9:
		from = me.position - me.basis.z * 5
	stone = thing("stone", "", arena)
	stone.physics_interpolation_mode = Arena.GLIDES
	arena.game.add_child(stone)
	stone.position = from + Vector3.DOWN * 0.9
	stone_for = 0
	arena.dig(from + Vector3.UP * 0.1, 1.2)
	sound("roots", from)
	me.rattle(0.6)

func drop_stone() -> void:
	if stone:
		arena.dig(stone.position, 0.5)
		stone.queue_free()
	stone = null

func carry_stone(delta: float) -> void:
	if not stone:
		return
	if int(stone_for * 0.72) != int((stone_for + delta) * 0.72):
		arena.play("burden", stone.position, randf_range(0.72, 0.94), -3, stone)
	stone_for += delta
	if not has("stone") or stone_for > STONE.lasts or me.weapon().has("away") or me.hands_full():
		drop_stone()
		return
	var to: Vector3 = me.camera.global_position + me.aim_way() * 3.3 + Vector3.UP * (sin(clock * 2.1) * 0.08 - 0.1)
	stone.position = stone.position.lerp(to, 1 - exp(-delta * 7 * smoothstep(0, 0.5, stone_for)))
	stone.rotation = Vector3(sin(clock * 1.7) * 0.16, me.rotation.y + sin(clock * 1.1) * 0.35, sin(clock * 1.4) * 0.14)
	if randf() < delta * 14:
		var earth = arena.burst(stone.position + Vector3.DOWN * 0.7, Color("3a2818"), 2, 0.05)
		earth.shine = 0
		earth.fastest = 0.6

func hurl_stone(s: Dictionary) -> void:
	flying.append([stone, me.aim_way() * STONE.fast + Vector3.UP * 0.8, s.damage * 2, [], 60.0])
	stone = null
	sound("fling_stone")
	me.rattle(0.7)

func fly_stones(delta: float) -> void:
	for f: Array in flying.duplicate():
		var flying_stone: Node3D = f[0]
		f[1] += Vector3.DOWN * 5 * delta
		f[4] -= f[1].length() * delta
		flying_stone.rotation += Vector3(-11, 1.5, 0.8) * delta
		var way: Vector3 = f[1].normalized()
		var to: Vector3 = flying_stone.position + f[1] * delta
		for e in arena.near(flying_stone.position + Vector3.DOWN * 0.9, STONE.wide) + arena.near(flying_stone.position + Vector3.DOWN * 0.9, STONE.wide, "bodies"):
			if e in f[3] or e.rising > 0:
				continue
			f[3].append(e)
			e.hurt(f[2])
			sound("monument_hit", e.position)
			arena.spray(chest(e), way, 2.4)
			if e.health > 0 or e.parts or e.dying > 0:
				e.launch(way, 24)
			break # the next one in the next step
		var hit: Dictionary = arena.ray(flying_stone.position, to + way * 0.4, Arena.WORLD)
		if hit or f[4] <= 0:
			flying.erase(f)
			if hit:
				break_stone(hit, way, f[2])
			flying_stone.queue_free()
			continue
		flying_stone.position = to

func break_stone(hit: Dictionary, way: Vector3, hurts: int) -> void:
	var at: Vector3 = hit.position + hit.normal * 0.3
	arena.blast(at, 3.6, hurts / 2, false)
	arena.holes.shot(hit.position, 1.0, way)
	sound("granite", at)
	arena.mark(hit.position + hit.normal * 0.02, hit.normal, 1.5, Arena.SOOT, 1)
	rubble(arena, at, way.bounce(hit.normal))
	if arena.coop:
		arena.coop.net.tell("rubble", [at, way.bounce(hit.normal)])
	for k in 2:
		var dust = arena.burst(at, [Color("8a8c84"), Color("4a4d48")][k], 30, [0.09, 0.34][k])
		dust.shine = 0
		dust.direction = hit.normal
		dust.spread = 75
		dust.fastest = [8.0, 4.0][k]
		dust.damping = [0.0, 2.5][k]
		dust.life = [0.9, 1.7][k]
		dust.gravity = [1.0, 0.05][k]
		dust.shrinks = true
	me.rattle(1.2 - at.distance_to(me.position) * 0.05)

static func rubble(arena: Node3D, at: Vector3, out: Vector3) -> void:
	for k in 7:
		var piece := Arena.mesh_box(Vector3(randf_range(0.14, 0.4), randf_range(0.12, 0.34), 0.2), arena.loose_stone)
		arena.game.add_child(piece)
		piece.global_position = at + Vector3(randfn(0, 0.2), randfn(0, 0.2), randfn(0, 0.2))
		arena.toss(piece, (out.limit_length(1) + Vector3(randfn(0, 0.5), randf_range(0.3, 1), randfn(0, 0.5))) * randf_range(2.5, 6), "")
		piece.queue_free()

# --- The scythe on the chain ---

func throw_scythe(g: Dictionary) -> void:
	sickle = thing("sickle", "scythe %d %d" % [g.level, Guns.FITS.keys().find(g.fit) + 1], arena)
	sickle.physics_interpolation_mode = Arena.GLIDES
	arena.game.add_child(sickle)
	away = {at = me.camera.global_transform * Vector3(0.25, -0.25, -0.8), way = me.aim_way(), faces = Vector2(me.rotation.y, me.camera.rotation.x), left = g.stats.thrown, back = false, done = [], turn = 0.0, tilt = randf_range(-0.25, 0.25)}
	links = sickle.get_node("links")
	me.blows.combo = -1
	me.arms.speed += Vector3(-1.4, 0.4, -4.5)
	me.wrist.speed += Vector3(-2, 5, -3)
	me.body.speed.z -= 1.3
	sound("chain_out")
	reel_in(0.0)

# The player's arm is on the other end of that chain, so the player looks about where the scythe is until the scythe is back (the user: turning right round
# with the scythe out there isn't real, and isn't fair). turn: how far the mouse wants to turn the player. Returns how far the mouse does.
func ties(turn: Vector2) -> Vector2:
	if not sickle:
		return turn
	var off := Vector2(angle_difference(away.faces.x, me.rotation.y), angle_difference(away.faces.y, me.camera.rotation.x))
	var gets := turn
	for i in 2:
		var wants := off[i] - turn[i]
		if absf(wants) > absf(off[i]) or wants * off[i] < 0: # away from the scythe
			var most := maxf(TIED.most, absf(off[i]) * float(wants * off[i] > 0))
			gets[i] = off[i] - clampf(off[i] - turn[i] * (1 - smoothstep(TIED.free, TIED.most, absf(off[i])) * 0.9), -most, most)
	var held := (turn - gets).limit_length(0.12) # the chain pulls at your hand instead
	if held.length_squared() > 0.000009 and Time.get_ticks_msec() - arena.heard.get("links_taut", -1000) > 320:
		arena.play("links_taut", null, 0.9 + held.length() * 2)
	me.wrist.speed += Vector3(held.y, held.x, 0) * 9
	me.arms.speed += Vector3(-held.x, held.y, 0) * 3
	return gets

func caught_scythe(gently := true) -> void:
	sickle.queue_free()
	sickle = null
	links = null
	if gently: # the scythe comes in hard
		me.blows.slash = 9.0
		me.cooldown = 0.15
		me.arms.speed += Vector3(0.8, 0.6, 3.4)
		me.wrist.speed += Vector3(2.5, -2.5, 2)
		me.body.speed.z += 0.9
		me.rattle(0.35)
		sound("catch_chain")

func reel_in(delta: float) -> void:
	if not sickle:
		return
	if not has("thrown") or me.hands_full() or me.down:
		caught_scythe(false)
		return
	var s: Dictionary = me.weapon().stats
	var hand: Vector3 = me.gun.global_transform * me.hands[0].get_node("right").position
	var way: Vector3 = away.way
	if away.back:
		way = (hand - away.at).normalized()
		if away.at.distance_to(hand) < 1.1:
			caught_scythe()
			return
	var fast: float = THROW.back if away.back else THROW.out * lerpf(0.45, 1.0, clampf(away.left / 4, 0, 1)) # hangs in the air for a moment
	var hit: Dictionary = arena.ray(away.at, away.at + way * (fast * delta + 0.5), Arena.WORLD) if not away.back else {}
	arena.pierce(away.at, away.at + way * (fast * delta + 0.3)) # the thrown blade breaks glass, too
	away.at += way * fast * delta
	away.left -= fast * delta
	var off: Vector3 = away.at - me.camera.global_position
	var flat := Vector2(off.x, off.z).length()
	if flat > 2.5: # closer, the player's hand alone would turn the scythe
		away.faces = Vector2(lerp_angle(away.faces.x, atan2(-off.x, -off.z), 1 - exp(-delta * 9)), lerpf(away.faces.y, atan2(off.y, flat), 1 - exp(-delta * 9)))
	if not away.back and (hit or away.left <= 0):
		away.back = true
		away.done = [] # and once more on the way home
		if hit:
			arena.burst(hit.position, Color("ffc060"), 30, 0.03)
			sound("blade_hit", hit.position)
	away.turn += delta * 21
	var up := Vector3.UP.rotated(me.camera.global_basis.z, away.tilt)
	sickle.transform = Transform3D(Basis(up, away.turn), away.at)
	if int(away.turn / PI) != int((away.turn - delta * 21) / PI):
		sound("blade_turn", away.at, 1.19 if away.back else 0.94, 3 if away.back else 0)
	for w: Node3D in me.get_tree().get_nodes_in_group("warheads"):
		if w.position.distance_to(away.at) < THROW.wide:
			me.blows.cuts_bomb(w)
	if Engine.get_physics_frames() % 2 == 0:
		for e in arena.near(away.at + Vector3.DOWN * 1.1, THROW.wide) + arena.near(away.at + Vector3.DOWN * 1.1, THROW.wide, "bodies"):
			if e not in away.done:
				away.done.append(e)
				me.blows.cut_down(e, s, up, sickle.global_basis.x)
				break
	hang_chain(links.multimesh, hand, away.at, 0.35 if not away.back else 0.08, clock)

# From a hand to what's on the end of the chain. sags: how many metres.
static func hang_chain(on: MultiMesh, from: Vector3, to: Vector3, sags: float, clock: float) -> void:
	var far := from.distance_to(to)
	var many := clampi(int(far / 0.12), 1, LINKS)
	var had := on.visible_instance_count
	on.visible_instance_count = many
	for i in many:
		var u := (i + 0.5) / many
		var at := from.lerp(to, u) + Vector3.DOWN * sags * 4 * u * (1 - u) + Vector3(sin(u * 17 + clock * 30), cos(u * 13 + clock * 26), 0) * 0.035
		var along := (to - from).normalized() + Vector3.DOWN * sags * 4 * (1 - 2 * u) / maxf(far, 0.5)
		on.set_instance_transform(i, Transform3D(Basis.looking_at(along, Vector3.UP if absf(along.normalized().y) < 0.98 else Vector3.RIGHT) * Basis(Vector3.BACK, PI / 2 * (i % 2)).scaled_local(Vector3.ONE * 0.45), at))
		if i >= had: # a link that has just come out
			on.reset_instance_physics_interpolation(i)

# --- Incense ---

func swung(s: Dictionary) -> void:
	swings += Vector3(randf_range(-14, 14), 0, randf_range(-14, 14))
	if not s.has("incense"):
		return
	clouds.append([me.position - me.basis.z * 2.1, s.incense, maxi(int(s.damage * 0.07), 1), 0.2])
	if clouds.size() > 5:
		clouds.pop_front()
	sound("censer")

func smoke(delta: float) -> void:
	for c: Array in clouds.duplicate():
		c[1] -= delta
		c[3] -= delta
		if c[1] <= 0:
			clouds.erase(c)
			continue
		if randf() < delta * 11 * clampf(c[1], 0.3, 1):
			var puffs = arena.burst(c[0] + Vector3(randf_range(-1.3, 1.3), randf_range(0.1, 1.3), randf_range(-1.3, 1.3)), [Color("5d5570"), Color("7a7290"), Color("3a3446")].pick_random(), 3, randf_range(0.1, 0.27))
			puffs.shine = 0
			puffs.direction = Vector3.UP
			puffs.spread = 80
			puffs.slowest = 0.15
			puffs.fastest = 0.7
			puffs.gravity = -0.05
			puffs.life = 1.9
			puffs.smallest = 0.5
			puffs.shrinks = true
		if c[3] > 0:
			continue
		c[3] = 0.4
		for e in arena.near(c[0], SMOKE):
			if e.rising > 0:
				continue
			e.slow = maxf(e.slow, 0.8)
			e.lose_track(0.9)
			e.hurt(c[2])
			if randf() < 0.4 and e.health > 0: # doubled up, coughing
				sound("smoked", e.middle(), e.throat)
				e.jolt = Vector3(-0.8, randf_range(-0.3, 0.3), 0)

# --- Snow ---

func blizzard(s: Dictionary) -> void:
	var from: Vector3 = me.camera.global_position
	var way: Vector3 = me.aim_way()
	for e in arena.near(me.position, s.cone):
		var off: Vector3 = chest(e) - from
		if way.angle_to(off) > (0.5 if off.length() > 2.5 else 0.9) or arena.ray(from, chest(e), Arena.WORLD):
			continue
		if e.frozen > 0:
			if me.held_for < 0.1:
				e.hurt(1)
			continue
		e.chill(s.chill * lerpf(0.75, 0.3, off.length() / s.cone), s.damage, s.shatter)
	var at: Vector3 = me.flash_mesh.global_position
	for k in 3:
		var flakes = arena.burst(at + way * 0.2, [Color("f2fbff"), Color("c4e6f4"), Color("9fcfe4")][k], [10, 7, 4][k], [0.03, 0.07, 0.15][k])
		flakes.shine = [1.2, 0.7, 0.0][k]
		flakes.direction = way
		flakes.spread = 30
		flakes.slowest = 6
		flakes.fastest = [19, 16, 12][k]
		flakes.damping = [11, 11, 9][k]
		flakes.gravity = 0.12
		flakes.life = [1.1, 0.8, 0.7][k]
		flakes.smallest = 0.4
		flakes.shrinks = k > 0

# --- Black ice ---

# `from_friend`: a friend made the ice. The player and the friend both slide on the ice, but only on the friend's machine does the ice trip enemies.
func glaze(at: Vector3, secs: float, from_friend := false) -> void:
	if arena.coop and not from_friend:
		arena.coop.net.tell("ice", [at, secs])
	for g: Array in glazed:
		if is_instance_valid(g[0]) and g[0].position.distance_to(at) < g[2] * 0.42: # the ice goes with the floor the ice is on
			g[1] = secs
			g[3] = g[3] and from_friend
			g[2] = minf(g[2] + 0.22, ICE.wide)
			return
	var sheet := Ice.new(arena)
	arena.level.add_child(sheet)
	sheet.global_position = at + Vector3.UP * 0.004
	sheet.rotation.y = randf() * TAU
	glazed.append([sheet, secs, 1.2, from_friend])
	if glazed.size() > ICE.most:
		var old: Variant = glazed.pop_front()[0]
		Arena.rid(old)
	sound("glaze", at)

func melt(delta: float) -> void:
	for g: Array in glazed.duplicate():
		if not is_instance_valid(g[0]):
			glazed.erase(g)
			continue
		g[1] -= delta
		if g[1] <= 0:
			g[0].queue_free()
			glazed.erase(g)
			continue
		var wide: float = g[2] * smoothstep(0, 2.5, g[1])
		g[0].grow(lerpf(g[0].wide, wide, 0.2))
		if randf() < delta * 0.8 and not g[3]:
			spark(g[0].global_position + Vector3(randf_range(-0.5, 0.5) * wide, 0.05, randf_range(-0.5, 0.5) * wide), 1, 0.015)
	if not glazed or Engine.get_physics_frames() % 4:
		return
	for e in me.get_tree().get_nodes_in_group("enemies"):
		if e.rising > 0 or e.parts or e.crawling or e.boss or e.pieces.size() < 11 or e.frozen > 0 or e.lives_here() and not e.is_on_floor() or clock - slipped.get(e.get_instance_id(), -9.0) < ICE.again or not on_ice(e.position, true):
			continue
		slipped[e.get_instance_id()] = clock
		var way: Vector3 = e.velocity if e.velocity.length() > 0.3 else -e.basis.z
		sound("skid", e.position, randf_range(0.91, 1.1))
		if e.slams: # a brute goes down on nothing, but the brute slides
			e.stagger(way, 13)
			continue
		e.launch(way, 5) # the enemy's feet go first
		for i: int in [2, 4, 7, 9]:
			var leg: RigidBody3D = e.pieces[i].get("part")
			if leg:
				leg.linear_velocity += way.normalized() * 5 + Vector3.UP * 2.5
		sound("ice_fall", e.position)
		var chips = arena.burst(e.position + Vector3.UP * 0.05, Color("cfeefa"), 16, 0.035)
		chips.direction = Vector3.UP
		chips.fastest = 4.5

func on_ice(at: Vector3, only_yours := false) -> bool:
	return glazed.any(func(g: Array) -> bool: return is_instance_valid(g[0]) and not (only_yours and g[3]) and absf(g[0].global_position.y - at.y) < 0.5 and Vector2(g[0].global_position.x - at.x, g[0].global_position.z - at.z).length() < g[0].wide * 0.5)

# --- What friends see of the attachments ---

const REEL := Vector3(-0.046, 0.022, -0.45) # where the rope leaves the winch

# Everything of the player's in the air: [what, which one, where].
func in_air() -> Array:
	var all := []
	if sickle:
		all.append(["sickle", sickle.get_instance_id(), sickle.global_transform])
	for flying_stone: Node3D in ([stone] if stone else []) + flying.map(func(f: Array) -> Node3D: return f[0]):
		all.append(["stone", flying_stone.get_instance_id(), flying_stone.global_transform])
	lobs = lobs.filter(func(l: Variant) -> bool: return is_instance_valid(l) and not l.is_queued_for_deletion())
	for l: Node3D in lobs:
		all.append(["urn", l.get_instance_id(), l.global_transform])
	for m: Dictionary in me.glutton.snack:
		if is_instance_valid(m.on):
			all.append(["meat", m.on.get_instance_id(), m.on.global_transform])
	if rope and rope.visible:
		all.append(["rope", rope.get_instance_id(), Transform3D(Basis.IDENTITY, rope_end)])
	return all

# A flying part, for friends who see the part. held: which gun the part comes from, the gun's level and what's fitted to the gun, as mate.gd writes `held`.
static func thing(what: String, held: String, arena: Node3D) -> Node3D:
	var root := Node3D.new()
	match what:
		"sickle":
			var level := clampi(int(held.get_slice(" ", 1)), 0, Guns.MAX_LEVEL)
			var fit := "tether" if held.begins_with("scythe") else ""
			var blade := Guns.model("scythe", level, false, fit)
			blade.position = Vector3(0.22, 0, 0.72) # so the scythe turns around the end of the handle
			root.add_child(blade)
			root.add_child(Trail.behind(root, blade.position + Trail.SCYTHE, "steel", {wide = 0.24, lasts = 0.25, paint = Guns.make("scythe", level).stats.glow}))
			var chain := MultiMeshInstance3D.new()
			chain.name = "links"
			chain.top_level = true
			chain.multimesh = Chain.copies(LINKS, Color(Guns.make("scythe", level).stats.glow))
			chain.multimesh.visible_instance_count = 0
			root.add_child(chain)
		"hand":
			root.free()
			return preload("res://game/lefty.gd").look()
		"stone":
			for part: Array in [[Vector3(0.95, 1.05, 0.24), Vector3(0, 0, 0), arena.loose_stone], [Vector3(0.72, 0.18, 0.24), Vector3(0, 0.6, 0), arena.loose_stone], [Vector3(0.42, 0.12, 0.24), Vector3(0, 0.74, 0), arena.loose_stone], [Vector3(0.1, 0.5, 0.02), Vector3(0, 0.16, 0.125), arena.pit], [Vector3(0.34, 0.1, 0.02), Vector3(0, 0.24, 0.125), arena.pit], [Vector3(0.1, 0.5, 0.02), Vector3(0, 0.16, -0.125), arena.pit], [Vector3(0.34, 0.1, 0.02), Vector3(0, 0.24, -0.125), arena.pit],
				[Vector3(1.05, 0.3, 0.42), Vector3(0, -0.6, 0), arena.dirt], [Vector3(0.6, 0.24, 0.5), Vector3(0.1, -0.78, 0.02), arena.mud]]:
				root.add_child(Arena.mesh_box(part[0], part[2], part[1]))
			Arena.merge(root)
		"urn":
			for n: String in ["urn", "ash"]:
				root.add_child(Armory.shown(Guns.meshes("urn", 0)[n]))
		"meat":
			root.add_child(Arena.mesh_box(Vector3(0.09, 0.07, 0.11), Arena.matte(Color("8a1f1a"))))
		"rocket":
			root.free()
			return Kit.Gunship.rocket()
		"mark":
			var m := MeshInstance3D.new()
			m.mesh = Kit.Dart.made.mark
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(m)
		"rope":
			var line := Arena.mesh_box(Vector3(0.018, 0.018, 1), Arena.matte(Color("34383e")))
			line.top_level = true
			root.add_child(line)
	return root

# --- The bell ---

# All enemies stop and turn to the bell. Just long enough to reload.
func toll(secs: float) -> void:
	swings += Vector3(26, 0, 12)
	next_clink = clock + secs
	sound("coffin_bell")
	me.rattle(0.5)
	me.kick.speed += Vector3(1.0, 0.4, 0.6)
	for i in 72: # the player sees the ring go out over the floor, and past the enemies' heads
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

# The enemies that live on this machine. The enemies of a friend's machine hear the bell there.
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
	sound("damned")
	me.rattle(1.3)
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

# Which cartridge is the black one, counted from the last. 0 if the black cartridge is gone.
func black() -> int:
	return me.weapon().get("black", 0) if has("cursed") and me.reloading <= 0 else 0

# --- What the player sees of the attachments ---

# t: how far the reload is, below 0 if there's none.
func pose(delta: float, t: float) -> void:
	if me.holds.has("bench"): # the gun lies on the bench, and the model in the player's hands is still the gun without the new part
		return
	var s: Dictionary = me.weapon().stats
	if me.weapon().id == "glutton":
		me.glutton.pose(delta, t)
	elif me.weapon().id == "bone":
		me.bones.pose()
	var on: bool = fanning() and me.held_for > 0.05 and t < 0 and me.weapon().ammo > 0
	fans = move_toward(fans, float(on), delta * (11 if on else 6))
	for gun: Node3D in me.hands:
		if s.has("tolls"):
			dangle(gun.get_node("bell"), delta / me.hands.size())
		if fans > 0: # the edge of the hand slaps the hammer back, and goes round again
			var left: Node3D = gun.get_node("left")
			var back: float = me.recoil[0]
			left.position = left.position.lerp(Vector3(-0.012, 0.115 + 0.035 * sin(back * PI), lerpf(-0.075, 0.105, back)), fans)
			left.rotation = left.rotation.lerp(Vector3(0.5 - back * 0.7, 0.35, -0.5), fans)
			Armory.grasp(left, true)
		if s.has("urn"): # full, the urn glows through the lid, and sparks fly out
			var hot: bool = me.weapon().get("ash", 0) >= s.urn
			if hot and randf() < delta * 16:
				var spark_of = arena.burst(gun.global_transform * Vector3(-0.08, 0.06, -0.46), Color(["ff7a22", "ffb050"][randi() % 2]), 1, 0.012)
				spark_of.direction = Vector3.UP
				spark_of.fastest = 0.9
				spark_of.gravity = 0.8
				spark_of.life = 0.6
		if s.has("storms"): # turns in the wind, and wildly when there's something coming
			var volts: float = float(me.weapon().get("volts", 0)) / (s.storms - 1)
			veering += (sin(clock * 0.7) * 1.5 * (1 + arena.city.now.wind) + sin(clock * 2.3) - angle_difference(0, veers) * 1.2 - veering * (1.6 - volts) + volts * 14) * delta
			veers += veering * delta
			if absf(veering) > 2.1 and clock > next_squeak:
				next_squeak = clock + randf_range(0.53, 0.99)
				arena.play("vane", null, clampf(absf(veering) * 0.25, 0.7, 1.25))
			gun.get_node("vane").rotation.y = veers - me.camera.global_rotation.y * float(volts < 1)
			if volts >= 1 and randf() < delta * 14:
				spark(gun.global_transform * Vector3(-0.064, 0.2, 0), 3, 0.009)
		if s.has("jar"):
			var core: Node3D = gun.get_node("spark")
			var much := maxf(jar / s.jar, 0.12)
			core.scale = Vector3(lerpf(0.35, 1.1, much), much, lerpf(0.35, 1.1, much)) * randf_range(0.9, 1.1)
			core.position.y -= 0.055 * (1 - much)
			if jar > 0:
				gun.position += Vector3(randfn(0, 0.0016), randfn(0, 0.0016), 0) * jar
				if randf() < delta * 9 * jar:
					spark(gun.global_transform * Vector3(-0.092, 0.17, -0.11), 3, 0.009)
		if s.has("mills"):
			reel += delta * (24 if me.caught else 1.2)
			gun.get_node("ring").rotation.z = reel
		if s.has("incense"):
			var ball: Node3D = gun.get_node("censer")
			dangle(ball, delta)
			if randf() < delta * 7:
				var wisp = arena.burst(ball.global_transform * Vector3(0, -0.13, 0), Color("a49bbb"), 1, 0.035)
				wisp.shine = 0
				wisp.direction = Vector3.UP
				wisp.fastest = 0.35
				wisp.gravity = -0.3
				wisp.life = 1.0
		if s.has("thrown"):
			for part: Node3D in gun.get_children():
				if part.name not in ["left", "right"]:
					part.visible = sickle == null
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
		if s.has("smothers"): # the pillow is blown up from inside, and sinks together again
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
			gun.get_node("ash").visible = full >= 1 # only when G does something (the user couldn't tell)
			gun.get_node("ash").scale = Vector3.ONE * lerpf(0.86, 1.0, full) * (1 + 0.05 * sin(clock * 9) * float(full >= 1))
			gun.get_node("ash").position.z = gun.get_node("urn").position.z
		if s.has("cursed"):
			var black_one: Node3D = gun.get_node("black")
			var drum: Node3D = gun.get_node("drum")
			var left_to_go: int = me.weapon().ammo - me.weapon().get("black", 0)
			black_one.visible = t < 0 and me.weapon().get("black", 0) > 0 and left_to_go < 6
			black_one.position = drum.position
			black_one.rotation.z = (left_to_go + smoothstep(0, 1, me.recoil[0])) * PI / 3

# Hangs straight down, swings with the player's steps and turns, and rings when the player shoots.
func dangle(thing: Node3D, delta: float) -> void:
	var down: Vector3 = (thing.get_parent().global_basis.orthonormalized().inverse() * Vector3.DOWN).normalized()
	swings += Vector3(me.wrist.speed.x * 1.6 + me.arms.speed.z * 5, 0, me.wrist.speed.y * -1.8 + me.arms.speed.x * 5) * delta * 9
	swings += (swing * -120 - swings * 3.2) * delta
	if swing.x * (swing.x + swings.x * delta) < 0 and swings.length() > 0.55 and clock > next_clink:
		next_clink = clock + 0.32
		arena.play("chime" if thing.name == "bell" else "brass_links", null, randf_range(0.91, 1.13))
	swing = (swing + swings * delta).limit_length(1.2)
	thing.basis = Basis.from_euler(swing) * (Basis(Quaternion(Vector3.DOWN, down)) if down.y < 0.9 else Basis.IDENTITY)
