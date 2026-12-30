extends Node3D
# What spitters send at the player: a wobbling string of acid out of the mouth, or a lump of the spitter's own flesh. The orb drops in flight,
# drips on the way and splashes on landing. The functions at the end take the spitter: how a spitter gets ready, spits or throws, and chokes when hit.

const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Gore := preload("res://game/gore.gd")
const ACID := Color("a6ff3a")
const DROP := 3.5 # how fast the orb falls
const SPIT := 6.5 # how fast acid flies: slow enough to see coming and step aside
const THROWS := 0.3 # how often the spitter throws a piece of the spitter's own body instead

var arena: Node3D
var velocity := Vector3.ZERO
var life := 7.0
var flesh := false # torn off, not spat out
var at_enemies := false # a player holds the spitter by the throat, so the orb is for the other enemies
var ours := true # and the player here holds the spitter, so the orb hurts enemies here and nowhere else
var turned := false # to the way the orb flies
var missed := false # the player slipped past the orb, so the orb is for the enemy behind the player (sidestep.gd)
var blobs: Array[MeshInstance3D] = []
var drips := CPUParticles3D.new()

func _init() -> void:
	physics_interpolation_mode = Arena.GLIDES

func _ready() -> void:
	add_to_group("acid")
	var acid := Arena.glow(ACID, 1.1)
	var dark := Arena.glow(Color("4f8a12"), 0.7)
	if flesh:
		for b: Array in [[Vector3(0.24, 0.2, 0.26), Vector3.ZERO, Arena.matte(Color("7a1414"))], [Vector3(0.15, 0.16, 0.14), Vector3(0.1, 0.07, 0.05), Arena.matte(Color("93b548"))],
				[Vector3(0.13, 0.1, 0.2), Vector3(-0.1, -0.05, 0.02), acid], [Vector3(0.05, 0.26, 0.05), Vector3(0.02, 0.02, -0.1), Arena.matte(Color("d2c6a2"))]]:
			blobs.append(Arena.mesh_box(b[0], b[2], b[1]))
	else: # a big blob in front, smaller blobs strung out behind
		for k in 6:
			var blob := Arena.mesh_box(Vector3.ONE * (0.2 - k * 0.026), acid if k % 2 == 0 else dark, Vector3(0, 0, k * 0.15))
			blob.rotation = Vector3(k * 0.7 + 0.6, k * 1.1, 0.78)
			blobs.append(blob)
			for side: float in [-1, 1]: # lumps on the blob, so the blob is never a plain block
				blob.add_child(Arena.mesh_box(Vector3.ONE * (0.11 - k * 0.012), dark if k % 2 == 0 else acid, Vector3(side * 0.08, side * 0.06, 0.05 * side)))
	for b in blobs:
		add_child(b)
	drips.mesh = Arena.box_mesh(Vector3.ONE * 0.055)
	drips.material_override = acid
	drips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drips.amount = 14
	drips.lifetime = 0.7
	drips.local_coords = false
	drips.direction = Vector3.DOWN
	drips.spread = 40
	drips.initial_velocity_min = 0.2
	drips.initial_velocity_max = 0.9
	drips.scale_amount_min = 0.4
	add_child(drips)

# Sets off so that the orb comes down on something.
func aim(at: Vector3, speed: float) -> void:
	var to := at - position
	velocity = to.normalized() * speed - arena.lean.down * DROP * to.length() / speed / 2

func _physics_process(delta: float) -> void:
	velocity += arena.lean.down * DROP * delta
	var next := position + velocity * delta
	var hit: Dictionary = arena.ray(position, next, Arena.WORLD | (Arena.ENEMY if at_enemies or missed else Arena.PLAYER))
	life -= delta
	if hit and hit.collider == arena.player:
		if arena.player.suit:
			arena.player.suit.burnt(position)
		arena.player.hurt(10, position - velocity)
	elif hit and hit.collider.get("clutch"): # the enemy the player is holding, or the enemy who stands over the player at the edge
		hit.collider.clutch.catches(10, position - velocity)
	elif hit and missed and not at_enemies and (hit.collider is CharacterBody3D or hit.collider.has_meta("zombie")):
		burns(hit.collider if hit.collider is CharacterBody3D else hit.collider.get_meta("zombie"))
	if at_enemies and ours and (hit or life <= 0):
		eats(hit.position if hit else position)
	if hit or life <= 0:
		arena.only_here(splash.bind(hit)) # everybody has this one
		queue_free()
		return
	position = next
	if flesh:
		rotation += Vector3(9, 4, 6) * delta
		return
	look_at(position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)
	if not turned: # the string of acid doesn't swing round on the first step
		turned = true
		reset_physics_interpolation()
	for k in blobs.size(): # the string of acid wobbles, and the tail whips about
		var t := life * 13 - k * 1.1
		blobs[k].scale = Vector3(1 + sin(t) * 0.22, 1 - sin(t) * 0.22, 1.15)
		blobs[k].position = Vector3(sin(t * 0.7) * 0.03 * k, cos(t * 0.9) * 0.03 * k, k * 0.15)

# The acid eats into every enemy there, and the burnt enemies don't see where to go.
func eats(at: Vector3) -> void:
	for e in arena.near(at + Vector3.DOWN * 0.9, 1.9):
		if arena.player.holds.keeps(e) or e.rising > 0:
			continue
		if not e.boss and e.pieces.size() >= e.own:
			e.wound([0, 0, 3, 5].pick_random(), Vector3(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15), -0.1), 45)
		e.slow = 2.0
		e.hurt(int(45 * e.toughness(arena.wave)))
		if e.health > 0:
			e.stagger(velocity, 5)

# What was meant for the player's face, in another enemy's face.
func burns(e: CharacterBody3D) -> void:
	arena.play("acid_face", position)
	if e.pieces.size() >= 11 and not e.giant:
		for i: int in [0, 1]:
			if not e.pieces[i].has("gone"):
				e.wound(i, Vector3(randf_range(-0.08, 0.08), 0.05, -0.12), 60)
	e.hurt(int(e.max_health * 0.5) if not e.boss else 60)
	if e.health > 0:
		e.stagger(velocity, 9)

func splash(hit: Dictionary) -> void:
	arena.play("acid_meat" if flesh else "acid", position)
	arena.burst(position, ACID, 22, 0.048)
	arena.burst(position, Color("5f8f1c"), 12, 0.08)
	if flesh:
		arena.spray(position, Vector3.UP, 0.8)
	if hit and hit.collider != arena.player:
		for i in 4:
			var off := Vector3(randfn(0, 0.22), randfn(0, 0.22), randfn(0, 0.22))
			arena.splat(hit.position + off - hit.normal * off.dot(hit.normal), hit.normal, randf_range(0.2, 0.55), Color("6f9c20"))

static func begin_cast(e: Enemy) -> void:
	e.attack = randf_range(2.8, 4.2)
	e.casting = 0.0
	var arms := [0, 1].filter(func(k: int) -> bool: return not e.armless(3 + k * 2))
	e.throwing = arms.pick_random() if arms and randf() < THROWS else -1
	e.acid_breath = e.arena.play("retch" if e.throwing < 0 else "belly_hand", e.mouth(), e.throat)

# The spitter was hit while spitting or throwing.
static func spoil(e: Enemy) -> void:
	if e.casting < Enemy.CAST.gone: # the acid goes down the wrong way
		e.arena.play("choke_back", e.mouth(), e.throat)
		e.arena.burst(e.mouth(), ACID, 14, 0.05)
		e.stop_casting()
		e.attack = maxf(e.attack, 1.6)

# Getting ready to spit or throw, and then spitting or throwing.
static func cast(e: Enemy, delta: float) -> void:
	var before := e.casting
	e.casting += delta
	if e.crawling:
		e.stop_casting()
		return
	if e.throwing >= 0 and before < 0.32 and e.casting >= 0.32: # digs into the spitter's own belly
		Gore.carve(e.pieces[0], Vector3(randf_range(-0.12, 0.12), -0.08, -0.2), 0.13)
		e.settle(0)
		e.arena.spray(e.mouth() + Vector3.DOWN * 0.6, -e.basis.z, 0.9)
		e.arena.play("dig_out", e.position + Vector3.UP, e.throat)
		if e.casting < 0 or e.health <= 0: # the digging killed the spitter
			return
		e.lump = Arena.mesh_box(Vector3(0.22, 0.2, 0.22), Arena.matte(Color("7a1414")), Vector3(0, -0.26, -0.04))
		e.lump.add_child(Arena.mesh_box(Vector3(0.13, 0.12, 0.13), Arena.glow(ACID, 2.5), Vector3(0.07, 0.05, -0.05)))
		e.pieces[8 + e.throwing * 2].mesh.add_child(e.lump)
	elif e.throwing < 0 and e.casting < Enemy.CAST.gone and int(before * 14) != int(e.casting * 14): # the acid runs over
		e.arena.burst(e.mouth(), ACID, 1, 0.045)
	if before < Enemy.CAST.gone and e.casting >= Enemy.CAST.gone:
		spit(e)
	if e.casting >= Enemy.CAST.over:
		e.stop_casting()

static func stop_casting(e: Enemy) -> void:
	if is_instance_valid(e.acid_breath):
		e.arena.hush(e.acid_breath)
	e.casting = -1.0
	e.pieces[0].mesh.scale = Vector3.ONE
	if is_instance_valid(e.lump):
		e.lump.queue_free()
	e.lump = null

# The spitter leans back while the belly swells, then snaps forwards. Or the spitter reaches into the belly, winds up and throws.
static func cast_pose(e: Enemy) -> void:
	var t: float = e.casting / Enemy.CAST.gone
	if e.throwing < 0:
		var full := smoothstep(0, 0.95, t) if t < 1 else 0.0
		e.pieces[0].mesh.scale = Vector3(1 + full * 0.16, 1 + full * 0.05, 1 + full * 0.42 + sin(e.casting * 30) * 0.03 * full)
		if t < 1:
			e.turn(0, 0.62 * full, 0, sin(e.casting * 24) * 0.04, 0.35)
			e.turn(1, 0.45 * full + sin(e.casting * 21) * 0.1, 0, 0, 0.35)
		elif e.casting < Enemy.CAST.gone + 0.24:
			e.turn(0, -0.85, 0, 0, 0.75)
			e.turn(1, 0.62, 0, 0, 0.75)
		for k in 2: # arms back, then flung behind the spitter
			e.turn(3 + k * 2, -0.5 * full if t < 1 else -1.0, 0, (k * 2 - 1) * (0.35 + 0.4 * full), 0.3)
		return
	var i := 3 + e.throwing * 2
	var side := e.throwing * 2 - 1.0
	if e.casting < 0.36: # into the belly
		e.reach(i, Vector3(0, 0.95, -0.3), Vector3(side, -0.4, 0.3), 0.5)
		e.turn(0, -0.35, side * 0.3, 0, 0.3)
		e.turn(1, -0.4, 0, 0, 0.3)
	elif t < 1: # back and up
		e.turn(i, 2.9, 0, side * 0.4, 0.3)
		e.turn(i + Enemy.LOWER, 1.1, 0, 0, 0.3)
		e.turn(0, 0.35, side * -0.7, 0, 0.3)
		e.turn(1, 0.1, side * 0.5, 0, 0.3)
	elif e.casting < Enemy.CAST.gone + 0.26: # and over the top
		e.turn(i, 0.6, 0, side * -0.3, 0.7)
		e.turn(i + Enemy.LOWER, 0.1, 0, 0, 0.7)
		e.turn(0, -0.75, side * 0.7, 0, 0.7)

static func spit(e: Enemy) -> void:
	var orb := new()
	orb.arena = e.arena
	orb.flesh = e.throwing >= 0
	orb.position = e.lump.global_position if is_instance_valid(e.lump) else e.mouth()
	if is_instance_valid(e.lump):
		e.lump.queue_free()
	orb.aim(e.arena.player.position + Vector3.UP * 1.25, SPIT * (1.35 if orb.flesh else 1.0))
	e.arena.game.add_child(orb)
	if e.arena.coop:
		e.arena.coop.net.tell("spit", [orb.position, orb.velocity, orb.flesh, false])
	e.arena.play("lob" if orb.flesh else "spit", orb.position)
