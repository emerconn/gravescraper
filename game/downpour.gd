extends Node3D
# What comes out of a bloated one (floater.gd): acid pours down on everyone underneath, friend or foe, and leaves a pool that
# goes on burning everybody who stands in the pool for a while.

const Arena := preload("res://game/arena.gd")
const Orb := preload("res://game/orb.gd")
const WIDE := 3.1 # metres to each side
const FALLS := 0.35 # seconds until the acid is down
const POURS := 1.0
const LASTS := 6.5
const HURTS := {you = 30, zombies = 140, bite = 4, bites = 16} # at once, and then every half second in the pool. The zombies' numbers grow with the floor

static var pools: Array[Mesh] = []

var arena: Node3D
var time := 0.0
var top := Vector3.ZERO
var landed := false
var ours := true # this player burst the floater: the acid hurts zombies only on this player's machine, or the acid would hurt once for each player
var bite := 0.6
var pool: MeshInstance3D

func _ready() -> void:
	top = position
	var floor_hit: Dictionary = arena.ray(position, position + Vector3.DOWN * 12, Arena.WORLD)
	if floor_hit: # or the floater is over a gap, and all the acid goes down to the street
		position = floor_hit.position
		pool = MeshInstance3D.new()
		pool.mesh = pool_mesh(randi() % 3)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.rotation.y = randf() * TAU
		pool.scale = Vector3.ONE * 0.01
		pool.position.y = 0.02
		add_child(pool)
	if get_tree().get_node_count_in_group("flashes") < 4:
		var light := OmniLight3D.new()
		light.light_color = Orb.ACID
		light.light_energy = 7
		light.omni_range = 9
		light.add_to_group("flashes")
		add_child(light)
		light.global_position = top
		var dim := light.create_tween()
		dim.tween_property(light, "position:y", 0.8, 0.4).set_ease(Tween.EASE_IN)
		dim.tween_property(light, "light_energy", 0.0, 1.6)
		dim.tween_callback(light.queue_free)

func _physics_process(delta: float) -> void:
	time += delta
	if time < POURS:
		arena.only_here(pour)
	if time >= FALLS and not landed:
		landed = true
		arena.only_here(land)
	if not pool:
		if time > POURS:
			queue_free()
		return
	if not landed:
		return
	pool.scale = Vector3.ONE * smoothstep(0, 0.5, time - FALLS) * smoothstep(0, 1.6, LASTS - time)
	if randf() < 0.35: # the pool boils
		var at := position + Vector3(randfn(0, 0.8), 0.05, randfn(0, 0.8)) * pool.scale.x
		arena.apart = true # everybody has this pool
		var b = arena.burst(at, Orb.ACID, 3, 0.07)
		arena.apart = false
		b.direction = Vector3.UP
		b.spread = 25
		b.slowest = 0.6
		b.fastest = 2.2
		b.life = 0.5
	bite -= delta
	if bite <= 0 and time < LASTS - 0.9:
		bite = 0.5
		if under(arena.player.position, 0.8):
			arena.player.hurt(HURTS.bite, position)
		for e in arena.near(position, WIDE) if ours else []:
			if e.rising <= 0 and under(e.position, 0.8):
				e.hurt(int(HURTS.bites * e.toughness(arena.wave)))
	if time > LASTS:
		queue_free()

func under(who: Vector3, share := 1.0) -> bool:
	return Vector2(who.x - position.x, who.z - position.z).length() < WIDE * share and absf(who.y - position.y) < 1.6

func pour() -> void:
	for size: float in [0.05, 0.1]:
		var off := Vector2.from_angle(randf() * TAU) * WIDE * 0.8 * sqrt(randf())
		var b = arena.burst(top + Vector3(off.x * 0.6, randf_range(-0.4, 0.3), off.y * 0.6), Orb.ACID, 12, size)
		b.shine = 0.9
		b.direction = Vector3(off.x * 0.12, -1, off.y * 0.12)
		b.spread = 16
		b.slowest = 3
		b.fastest = 8
		b.gravity = -11
		b.life = 0.62

func land() -> void:
	arena.play("downpour", position)
	for i in 16:
		var off := Vector2.from_angle(randf() * TAU) * WIDE * sqrt(randf()) * 1.15
		var hit: Dictionary = arena.ray(position + Vector3(off.x, 1.5, off.y), position + Vector3(off.x, -0.5, off.y), Arena.WORLD)
		if hit:
			arena.splat(hit.position, hit.normal, randf_range(0.3, 0.9), Color("5d8a1a"))
	if ours and pool:
		arena.rush.deafened(arena.blast.bind(position + Vector3.UP, WIDE + 0.5, int(HURTS.zombies * arena.Enemy.toughness(arena.wave)), false))
	var you: Vector3 = arena.player.position # anywhere on the acid's way down, because the acid goes through grating
	if Vector2(you.x - top.x, you.z - top.z).length() < WIDE and you.y < top.y and (not pool or you.y > position.y - 1.6):
		arena.player.hurt(HURTS.you, top)

# An uneven puddle of flat blocks: bright in the middle, dark at the rim.
static func pool_mesh(which: int) -> Mesh:
	while pools.size() < 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = pools.size() + 3
		var root := Node3D.new()
		for k in 34:
			var far := sqrt(rng.randf()) * WIDE * 0.82
			var way := Vector2.from_angle(k * 2.4) * far
			var bright := far < WIDE * 0.5
			root.add_child(Arena.mesh_box(Vector3(rng.randf_range(0.4, 1.1), 0.02 + (0.03 if bright else 0.0) + k * 0.0006, rng.randf_range(0.4, 1.1)), Arena.glow(Orb.ACID if bright and k % 2 else Color("5f9a18"), 0.7), Vector3(way.x, 0, way.y)))
		pools.append(Arena.merge(root).mesh)
		root.free()
	return pools[which]
