extends Node3D
# What spitters send at the player: a wobbling string of acid out of the mouth, or a lump of the spitter's own flesh. The orb drops in flight,
# drips on the way and splashes on landing.

const Arena := preload("res://game/arena.gd")
const ACID := Color("a6ff3a")
const DROP := 3.5 # how fast the orb falls

var arena: Node3D
var velocity := Vector3.ZERO
var life := 7.0
var flesh := false # torn off, not spat out
var at_enemies := false # a player holds the spitter by the throat, so the orb is for the other enemies
var ours := true # and the player here holds the spitter, so the orb hurts enemies here and nowhere else
var missed := false # the player slipped past the orb, so the orb is for the enemy behind the player (sidestep.gd)
var blobs: Array[MeshInstance3D] = []
var drips := CPUParticles3D.new()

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
