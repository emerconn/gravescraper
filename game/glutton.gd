extends RefCounted
# The hungry gun (idea 27 of issue #84, `me.glutton`): a living gun with teeth, an eye and a stomach. Numbers in guns.gd, blocks in armory.gd, and here all that makes
# the gun alive. Each kill with the gun in hand feeds the gun, and a full gun shoots harder than anything else. A gun that has eaten nobody for
# `BITES` seconds bites the hand that holds the gun, but never kills. Nothing on the display says how hungry the gun is: the gun shows the hunger.
#
# On each gun (`g`): fed, 0 to 1, how full the stomach is. since: seconds since the last meal. While nobody is left to eat, the gun sleeps, and no hunger grows.
# In the holster the gun eats the cartridges of the gun in the player's hands.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const GROWLS := 9.0 # seconds since the last meal until the gun grumbles,
const SHAKES := 14.0 # trembles, drools and stares at the player,
const BITES := 20.0 # and bites
const AGAIN := 7.0 # seconds from one bite to the next
const MEALS := {walker = 0.3, brute = 0.75, summoner = 0.5, necromancer = 0.5} # how much of the stomach an enemy fills. Everybody else as much as a walker
const EMPTIES := 0.021 # share of the stomach a second
const HURTS := 9 # health a bite costs, and never more than what leaves the player `LEAVES` of all health
const LEAVES := 0.15
const STRONG := {weak = 0.4, full = 5.0, pierces = 4, knocks = 2.2, kicks = 1.5} # times the damage of the gun, hungry and full. pierces: so many more enemies when full
const FLIES := 0.42 # seconds that a piece of meat takes from the dead enemy into the mouth
const NEAR := 2.8 # metres to a body the gun can eat from
const EATS := 5 # cartridges the gun in the holster takes with each bite
const GAPE := 0.75 # radians, the jaw wide open
# The reload from the floor: the gun dips to the body, bites, tears, and swallows with the snout up. Everything as in armory.gd.
const FEAST := {
	gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.17, Vector3(-0.05, -0.06, -0.04), Vector3(-0.55, 0.15, 0.1)], [0.29, Vector3(-0.05, -0.15, -0.2), Vector3(-0.95, 0.2, 0.1)], [0.37, Vector3(-0.07, -0.07, -0.08), Vector3(-0.7, -0.15, -0.3)], [0.49, Vector3(-0.05, -0.16, -0.22), Vector3(-1.0, 0.3, 0.2)],
		[0.57, Vector3(-0.02, -0.06, -0.08), Vector3(-0.65, 0.45, 0.4)], [0.68, Vector3(-0.05, -0.15, -0.2), Vector3(-0.95, 0.1, 0.0)], [0.76, Vector3(-0.05, -0.02, -0.02), Vector3(-0.2, 0.1, -0.2)], [0.87, Vector3(-0.03, 0.05, 0.04), Vector3(0.6, 0.12, 0.0)], [1, Vector3.ZERO, Vector3.ZERO]],
	jaw = [[0, Vector3.ZERO, Vector3.ZERO], [0.2, Vector3.ZERO, Vector3(-0.7, 0, 0)], [0.29, Vector3.ZERO, Vector3(-0.85, 0, 0)], [0.32, Vector3.ZERO, Vector3.ZERO], [0.44, Vector3.ZERO, Vector3(-0.8, 0, 0)], [0.49, Vector3.ZERO, Vector3(-0.85, 0, 0)], [0.52, Vector3.ZERO, Vector3.ZERO], [0.64, Vector3.ZERO, Vector3(-0.8, 0, 0)], [0.71, Vector3.ZERO, Vector3.ZERO],
		[0.8, Vector3.ZERO, Vector3(-0.3, 0, 0)], [0.85, Vector3.ZERO, Vector3.ZERO]]}
const TEARS := [[0.31, "chomp", "snout_snap", 0.95], [0.51, "chomp", "snout_snap", 1.08], [0.7, "chomp", "snout_snap", 0.9], [0.86, "gulps"]]
const VOMIT := {least = 0.35, reach = 8.5, wide = 0.55, hurts = 420} # the SECOND STOMACH. wide: the cosine of the angle to either side

var me: CharacterBody3D
var arena: Node3D
var clock := 0.0
var snack: Array[Dictionary] = [] # meat on the way into the mouth: {on, from, t}
var gape := Arena.Player.Spring.new(420, 20) # the jaw: x, how far the jaw is open
var bulge := Arena.Player.Spring.new(150, 9) # what goes down the throat, and how the belly wobbles
var looks := Vector3.ZERO # where the eye looks, turned as the gun is: pitch and yaw
var looks_to := Vector3.ZERO
var glance := 0.0 # seconds until the eye looks somewhere else
var blink := 1.0 # seconds until the next
var grumble := 2.0
var drool := 0.0
var bite := -1.0 # seconds since the gun turned on the player's hand, or below 0
var bitten := false
var feast: Variant = null # the body the gun eats from in this reload
var vomits := 9.0 # seconds since the last time

func _init(player: CharacterBody3D) -> void:
	me = player

# Whether the gun in the player's hands is the living one.
func on() -> bool:
	return me.weapon().id == "glutton" and not me.weapon().has("away")

# Nobody left to eat: between two floors, in the lobby, and in the air before the first floor.
func sleeps() -> bool:
	return arena.wave < 1 or arena.next != null or arena.over or arena.alive <= 0 and arena.still_to_come() <= 0

func fed(g: Dictionary) -> float:
	return g.get("fed", 0.35)

# How bad the hunger is, 0 to 1.
func hunger(g: Dictionary) -> float:
	return 0.0 if sleeps() else smoothstep(GROWLS * 0.6, BITES, g.get("since", 0.0)) * (1 - 0.5 * fed(g))

# --- Sixty times a second (smith.gd) ---

func step(delta: float) -> void:
	arena = me.arena
	var mine: Array = me.guns.filter(func(g: Dictionary) -> bool: return g.id == "glutton" and not g.has("away"))
	if not mine:
		bite = -1.0
		return
	clock += delta
	vomits += delta
	eats(delta)
	if not on():
		bite = -1.0
	if me.reloading <= 0:
		feast = null
	for g: Dictionary in mine:
		if sleeps() or me.down:
			continue
		var before: float = g.get("since", 0.0)
		g.since = before + delta * float(bite < 0)
		g.fed = maxf(fed(g) - EMPTIES / g.stats.get("stomach", 1.0) * delta, 0)
		if me.weapon() == g:
			if bite >= 0:
				biting(g, delta)
			elif g.since >= BITES and me.reloading <= 0 and me.stowed < 0.1:
				if g.stats.has("muzzled"): # behind the iron the gun only snaps
					g.since = BITES - AGAIN
					snaps(1.0)
					arena.play("iron_teeth")
				else:
					bite = 0.0
					bitten = false
					arena.play("bite_snarl")
			talks(g, delta)
		elif g.since >= BITES:
			gnaws(g)

# Grumbling, and a whine when the hunger gets bad.
func talks(g: Dictionary, delta: float) -> void:
	grumble -= delta
	if g.since < GROWLS or grumble > 0 or bite >= 0:
		return
	var much := hunger(g)
	grumble = randf_range(1.6, 3.0) * (1.3 - 0.7 * much)
	arena.play("belly_grumble" if much < 0.43 else "belly_growl" if much < 0.78 else "belly_whine", null, randf_range(0.9, 1.12), -5 + 6 * much)
	bulge.speed += Vector3(1.6, 0, 0)
	if g.since > SHAKES:
		me.rattle(0.12 + 0.2 * much)

func snaps(much: float) -> void:
	gape.speed.x -= 14 * much

# --- Hunger ---

# The gun twists round in the player's fists, opens wide, and has the left glove. A shake, and the gun lets go.
func biting(g: Dictionary, delta: float) -> void:
	bite += delta
	if bite < 0.3:
		gape.at.x = move_toward(gape.at.x, GAPE * 1.25, delta * 6)
	elif not bitten:
		bitten = true
		snaps(2.4)
		var at := mouth()
		var least := int(me.max_health * LEAVES)
		var hurts := mini(HURTS, me.health - least)
		if hurts > 0:
			me.hurt(hurts, at, true)
		arena.play("hand_chew")
		arena.spray(at, (me.camera.global_basis * Vector3(-0.5, 0.7, 0.4)).normalized(), 0.9)
		me.rattle(1.1)
		me.wrist.speed += Vector3(4.5, -3.0, 3.5)
		me.arms.speed += Vector3(-1.4, 1.2, 0.8)
		me.neck.speed += Vector3(1.4, 0.6, 1.2)
		arena.hud.learn.call("bitten")
	elif bite < 0.75: # worries the glove like a dog
		me.wrist.speed += Vector3(randfn(0, 1.5), randfn(0, 2.4), randfn(0, 2.0))
		me.rattle(0.25)
	else:
		bite = -1.0
		g.since = BITES - AGAIN
		g.fed = minf(fed(g) + 0.08, 1) # a taste
		me.kick.speed += Vector3(1.4, 0, 0)

# In the holster the gun eats what hangs beside the gun: brass falls down at the player's hip, and the cartridges are gone.
func gnaws(g: Dictionary) -> void:
	g.since = BITES - AGAIN
	var other: Dictionary = me.weapon()
	arena.play("brass_chew")
	me.rattle(0.35)
	if other.has("away") or other.stats.has("heat") or other.reserve <= 0 or me.endless:
		return
	var many := mini(EATS, other.reserve)
	other.reserve -= many
	g.fed = minf(fed(g) + 0.1, 1)
	for k in many:
		me.soon(0.1 + 0.09 * k, func() -> void: arena.brass.out("rifle", me.position + me.basis * Vector3(0.24, 0.95, 0.1), me.basis.x + Vector3.UP * 0.6, me.velocity))
	if arena.hud.learnt("gnaws") < 2:
		arena.hud.learn.call("gnaws")
		arena.hud.announce("THE HUNGRY GUN\neats the bullets of your other gun")

# --- Meals ---

# An enemy has died by the player's hand (smith.gd). A piece of the enemy flies into the mouth.
func killed(e: Node3D) -> void:
	if not on():
		return
	var g: Dictionary = me.weapon()
	var worth: float = MEALS.get(e.kind, MEALS.walker) if not e.boss else 1.0
	if g.stats.has("muzzled"): # not much gets through the iron
		worth *= 0.5
	g.since = 0.0
	bite = -1.0
	for k in 3:
		serves(e.middle() + Vector3(randfn(0, 0.15), randfn(0, 0.2), randfn(0, 0.15)), 0.06 * k, worth / 3)
	if g.stats.has("heals") and me.health < me.max_health and not me.down:
		me.mend(g.stats.heals)

func serves(from: Vector3, wait: float, worth: float) -> void:
	if snack.size() > 11:
		snack.pop_front().on.queue_free()
	var on_way := Arena.mesh_box(Vector3(0.09, 0.07, 0.11) * randf_range(0.7, 1.2), Arena.matte(Color(["7a1412", "a8322a", "d8c8a0"][randi() % 3])), from)
	on_way.top_level = true
	arena.game.add_child(on_way)
	snack.append({on = on_way, from = from, t = -wait, worth = worth})

func eats(delta: float) -> void:
	for m: Dictionary in snack.duplicate():
		m.t += delta
		if not is_instance_valid(m.on):
			snack.erase(m)
			continue
		var u := clampf(m.t / FLIES, 0, 1)
		var to := mouth() if on() else me.position + Vector3.UP
		m.on.global_position = (m.from as Vector3).lerp(to, u * u) + Vector3.UP * sin(u * PI) * 0.5
		m.on.rotation += Vector3(9, 5, 7) * delta
		if u > 0.55 and gape.at.x < GAPE:
			gape.speed.x += 40 * delta
		if u < 1:
			continue
		m.on.queue_free()
		snack.erase(m)
		if on():
			var g: Dictionary = me.weapon()
			var was := fed(g)
			g.fed = minf(was + m.worth, 1)
			swallows(1.0)
			if was < 1 and g.fed >= 1:
				arena.play("full_burp") # full: a burp

func swallows(much: float) -> void:
	snaps(1.0)
	bulge.speed += Vector3(7, 0, 3) * much
	arena.play("meat_gulp", null, randf_range(0.89, 1.16))
	arena.burst(mouth(), Color("8a1412"), 5, 0.02)

# Where the mouth is.
func mouth() -> Vector3:
	return me.hands[0].global_transform * Vector3(0, -0.02, -0.4)

# --- Shots (shots.gd, through smith.gd) ---

# How hard this shot is. Full, the gun goes through the whole crowd, and forged, what the gun hits bursts as well.
func loads(g: Dictionary, s: Dictionary) -> Dictionary:
	var full := pow(fed(g), 1.4)
	s = s.duplicate()
	s.damage = int(s.damage * lerpf(STRONG.weak, STRONG.full, full))
	s.pierce = s.get("pierce", 0) + roundi(STRONG.pierces * full)
	s.knock = s.get("knock", 0.0) * lerpf(0.5, STRONG.knocks, full)
	s.wide = lerpf(0.015, 0.07, full)
	if s.has("bursts") and full > 0.35:
		s.blast = s.bursts * full
	gape.speed.x += lerpf(9, 17, full)
	me.shove.speed.z += 1.1 * full
	me.kick.speed.x += STRONG.kicks * full
	if full > 0.6:
		me.rattle(0.55 * full)
	return s

# --- Reloading is feeding ---

# The nearest dead body before the player that has something left to eat, or null.
func body_near() -> Variant:
	var best: Variant = null
	var least := NEAR
	for e: Node3D in me.arena.get_tree().get_nodes_in_group("bodies"):
		if not e.parts or not is_instance_valid(e.parts[0]) or e.giant:
			continue
		var to: Vector3 = e.parts[0].global_position - me.position
		var flat := to * Vector3(1, 0, 1)
		if absf(to.y) < 1.2 and flat.length() < least and (flat.length() < 0.8 or flat.normalized().dot(-me.basis.z) > 0.35):
			least = flat.length()
			best = e
	return best

# A reload begins (smith.gd). With a body before the player the gun eats from the floor, for nothing, and else the left hand feeds the gun out of a pocket.
func begins_reload() -> void:
	feast = body_near()

func feasts() -> bool:
	return is_instance_valid(feast) and not (feast as Node3D).is_queued_for_deletion()

# From the reload's events (armory.gd): the jaws close on something.
func chomp(g: Dictionary) -> void:
	snaps(1.6)
	g.since = 0.0 if feasts() else maxf(g.get("since", 0.0) - BITES * 0.5, 0)
	g.fed = minf(fed(g) + (0.14 if feasts() else 0.05), 1)
	bulge.speed += Vector3(5, 0, 2)
	arena.hud.did("fed the gun")
	arena.play("floor_tear" if feasts() else "pocket_bite", null, randf_range(0.9, 1.12))
	if not feasts():
		arena.burst(mouth(), Color("8a1412"), 9, 0.025)
		return
	var on_floor: Node3D = feast
	var part: RigidBody3D = on_floor.parts[randi() % on_floor.parts.size()]
	if is_instance_valid(part):
		arena.spray(part.global_position, Vector3.UP, 1.3)
		part.sleeping = false
		part.apply_central_impulse((me.position - part.global_position + Vector3.UP * 2.5) * part.mass)
		on_floor.wound(randi() % on_floor.pieces.size(), Vector3(randfn(0, 0.05), randfn(0, 0.05), randfn(0, 0.05)), 170)
		serves(part.global_position, 0.0, 0.0)
		me.body.speed += Vector3(0, -0.9, -0.5) # the player goes down with the gun
		me.neck.speed.x -= 0.8

# --- The SECOND STOMACH ---

# G: everything comes up again, over everybody before the player, and then the gun starves.
func throws_up(g: Dictionary) -> void:
	if fed(g) < VOMIT.least or vomits < 0.8 or me.reloading > 0 or bite >= 0:
		me.smith.sound("deny")
		return
	vomits = 0.0
	var much := fed(g)
	g.fed = 0.0
	g.since = GROWLS
	gape.speed.x += 26
	bulge.speed -= Vector3(14, 0, 8)
	me.kick.speed += Vector3(4.5, randfn(0, 1), 0) * much
	me.shove.speed.z += 2.6 * much
	me.rattle(1.2)
	arena.play_for_all("stomach_spray", mouth())
	var way: Vector3 = me.aim_way()
	for k in 5:
		var bile = arena.burst(mouth() + way * 0.3, [Color("7a1412"), Color("b8b04a"), Color("58200e"), Color("d8c8a0"), Color("8a9a2a")][k], [46, 40, 34, 12, 30][k], [0.09, 0.06, 0.14, 0.05, 0.11][k])
		bile.shine = 0
		bile.direction = way + Vector3.UP * 0.12
		bile.spread = 20
		bile.slowest = 7
		bile.fastest = 19
		bile.life = 1.1
	for k in 4: # and thick jets of what was an enemy once
		arena.spray(mouth() + way * 0.2, (way + Vector3(randfn(0, 0.14), randf_range(0.0, 0.2), randfn(0, 0.14))).normalized() * 2.2, 1.7)
	for e: Node3D in arena.near(me.position, VOMIT.reach):
		var to: Vector3 = e.middle() - me.camera.global_position
		if to.normalized().dot(way) < VOMIT.wide or arena.ray(me.camera.global_position, e.middle(), Arena.WORLD):
			continue
		e.hurt(int(VOMIT.hurts * much * (1 + g.level) * e.toughness(maxi(arena.wave, 1))))
		if is_instance_valid(e) and e.health > 0 and not e.boss and not e.giant:
			e.stagger((to * Vector3(1, 0, 1)).normalized(), 9)

# --- What the player sees ---

# After the reload has put every part in place (`pose` in smith.gd).
func pose(delta: float, t: float) -> void:
	var g: Dictionary = me.weapon()
	var gun: Node3D = me.hands[0]
	var full := fed(g)
	var much := hunger(g)
	var asleep := sleeps()
	var breath := sin(clock * (1.4 if asleep else 2.2 + 3.0 * much))
	gape.step(Vector3(0.05 + 0.03 * breath + 0.3 * much * (0.6 + 0.4 * sin(clock * 7)) if bite < 0 else GAPE, 0, 0), delta)
	gape.at.x = clampf(gape.at.x, 0.0, GAPE * 1.4)
	bulge.step(Vector3.ZERO, delta)
	var part := func(n: String) -> Node3D: return gun.get_node_or_null(n)
	part.call("jaw").rotation.x -= gape.at.x
	var tongue: Node3D = part.call("tongue")
	tongue.rotation.x -= gape.at.x * 0.6
	tongue.position += Vector3(sin(clock * 3.1) * 0.006, 0, -0.05 * much - 0.02 * gape.at.x)
	tongue.rotation.y += sin(clock * 2.3) * 0.2 * (0.3 + much)
	var belly: Node3D = part.call("belly")
	var wide := lerpf(0.8, 1.32, full) + 0.02 * breath + clampf(bulge.at.x, -0.2, 0.3) * 0.5
	belly.scale = Vector3(wide, lerpf(0.86, 1.24, full) + 0.02 * breath + clampf(bulge.at.x, -0.2, 0.3) * 0.3, 1 + clampf(bulge.at.z, -0.1, 0.2))
	var sack: Node3D = part.call("sack") # the SECOND STOMACH, full to the seams or slack
	if sack:
		sack.scale = Vector3.ONE * (lerpf(0.72, 1.18, full) + 0.03 * sin(clock * 2.9) + clampf(bulge.at.x, -0.2, 0.3) * 0.4)
	eye_looks(part.call("eye"), much, asleep, delta)
	blink -= delta
	if blink < -0.12:
		blink = randf_range(1.6, 4.5) * (1 - 0.5 * much)
	part.call("lid").rotation.x += 1.5 if asleep or blink < 0 else 0.35 + 0.25 * full - 0.55 * much
	if much > 0.35 and bite < 0: # trembles
		gun.position += Vector3(randfn(0, 1), randfn(0, 1), 0) * 0.0022 * much
		drool -= delta
		if drool <= 0:
			drool = randf_range(0.12, 0.4)
			var drip = arena.burst(mouth(), Color("c9cfa0"), 2, 0.012)
			drip.direction = Vector3.DOWN
			drip.spread = 12
			drip.slowest = 0.1
			drip.fastest = 0.5
			drip.life = 0.9
	if bite >= 0: # the gun turns round on the left hand
		var turn := smoothstep(0, 0.3, bite) * (1 - smoothstep(0.62, 0.8, bite))
		gun.rotation += Vector3(-0.5, 0.95, 0.5) * turn
		gun.position += Vector3(0.05, 0.02, 0.1) * turn
	elif t < 0:
		gun.rotation = Vector3.ZERO

# The eye looks for something to eat, and stares at the player when there is nothing.
func eye_looks(eye: Node3D, much: float, asleep: bool, delta: float) -> void:
	glance -= delta
	if glance <= 0:
		glance = randf_range(0.25, 1.1)
		var to := Vector3(randfn(0, 0.25), randfn(0, 0.5), 0)
		var least := 14.0
		for e: Node3D in arena.near(me.position, least) if not asleep and much < 0.6 else []:
			var there: Vector3 = me.hands[0].global_transform.affine_inverse() * e.middle()
			if there.z < 0 and there.length() < least * 1.6 and e.health > 0:
				to = Vector3(atan2(there.y, -there.z), atan2(-there.x, -there.z), 0)
				break
		if much > 0.6 or bite >= 0: # back at the player
			to = Vector3(0.35, PI * 0.92, 0)
		looks_to = to
	looks = looks.lerp(looks_to, 1 - exp(-delta * 16))
	eye.rotation += looks
