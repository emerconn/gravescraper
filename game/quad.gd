extends Node3D
# The gun drone: four rotors with a gun below. The drone drops out of the player's hands before the rotors catch the air, stays close to the player, and
# shoots the nearest enemy, above all the enemies the player can't see. The drone flies like the real thing: the drone can only go somewhere by leaning
# that way, and the drone's gun turns before the gun shoots. When the battery is empty the drone comes down, for good.
# The drone's shots go through deal() in shots.gd, so the shots are the player's shots, with everything the player's upgrades do.

const Arena := preload("res://game/arena.gd")
const Fire := preload("res://game/fire.gd")
const Nails := preload("res://game/nails.gd")
const Dart := preload("res://game/dart.gd")
const LASTS := 30.0 # seconds of battery, which only runs while there's an enemy to shoot. The bar on the display is the battery, and not the shots
const LOW := 5.0 # seconds before the end the drone starts to complain
const CATCHES := 0.42 # seconds the drone falls first
const HIGH := 3.1 # so the drone is in view when the drone is ahead of the player
const OVER := 4.8 # over the walls, when one is in the way
const NEAR := 3.4 # how far from the player the drone stays
const GROWS := 1.65 # as big as in the player's hands the drone would be a speck up there
const SEES := 24.0
const DAMAGE := 13 # on floor 1
const BURST := 5 # shots
const RATE := 0.085
const PAUSE := [0.4, 0.75]
const LONGER := 1.5 # times as long with the SPARE BATTERY of the dead tree
const BOMBS := {every = 3.6, far = 15.0, clear = 4.2, reach = 3.6, hurts = 130} # BOMB BAY. clear: metres from the player that no grenade comes down in
const ARMS := [[40.0, -82.0], [140.0, 262.0], [-40.0, 82.0], [220.0, 98.0]] # which way each points, unfolded and folded

static var made := {}

var arena: Node3D
var velocity := Vector3.ZERO
var since := 0.0
var lasts := LASTS * (LONGER if Nails.has("battery") else 1.0)
var left := lasts
var next_bomb := 1.6
var look: Node3D
var gun: Node3D
var blaze: MultiMeshInstance3D # what comes out of the gun
var foe: Node3D
var think := 0.0
var shots := 0
var wait := 0.6
var around := randf() * TAU
var heading := 0.0
var spin := 40.0
var tumble := Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3))
var blinks := 0.0
var lit := 0 # the enemy the laser was on a step ago
var laser := Arena.mesh_box(Vector3(0.012, 0.012, 1), Arena.glow(Color("ff2a1c"), 3))

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func _ready() -> void:
	add_to_group("drones")
	look = model()
	if Nails.has("battery"): # taped on top
		for k in 2:
			look.add_child(Arena.mesh_box(Vector3(0.075, 0.035, 0.1), Arena.matte(Color(["c9a227", "2f6a8a"][k])), Vector3(0, 0.07 + k * 0.037, 0.02 - k * 0.01)))
	if Nails.has("bombs"):
		for side: float in [-1.0, 1.0]:
			var hangs := Bomb.shell()
			hangs.scale = Vector3.ONE * 0.32
			hangs.position = Vector3(side * 0.085, -0.06, 0.05)
			look.add_child(hangs)
	add_child(look)
	gun = look.get_node("gun")
	blaze = Fire.at_end(gun, "smg", Vector3(0, 0, -0.24), 0.7)
	heading = rotation.y
	laser.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	laser.top_level = true
	laser.hide()
	add_child(laser)

func _physics_process(delta: float) -> void:
	since += delta
	var me: Vector3 = arena.player.position
	if position.distance_to(me) > 30: # you've been put somewhere else
		position = me + Vector3.UP * HIGH
		velocity = Vector3.ZERO
	turn_rotors(look, delta * spin * 1.6)
	look.scale = Vector3.ONE * lerpf(1, GROWS, smoothstep(0, CATCHES + 0.3, since))
	if since < CATCHES: # not flying yet
		velocity += arena.lean.down * 9.8 * delta
		if arena.rig:
			velocity = arena.rig.glances(position, velocity, delta, 0.2)
		position += velocity * delta
		rotation += tumble * delta
		return
	if since - delta < CATCHES: # there
		arena.play_for_all("spool", position, 0.94)
		velocity.y *= 0.4
	var fighting: bool = arena.alive > 0 and not arena.is_cleared() and not arena.over
	if fighting or is_instance_valid(foe) and foe.health > 0: # also on the open stairs, as long as the drone shoots at the enemies who wait up there
		left -= delta
	if left <= 0 or arena.over:
		crash(Vector3.ZERO)
		return
	think -= delta
	if think <= 0:
		think = 0.2
		foe = pick()
		if gets_hit():
			crash(velocity)
			return
	if Nails.has("bombs") and is_instance_valid(foe):
		bombs(delta)
	position = arena.lean.drift(position)
	fly(delta, me)
	aim(delta)
	noise(delta)

# Somewhere above the player, on the side of the enemy the drone shoots at.
func fly(delta: float, me: Vector3) -> void:
	around += delta * 0.5
	var away := Vector3.FORWARD.rotated(Vector3.UP, around)
	if is_instance_valid(foe):
		var to := (foe.position - me) * Vector3(1, 0, 1)
		away = to.normalized().rotated(Vector3.UP, 0.55 + 0.3 * sin(around * 2)) if to.length() > 0.5 else away
	var want: Vector3 = me + away * NEAR + Vector3.UP * (HIGH + 0.25 * sin(since * 1.3))
	if arena.map.get(arena.cell_of(position), " ") == "#" or arena.ray(me + Vector3.UP * 1.7, want, Arena.WORLD):
		want.y = me.y + OVER
		if arena.shell and (arena.shell.is_covered(want) or arena.shell.is_covered(position)): # not through the ceiling
			want = me + Vector3.UP * 2.7
	if arena.rig and arena.rig.covers(me + Vector3.UP * 1.7): # below the walkway with you
		want = me + away * 1.5 + Vector3.UP * 2.2
	if arena.goes_up(0.5): # up the stairs with the player, through the hole
		want = me + Vector3.UP * 2.3
	if left < LOW:
		want.y -= (1 - left / LOW) * 1.6
	for other: Node3D in get_tree().get_nodes_in_group("drones"): # room for each
		var apart := position - other.position
		if other != self and apart.length() < 2.4:
			want += (apart.normalized() if apart.length() > 0.05 else Vector3.RIGHT) * (2.4 - apart.length()) * 1.5
	var push := ((want - position) * 6 - velocity * 3.4).limit_length(16)
	push += Vector3(sin(since * 7.1), sin(since * 5.3), sin(since * 6.4)) * (0.5 if left > LOW else 2.6)
	velocity += push * delta
	if arena.rig:
		velocity = arena.rig.glances(position, velocity, delta, 0.4)
	position += velocity * delta
	# The drone leans the way of the push. The lean makes the push.
	var up: Vector3 = (arena.lean.down * -9.8 + push).normalized()
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, heading)
	if is_instance_valid(foe):
		var to := foe.position - position
		heading = lerp_angle(heading, atan2(-to.x, -to.z), 1 - exp(-delta * 5))
	else:
		heading = lerp_angle(heading, arena.player.rotation.y, 1 - exp(-delta * 2))
	var x := ahead.cross(up).normalized()
	basis = basis.slerp(Basis(x, up, x.cross(up)), 1 - exp(-delta * 12)).orthonormalized()
	spin = lerpf(spin, 36 + push.y * 1.5 + push.length(), 0.2)

# The enemy nearest to the player. Enemies the player isn't looking at count as nearer.
func pick() -> Node3D:
	var best: Node3D
	var least := INF
	var p = arena.player
	var from := gun.global_position
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if e.health <= 0 or e.rising > 0 or p.holds.keeps(e):
			continue
		var to: Vector3 = e.position - p.position
		var far := to.length()
		if far > SEES:
			continue
		if to.normalized().dot(-p.basis.z) < 0.4:
			far *= 0.6
		if e.kind == "leech": # before anybody else
			far *= 0.2
		if get_tree().get_nodes_in_group("drones").any(func(d: Node3D) -> bool: return d != self and d.get("foe") == e and d.get("gun")): # another drone is on that enemy already
			far = far * 2 + 6
		if far < least and arena.ray(from, chest(e), Arena.WORLD | Arena.ROOF).is_empty():
			least = far
			best = e
	return best

# The middle of an enemy, however low or small: what crawls, a parasite, a crow. Whatever aims without the player has to aim there.
static func chest(e: Node3D) -> Vector3:
	return e.middle() if e.giant else e.pieces[0].mesh.global_position if e.pieces and is_instance_valid(e.pieces[0].get("mesh")) else e.position + Vector3.UP * (1.1 if e.kind == "crow" else 0.3)

# The gun turns to the enemy first, and only then the gun shoots.
func aim(delta: float) -> void:
	wait -= delta
	var to := -basis.z
	var good: bool = is_instance_valid(foe) and foe.health > 0
	if good:
		to = (chest(foe) - gun.global_position).normalized()
	gun.global_basis = gun.global_basis.orthonormalized().slerp(Basis.looking_at(to, Vector3.UP if absf(to.y) < 0.97 else basis.z), 1 - exp(-delta * 11))
	look.get_node("light").material_override = lamp(good)
	laser.visible = good
	if good:
		var from := gun.global_position + to * 0.4
		laser.look_at_from_position((from + chest(foe)) / 2, chest(foe), Vector3.UP if absf(to.y) < 0.97 else Vector3.RIGHT)
		laser.scale = Vector3(1, 1, maxf(from.distance_to(chest(foe)), 0.01))
		if foe.get_instance_id() != lit: # not on the way there from the last enemy, or from the middle of the world
			laser.reset_physics_interpolation()
	lit = foe.get_instance_id() if good else 0
	if not good or wait > 0 or since < CATCHES + 0.5 or (-gun.global_basis.z).angle_to(to) > 0.07:
		return
	wait = RATE
	shots += 1
	if shots % BURST == 0:
		wait = randf_range(PAUSE[0], PAUSE[1])
	fire(to)

func fire(to: Vector3) -> void:
	var p = arena.player
	var from: Vector3 = gun.global_transform * Vector3(0, 0, -0.24)
	var dir := (to + Vector3(randfn(0, 0.022), randfn(0, 0.022), randfn(0, 0.022))).normalized()
	var hurts := int(DAMAGE * sqrt(arena.Enemy.toughness(arena.wave)))
	var shot: Dictionary = p.shots.trace(dir, 0, from, 60.0, arena.rush.deaf())
	for hit: Dictionary in shot.hits:
		p.shots.deal(hit, {damage = hurts}, dir, hurts)
	if shot.wall:
		arena.hits_wall(shot, 12, dir)
		arena.burst(shot.end, Color("ffc060"), 4)
	arena.tracer(from, shot.end, Color("ffd890"), 0.018, 0.05)
	blaze.go()
	Fire.smokes(arena, "smg", 0, Color.WHITE, from, dir)
	arena.brass.out("drone", gun.global_position, gun.global_basis.x.normalized())
	arena.play_for_all("burst_fire", position)
	velocity -= dir * 0.3

# A grenade falls out of the drone's belly onto the thickest crowd, and the drone hops up without the weight.
func bombs(delta: float) -> void:
	next_bomb -= delta
	if next_bomb > 0:
		return
	next_bomb = 0.5
	var e := Dart.thickest_of(arena)
	if not e or e.position.distance_to(position) > BOMBS.far or e.position.distance_to(arena.player.position) < BOMBS.clear or arena.ray(position, chest(e), Arena.WORLD | Arena.ROOF):
		return
	next_bomb = BOMBS.every * randf_range(0.85, 1.15)
	var b := Bomb.new()
	b.arena = arena
	b.position = position + Vector3.DOWN * 0.35
	var falls := sqrt(2 * maxf(b.position.y - e.position.y, 0.6) / Bomb.PULL)
	b.velocity = ((e.position + e.velocity * falls - b.position) * Vector3(1, 0, 1) / falls).limit_length(13)
	arena.game.add_child(b)
	velocity.y += 2.6
	arena.play_for_all("cast", position, 1.3)

class Bomb extends Node3D:
	const PULL := 11.0 # m/s²
	var arena: Node3D
	var velocity := Vector3.ZERO
	var since := 0.0

	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES

	func _ready() -> void:
		add_to_group("rockets") # so friends see the grenade (`snap_drones` in mate.gd)
		set_meta("kind", "bomb")
		add_child(shell())

	static func shell() -> Node3D:
		var root := Node3D.new()
		root.add_child(Arena.mesh_box(Vector3(0.17, 0.24, 0.17), Arena.matte(Color("4f5a34"))))
		root.add_child(Arena.mesh_box(Vector3(0.18, 0.04, 0.18), Arena.matte(Color("c9a227")), Vector3(0, 0.03, 0)))
		for turn: float in [0.0, PI / 2]: # fins
			var fin := Arena.mesh_box(Vector3(0.24, 0.1, 0.02), Arena.matte(Color("2b2f2a")), Vector3(0, 0.17, 0))
			fin.rotation.y = turn
			root.add_child(fin)
		root.add_child(Arena.mesh_box(Vector3(0.06, 0.05, 0.06), Arena.glow(Color("ff3a1c"), 5), Vector3(0, -0.14, 0)))
		return root

	func _physics_process(delta: float) -> void:
		since += delta
		velocity.y -= PULL * delta
		rotation += Vector3(2.0, 0, 1.3) * delta
		var hit: Dictionary = arena.ray(position, position + velocity * delta, Arena.SOLID | Arena.ENEMY | Arena.ROOF)
		if hit or since > 4:
			var at: Vector3 = hit.position if hit else position
			arena.blast(at + Vector3.UP * 0.4, BOMBS.reach, int(BOMBS.hurts * arena.Enemy.toughness(arena.wave)), true, "rocket")
			arena.player.rattle(clampf(0.9 - at.distance_to(arena.player.position) / 16, 0, 0.7))
			queue_free()
			return
		position += velocity * delta

# A thrown zombie or a diving crow takes the drone down.
func gets_hit() -> bool:
	return get_tree().get_nodes_in_group("enemies").any(func(e: Node3D) -> bool:
		return (e.thrown or e.kind == "crow" and e.mood == "dive") and (e.position + Vector3.UP).distance_to(position) < 0.8)

func swept(way: Vector3) -> void:
	crash(way * 14 + Vector3.UP * 4)

# In pieces, onto the floor.
func crash(push: Vector3) -> void:
	for m: MeshInstance3D in look.find_children("*", "MeshInstance3D", true, false):
		if m.name != "light":
			arena.toss(m, velocity + push + Vector3(randf_range(-1.5, 1.5), randf_range(0, 2), randf_range(-1.5, 1.5)), "circuit" if m.name == "body" else "")
	var sparks = arena.burst(position, Color("ffc060"), 26)
	sparks.fastest = 6
	var smoke = arena.burst(position, Color("35312e"), 9, 0.2)
	smoke.direction = Vector3.UP
	smoke.life = 1.2
	smoke.gravity = 1.0
	arena.play_for_all("shorted", position)
	queue_free()

func noise(delta: float) -> void:
	arena.sounds.engine(self, "quad", (0.87 + minf(velocity.length() * 0.025, 0.5)) * lerpf(0.62, 1.0, smoothstep(0, 1.3, left)))
	if left < LOW:
		blinks -= delta
		if blinks <= 0:
			blinks = 0.12 + left * 0.09
			arena.play("battery", position, 0.95 + left * 0.04)
		look.get_node("light").visible = blinks > 0.08

# --- What the drone looks like ---

static func lamp(red: bool) -> Material:
	return Arena.glow(Color("ff2a1c") if red else Color("5dff8f"), 4)

# open: 0 folded up, 1 ready to fly.
static func fold(root: Node3D, open: float) -> void:
	for i in 4:
		root.get_node("arm%d" % i).rotation.y = deg_to_rad(lerpf(ARMS[i][1], ARMS[i][0], open))

static func turn_rotors(root: Node3D, by: float) -> void:
	for i in 4:
		root.get_node("arm%d/rotor" % i).rotation.y += by * (1 if i in [0, 3] else -1)

# Ready to fly, wherever the drone is shown.
static func model() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	var put := func(name: String, on: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.name = name
		m.mesh = made[name.rstrip("0123")]
		m.position = at
		on.add_child(m)
		return m
	put.call("body", root)
	for i in 4:
		var arm := Node3D.new()
		arm.name = "arm%d" % i
		arm.position = Vector3(0.07 if i in [0, 2] else -0.07, 0.012 if i < 2 else -0.012, -0.075 if i < 2 else 0.075)
		root.add_child(arm)
		put.call("boom", arm)
		var rotor: MeshInstance3D = put.call("rotor", arm, Vector3(0.2, 0.05, 0))
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var under := Node3D.new()
	under.name = "gun"
	under.position = Vector3(0, -0.085, -0.02)
	root.add_child(under)
	put.call("weapon", under)
	var light := Arena.mesh_box(Vector3(0.05, 0.018, 0.02), lamp(false), Vector3(0, 0.02, 0.128))
	light.name = "light"
	root.add_child(light)
	fold(root, 1.0)
	return root

static func make() -> void:
	var dark := Arena.matte(Color("23272a"))
	var grey := Arena.matte(Color("6a7370"))
	var olive := Arena.matte(Color("6b7350"))
	var steel := Arena.matte(Color("7d8584"))
	var tape := Arena.matte(Color("c9a227"))
	var parts := {
		body = [[Vector3(0.13, 0.05, 0.23), olive, Vector3.ZERO], [Vector3(0.1, 0.03, 0.17), dark, Vector3(0, 0.038, 0.01)], [Vector3(0.102, 0.012, 0.03), tape, Vector3(0, 0.05, 0.05)], [Vector3(0.09, 0.045, 0.04), dark, Vector3(0, -0.006, -0.13)],
			[Vector3(0.03, 0.026, 0.02), Arena.glow(Color("ff3a2a"), 2), Vector3(0, -0.004, -0.152)], [Vector3(0.05, 0.03, 0.05), steel, Vector3(0, -0.038, -0.02)], [Vector3(0.012, 0.09, 0.012), dark, Vector3(0.04, 0.09, 0.08)],
			[Vector3(0.015, 0.012, 0.16), grey, Vector3(0.055, -0.075, 0.03)], [Vector3(0.015, 0.012, 0.16), grey, Vector3(-0.055, -0.075, 0.03)], [Vector3(0.012, 0.06, 0.012), grey, Vector3(0.055, -0.048, 0.07)], [Vector3(0.012, 0.06, 0.012), grey, Vector3(-0.055, -0.048, 0.07)]],
		boom = [[Vector3(0.026, 0.012, 0.03), Arena.glow(Color("ffb040"), 3), Vector3(0.2, -0.016, 0)], [Vector3(0.2, 0.018, 0.024), grey, Vector3(0.1, 0, 0)], [Vector3(0.04, 0.05, 0.04), dark, Vector3(0.2, 0.014, 0)], [Vector3(0.026, 0.02, 0.026), tape, Vector3(0.155, 0, 0)]],
		rotor = [[Vector3(0.25, 0.005, 0.022), dark, Vector3.ZERO], [Vector3(0.022, 0.005, 0.25), dark, Vector3(0, 0.002, 0)], [Vector3(0.022, 0.014, 0.022), steel, Vector3.ZERO]],
		weapon = [[Vector3(0.034, 0.04, 0.17), dark, Vector3(0, 0, 0)], [Vector3(0.016, 0.016, 0.16), steel, Vector3(0, 0.004, -0.15)], [Vector3(0.026, 0.026, 0.03), dark, Vector3(0, 0.004, -0.225)], [Vector3(0.05, 0.05, 0.055), olive, Vector3(0.036, -0.012, 0.03)], [Vector3(0.012, 0.012, 0.05), Arena.matte(Color("c99a3c")), Vector3(0.02, 0.02, 0.01)]],
	}
	for name: String in parts:
		var root := Node3D.new()
		for p: Array in parts[name]:
			root.add_child(Arena.mesh_box(p[0], p[1], p[2]))
		made[name] = Arena.merge(root).mesh
		root.free()
