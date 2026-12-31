extends Node3D
# The player's own left hand, sawn off, as a small and nasty friend (rot.gd). The hand is a glove with a wrist and a bone, and no eyes. The hand lurches along on the floor before the player, and in turn
#   strangles   any enemy that crawls: a leap to the throat, and the enemy is dead in some three seconds (`strangles`)
#   trips       now and then a zombie on two feet, by the ankle
#   fetches     ammunition out of the dead, and only ever for the gun in the player's hands (`fetches`)
#   fools about: waves, taps, turns over, when there is nothing else to do
# Nothing hurts the hand, no enemy looks at the hand, and no floor waits for the hand. A hand that fell, or is on another floor than the player, digs out of the ground near the player (`returns`).
# The machine of the player moves the hand, and friends see the hand among what the player has in the air (AIR in mate.gd).

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Bodies := preload("res://game/bodies.gd")
const SPEED := 4.6 # m/s, a little slower than the player
const BIG := 1.7 # times the glove at the player's arm
const HOPS := 7.5 # lurches a second at full speed, in radians
const SEES := 10.0 # metres from the player to an enemy that crawls
const CHOKES := {every = 0.45, share = 0.17} # of the enemy's health
const TRIPS := 9.0 # seconds between two zombies tripped up
const HUNGRY := 0.6 # share of the spare ammunition under which the hand goes and looks
const FETCHES := 11.0 # seconds between two ways
const LOST := 1.2 # seconds on another floor before the hand digs

var me: CharacterBody3D
var arena: Node3D
var model: Node3D
var mood := "falls" # falls, wakes, follows, strangles, digs, brings, fools
var t := 0.0
var speed := Vector3.ZERO
var prey: Node3D # an enemy, or the body with the ammunition
var route: Array[Vector2i] = []
var think := 0.0
var gait := 0.0
var fetched := 4.0 # seconds until the hand looks for ammunition again
var tripped := 3.0
var next := 0.0 # of whatever goes on at intervals
var gone := 0.0
var load: MeshInstance3D # the magazine on the hand's back
var trick := 0
var on := false # at the throat

func _init(player: CharacterBody3D, at: Vector3, fast: Vector3) -> void:
	me = player
	arena = me.arena
	position = at
	speed = fast
	physics_interpolation_mode = Arena.GLIDES
	model = look()
	add_child(model)
	load = Bodies.prop("hand_load", [["6a5a2a", Vector3(0.07, 0.05, 0.1), Vector3.ZERO], ["b88a3a", Vector3(0.05, 0.02, 0.012), Vector3(0, 0.03, -0.03)], ["b88a3a", Vector3(0.05, 0.02, 0.012), Vector3(0, 0.03, 0)], ["b88a3a", Vector3(0.05, 0.02, 0.012), Vector3(0, 0.03, 0.03)]])
	load.position = Vector3(0, 0.07, 0.02)
	load.hide()
	model.add_child(load)

# The glove, palm down and to -Z, with the wrist, the bone, and the veins. The same for friends.
static func look() -> Node3D:
	var root := Node3D.new()
	root.scale = Vector3.ONE * BIG
	Armory.shape(root, "open", -1)
	root.add_child(Bodies.prop("hand_wrist", [["b98a6c", Vector3(0.062, 0.05, 0.05), Vector3(0, 0.004, 0.075)], ["6e0606", Vector3(0.066, 0.054, 0.012), Vector3(0, 0.004, 0.1)], ["8a1410", Vector3(0.05, 0.036, 0.016), Vector3(0, 0.004, 0.108)],
		["d8cdb0", Vector3(0.02, 0.018, 0.05), Vector3(-0.01, 0.008, 0.125)], ["d8cdb0", Vector3(0.012, 0.012, 0.036), Vector3(0.016, 0.0, 0.12)], ["8a1410", Vector3(0.012, 0.05, 0.01), Vector3(0.02, -0.02, 0.112), Vector3(0.4, 0, 0)],
		["0c0510", Vector3(0.009, 0.007, 0.14), Vector3(-0.02, 0.021, 0.0), Vector3(0, 0.12, 0)], ["0c0510", Vector3(0.009, 0.007, 0.12), Vector3(0.022, 0.021, 0.01), Vector3(0, -0.2, 0)], ["0c0510", Vector3(0.04, 0.007, 0.008), Vector3(0.002, 0.021, 0.02), Vector3(0, 0.5, 0)]]))
	Arena.show_in_the_dark(root)
	return root

func _physics_process(delta: float) -> void:
	if not is_instance_valid(me) or not is_instance_valid(arena):
		queue_free()
		return
	t += delta
	next -= delta
	fetched -= delta
	tripped -= delta
	if mood in ["strangles", "trips", "digs"] and (not is_instance_valid(prey) or prey.is_queued_for_deletion()):
		prey = null
		load.hide()
		on = false
		be("follows")
	gone = gone + delta if absf(position.y - me.position.y) > 3.5 and me.is_on_floor() else 0.0
	if gone > LOST:
		returns()
		return
	call(mood, delta)

func be(now: String) -> void:
	mood = now
	t = 0.0
	next = 0.0
	route.clear()

# --- Coming and going ---

func falls(delta: float) -> void:
	speed.y -= 18 * delta
	var to := position + speed * delta
	var hit: Dictionary = arena.ray(position, to + speed.normalized() * 0.05, Arena.SOLID)
	model.rotation += Vector3(9, 5, 7) * delta
	if hit and hit.normal.y > 0.5:
		position = hit.position
		arena.play("wrist_drop", position)
		arena.stains.drip(position + Vector3.UP * 0.1, 0.6)
		be("wakes")
	elif hit:
		speed = speed.bounce(hit.normal) * 0.4
	else:
		position = to

# On the back, still, a jerk, and over onto the palm.
func wakes(_delta: float) -> void:
	var over := smoothstep(1.3, 1.55, t)
	var jerks := maxf(sin(t * 21), 0) * 0.3 * smoothstep(0.7, 1.2, t) * (1 - over)
	model.rotation = Vector3(jerks, 0, lerpf(PI, 0, over) + jerks)
	model.position.y = 0.05 + 0.16 * sin(over * PI)
	if t > 0.7 and next <= 0 and t < 1.3:
		next = 0.25
		arena.play("glove_spasm", position, 1.14)
	if t > 1.8:
		arena.play("wrist_roll", position)
		be("fools")
		trick = 0

# Out of the ground near the player, before the player's eyes if there is room.
func returns() -> void:
	gone = 0.0
	on = false
	prey = null
	load.hide()
	var way: Vector3 = (-me.basis.z).rotated(Vector3.UP, 0.5)
	for far: float in [2.4, 1.6, 0.9]:
		var over: Vector3 = me.position + way * far + Vector3.UP * 0.8
		var hit: Dictionary = arena.ray(over, over + Vector3.DOWN * 1.6, Arena.SOLID)
		if hit and arena.ray(me.position + Vector3.UP * 0.8, over, Arena.WORLD).is_empty():
			position = hit.position
			break
		position = me.position
	reset_physics_interpolation()
	var dust = arena.burst(position + Vector3.UP * 0.05, Color("4a4038"), 24, 0.05)
	dust.shine = 0
	dust.direction = Vector3.UP
	dust.fastest = 3
	arena.play("wrist_earth", position)
	be("fools")
	trick = 0

# Medicine: the hand jumps up to the wrist.
func goes_home() -> void:
	arena.burst(position + Vector3.UP * 0.1, Arena.BLOOD, 16, 0.03).fastest = 3
	arena.play("last_sinew", position, 1.29, -4)
	queue_free()

# --- On the way ---

# One step towards that place, over the floor, around walls. False once the hand is there.
func goes(to: Vector3, delta: float, near := 0.35, hurry := 1.0) -> bool:
	var off := (to - position) * Vector3(1, 0, 1)
	if off.length() < near:
		lurch(0.0, delta)
		return false
	think -= delta
	if think <= 0:
		think = 0.4
		route.clear()
		if arena.ray(position + Vector3.UP * 0.3, to + Vector3.UP * 0.3, Arena.WORLD):
			route = arena.path(position, to)
	var spot := to
	while route.size() > 1 and arena.cell_of(position) == route[0]:
		route.pop_front()
	if route.size() > 1:
		spot = arena.cell_center(route[0].x, route[0].y)
	var way := ((spot - position) * Vector3(1, 0, 1)).normalized()
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1 - exp(-delta * 10))
	var step_on := SPEED * hurry * (0.35 + 0.65 * maxf(sin(gait), 0)) # in lurches: the wrist comes up, and the glove slaps down further on
	var there := position + way * step_on * delta
	var hit: Dictionary = arena.ray(there + Vector3.UP * 0.7, there + Vector3.DOWN * 1.2, Arena.SOLID)
	if not hit: # over an edge
		speed = way * SPEED
		be("falls")
		return true
	position = Vector3(there.x, lerpf(position.y, hit.position.y, 0.4), there.z)
	lurch(hurry, delta)
	return true

func lurch(much: float, delta: float) -> void:
	var before := gait
	gait += delta * HOPS * much
	var up := maxf(sin(gait), 0) if much > 0 else 0.0
	model.position.y = 0.03 + 0.09 * up
	model.rotation = Vector3(-0.55 * up + 0.12, 0, sin(gait * 0.5) * 0.18)
	if much > 0 and int(gait / TAU) != int(before / TAU):
		arena.play("glove_skip", position, randf_range(0.91, 1.21))
		if randf() < 0.35:
			arena.stains.drip(position + Vector3.UP * 0.05, 0.18)

# --- What the hand wants ---

# Where the hand likes to be: ahead of the player and to the left, where the player sees the hand.
func beside() -> Vector3:
	return me.position + me.basis * Vector3(-0.75, 0, -1.9)

func follows(delta: float) -> void:
	if wants_more():
		return
	var far := Vector2(position.x - me.position.x, position.z - me.position.z).length()
	if goes(beside(), delta, 1.0 if t > 0.5 else 0.4, clampf(far / 2.5, 0.75, 1.5)):
		return
	face(me.position - me.basis.z * 6, delta)
	if t > 3.0 and randf() < delta * 0.5:
		be("fools")
		trick = randi() % 3

# Something better to do. True if the hand has begun.
func wants_more() -> bool:
	if arena.over:
		return false
	for e: Node3D in arena.near(me.position, SEES):
		if e.health > 0 and e.crawling and fits(e):
			prey = e
			be("strangles")
			return true
	if tripped <= 0:
		for e: Node3D in arena.near(me.position, 6.0):
			if e.health > 0 and fits(e) and e.kind in Arena.Enemy.COMMON and e.reeling <= 0 and e.getting_up <= 0:
				prey = e
				be("trips")
				return true
	if fetched <= 0 and short() and not prey:
		var dead: Array = arena.near(me.position, 16.0, "bodies").filter(func(b: Node3D) -> bool: return absf(b.position.y - me.position.y) < 1.5)
		if dead:
			prey = dead.pick_random()
			be("digs")
			return true
		fetched = 2.0
	return false

func fits(e: Node3D) -> bool:
	return e.pieces.size() > 6 and not e.boss and not e.giant and e.rising <= 0 and not e.parts and not e.clutch and e.frozen <= 0 and not me.holds.keeps(e) and not (e.feud and e.feud.friend) and absf(e.position.y - position.y) < 1.5

func short() -> bool:
	var g: Dictionary = me.weapon()
	return g.stats.mag and not me.endless and g.reserve < g.stats.reserve * HUNGRY

func face(at: Vector3, delta: float) -> void:
	var way := (at - position) * Vector3(1, 0, 1)
	if way.length() > 0.1:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), 1 - exp(-delta * 7))

# At the throat of an enemy that crawls. The enemy can't get any further, and claws at nothing.
func strangles(delta: float) -> void:
	if prey.health <= 0 or prey.parts and t > 0.5 or not prey.crawling:
		drops_off()
		return
	var neck: Vector3 = prey.pieces[1].mesh.global_transform * Vector3(0, -0.16, -0.05) if not prey.pieces[1].has("gone") else prey.middle()
	if not on:
		if goes(neck, delta, 0.8, 1.7) and t < 8.0:
			return
		on = true
		arena.play("wrist_drop", position, 1.18)
	position = position.lerp(neck, 1 - exp(-delta * 18))
	model.position.y = 0
	model.rotation = Vector3(0.9 + sin(t * 34) * 0.12, 0, sin(t * 27) * 0.16)
	face(prey.position - prey.basis.z * -2, delta)
	prey.slow = 0.4
	prey.reeling = maxf(prey.reeling, 0.12)
	prey.attack = maxf(prey.attack, 0.6)
	if next <= 0:
		next = CHOKES.every
		arena.spray(neck, (Vector3.UP + prey.random_direction() * 0.5).normalized(), 0.6)
		arena.play("throat_lock", position, 0.88)
		prey.hurt(maxi(int(prey.max_health * CHOKES.share), 1))

func drops_off() -> void:
	speed = Vector3.ZERO
	if on:
		on = false
		speed = Vector3(randf_range(-1, 1), 2.6, randf_range(-1, 1))
	prey = null
	be("falls" if speed.y > 1 else "follows")

# A zombie on two feet, by the ankle.
func trips(delta: float) -> void:
	if prey.health <= 0 or not fits(prey) or t > 5:
		prey = null
		be("follows")
		return
	if goes(prey.position, delta, 0.5, 1.7):
		return
	tripped = TRIPS
	arena.play("ankle_jerk", position)
	arena.spray(position + Vector3.UP * 0.2, Vector3.UP, 0.7)
	var e := prey
	prey = null
	e.hurt(maxi(int(e.max_health * 0.1), 1))
	if e.health > 0:
		e.launch(-e.basis.z, 3.0)
	be("follows")

# Both ways of an errand: into the dead, and back with what was in the pockets there.
func digs(delta: float) -> void:
	if t > 9:
		prey = null
		fetched = FETCHES
		be("follows")
		return
	if not load.visible and goes(prey.position, delta, 0.45, 1.4):
		next = 1.1
		return
	model.rotation = Vector3(0.7 + sin(t * 30) * 0.3, sin(t * 17) * 0.4, 0)
	if next > 0:
		if Engine.get_physics_frames() % 12 == 0:
			arena.burst(position + Vector3.UP * 0.1, Arena.BLOOD, 6, 0.03).fastest = 2.5
			arena.play("wet_pocket", position, randf_range(0.83, 1.21))
		return
	load.show()
	prey = null
	be("brings")

func brings(delta: float) -> void:
	if goes(me.position, delta, 1.2, 1.5) and t < 12:
		return
	load.hide()
	fetched = FETCHES
	var g: Dictionary = me.weapon()
	if g.stats.mag and not g.has("away"):
		g.reserve = mini(g.reserve + maxi(g.stats.mag, 1), g.stats.reserve)
		arena.play("rounds_home")
		arena.hud.learn.call("hand_ammo")
	be("fools")
	trick = 1

# Nothing to do: a wave at the player, taps, or a roll over the back.
func fools(delta: float) -> void:
	face(me.position, delta)
	match trick:
		0: # stands on the wrist and waves
			var up := smoothstep(0, 0.25, t) * (1 - smoothstep(1.5, 1.75, t))
			model.position.y = 0.03 + 0.12 * up
			model.rotation = Vector3(1.45 * up, 0, sin(t * 12) * 0.5 * up)
		1: # hops on the spot
			model.position.y = 0.03 + 0.14 * absf(sin(t * 9)) * (1 - smoothstep(1.2, 1.7, t))
			model.rotation = Vector3(0, sin(t * 9) * 0.5, 0)
		_: # drums on the floor
			model.position.y = 0.03
			model.rotation = Vector3(0.35 * maxf(sin(t * 24), 0), 0, 0)
			if next <= 0:
				next = 0.26
				arena.play("glove_drum", position, randf_range(0.91, 1.12))
	if t > 1.8:
		be("follows")
	elif t > 0.4:
		wants_more()
