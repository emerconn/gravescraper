extends Node3D
# Judgement. The player rings a small bell, the clouds light up, and a pillar of fire comes down out of the clouds. The pillar goes wherever the player looks,
# but the pillar is slow and heavy, so the player has to draw the pillar through the enemies. The pillar burns through ceilings and crates, and burns the player too.

const Arena := preload("res://game/arena.gd")
const Nails := preload("res://game/nails.gd")
const COMES := 0.9 # seconds until the pillar is down
const LASTS := 7.5 # always so long, also with nobody there to burn: the player has paid for that (the user)
const PATIENT := 12.0 # seconds that a pillar called on the stairs waits up there for the first enemy
const GOES := 1.0
const WIDE := 1.7 # metres from the pillar's middle in which the fire hurts
const FAST := 8.5 # m/s the pillar follows the player with
const WIDER := 1.5 # times as wide with the HARSH VERDICT of the dead tree
const HUNTS := {wide = 0.6, hurts = 0.7, fast = 0.8, clear = 3.4} # the SECOND PILLAR, against the first pillar. clear: metres from the player that the second pillar never goes to
const TICK := 0.12
const HURTS := 34
const TALL := 90.0

var arena: Node3D
var velocity := Vector3.ZERO
var look: Node3D
var t := 0.0
var hunts := false # the SECOND PILLAR
var first: Node3D # and the pillar that the player draws through the enemies
var wide := WIDER if Nails.has("verdict") else 1.0
var left := LASTS # seconds the pillar still burns, for the display
var next := 0.0
var wave := 0 # the floor on which the pillar burns
var waits := -1.0 # called while no enemy was left: how long the pillar has waited for the next floor, -1 when the pillar waits for nothing
var marked := Vector3.INF
var lamp := OmniLight3D.new()

# A pillar one metre wide at the middle: the pillar's light, and rings that race down the pillar.
static func pillar() -> Node3D:
	var root := Node3D.new()
	var paint := Arena.Dressing.new({}, 0)
	root.add_child(Arena.mesh_box(Vector3(0.5, TALL, 0.5), Arena.glow(Color("fffbe8"), 5), Vector3.UP * TALL / 2))
	for k in 3:
		var shell := Arena.mesh_box(Vector3([0.85, 1.3, 1.9][k], TALL, [0.85, 1.3, 1.9][k]), paint.glass(["fff0b0", "ffb040", "ff6a18"][k], [0.42, 0.2, 0.1][k]), Vector3.UP * TALL / 2)
		shell.rotation.y = k * 0.5
		shell.name = "shell%d" % k
		root.add_child(shell)
	for m: MeshInstance3D in root.get_children():
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

# The bell in your hand.
static func model() -> Node3D:
	var root := Node3D.new()
	var paint := Arena.Dressing.new({}, 0)
	for b: Array in [[Vector3(0.2, 0.05, 0.2), Vector3(0, -0.08, 0), "c08a2a"], [Vector3(0.16, 0.12, 0.16), Vector3(0, 0, 0), "d8a848"], [Vector3(0.11, 0.05, 0.11), Vector3(0, 0.08, 0), "c08a2a"], [Vector3(0.035, 0.16, 0.035), Vector3(0, 0.18, 0), "4a2c18"], [Vector3(0.12, 0.035, 0.035), Vector3(0, 0.22, 0), "4a2c18"]]:
		root.add_child(Arena.mesh_box(b[0], paint.paint(b[2], 0.8), b[1]))
	root.add_child(Arena.mesh_box(Vector3(0.05, 0.05, 0.05), Arena.glow(Color("fff0b0"), 3), Vector3(0, -0.12, 0)))
	return root

func _ready() -> void:
	add_to_group("drones")
	look = pillar()
	if hunts:
		wide *= HUNTS.wide
	look.scale = Vector3(wide, 1, wide)
	add_child(look)
	look.hide()
	lamp.light_color = Color("ffc060")
	lamp.omni_range = 18
	lamp.light_energy = 0
	lamp.position.y = 2.5
	add_child(lamp)
	velocity = Vector3.ZERO
	wave = arena.wave
	if hunts:
		t = COMES * 0.4
		return
	rotation = Vector3.ZERO # the bell was in the player's hand
	var spot: Variant = goal()
	position = spot if spot != null else arena.player.position - arena.player.basis.z * 7
	arena.city.bolt.glow(1.0, position)
	arena.play_for_all("sentence", position)
	wave = arena.wave
	if arena.is_cleared():
		waits = 0.0
		arena.hud.announce("JUDGEMENT WAITS\nfor the next enemy")

# The second pillar comes down beside the first, and goes for enemies alone.
func brings() -> void:
	var other: Node3D = get_script().new()
	other.arena = arena
	other.hunts = true
	other.first = self
	other.position = position + arena.player.basis.x * (4.5 if randf() < 0.5 else -4.5)
	arena.game.add_child(other)
	other.name = "judge"
	arena.player.kit.flying.append(other)

# The nearest enemy the second pillar may go to, and never the player.
func prey() -> Variant:
	var least := INF
	var found: Variant = null
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var far: float = e.position.distance_to(position) + 14 * float(is_instance_valid(first) and e.position.distance_to(first.position) < 5) # the first pillar has that enemy already
		if e.health > 0 and e.rising <= 0.5 and far < least and e.position.distance_to(arena.player.position) > HUNTS.clear and absf(e.position.y - position.y) < 6 and not arena.player.holds.keeps(e):
			least = far
			found = e.position
	return found

# Where you look, if there's something to stand on.
func goal() -> Variant:
	if hunts:
		return prey()
	var me = arena.player
	var from: Vector3 = me.camera.global_position
	var hit: Dictionary = arena.ray(from, from - me.camera.global_basis.z * 60, Arena.SOLID)
	if not hit:
		return null
	var at: Vector3 = hit.position + hit.normal * 0.4
	var under: Dictionary = arena.ray(at + Vector3.UP * 0.2, at + Vector3.DOWN * 9, Arena.SOLID)
	return under.position if under else null

func _physics_process(delta: float) -> void:
	if wave != arena.wave: # up on the next floor, and the pillar comes along
		wave = arena.wave
		position = arena.player.position - arena.player.basis.z * 7
	if waits >= 0: # in the clouds, until there is an enemy to burn
		waits += delta * float(not arena.is_cleared())
		if int(t * 0.7) != int((t + delta) * 0.7):
			arena.city.bolt.glow(0.5, position)
		t += delta
		if arena.is_cleared() or arena.alive == 0 and waits < PATIENT:
			return
		waits = -1.0
		t = 0.0
	t += delta
	left = clampf(COMES + LASTS - t, 0, LASTS)
	var to: Variant = goal()
	if to != null and not arena.over:
		var off: Vector3 = (to - position) * Vector3(1, 0, 1)
		if hunts and position.distance_to(arena.player.position) < HUNTS.clear: # round the player
			off = (position - arena.player.position) * Vector3(1, 0, 1)
		velocity = velocity.lerp((off * 4).limit_length(FAST * (HUNTS.fast if hunts else 1.0)), 1 - exp(-delta * 5))
	else:
		velocity *= 0.95
	position += velocity * delta
	var under: Dictionary = arena.ray(position + Vector3.UP * 2.6, position + Vector3.DOWN * 5, Arena.SOLID)
	if under:
		position.y = lerpf(position.y, under.position.y, 0.4)
	if t < COMES:
		var spark = arena.burst(position + Vector3(randfn(0, 0.8), 0.1, randfn(0, 0.8)), Color("ffd070"), 4, 0.05)
		spark.direction = Vector3.UP
		spark.fastest = 7
		return
	if not look.visible:
		look.show()
		arena.play_for_all("pillar_down", position)
		arena.player.rattle(1.2)
		arena.explode(position + Vector3.UP * 0.5, 4.0)
		if Nails.has("second") and not hunts:
			brings()
	if t > COMES + LASTS + GOES:
		queue_free()
		return
	if t > COMES + LASTS:
		if t - delta <= COMES + LASTS:
			arena.hush(get_node_or_null("motor_inferno"))
			arena.play_for_all("extinct", position)
		return
	if arena.shell and position.y > arena.shell.global_position.y - 1:
		arena.shell.open_roof(position, 0.5)
	arena.sounds.engine(self, "inferno", 0.85 + 0.03 * velocity.length(), -10 * smoothstep(LASTS - 0.7, LASTS, t - COMES))
	scorch()
	next -= delta
	if next <= 0:
		next = TICK
		burn()

func burn() -> void:
	var hurts := int(HURTS * (HUNTS.hurts if hunts else 1.0) * sqrt(arena.Enemy.toughness(arena.wave)))
	for e in arena.near(position, WIDE * wide + 0.8):
		if e.rising > 1.2 or arena.player.holds.keeps(e):
			continue
		var dead: bool = e.health <= hurts
		arena.player.smith.light(e, 4.0, hurts / 3)
		e.hurt(hurts)
		if dead and is_instance_valid(e) and e.health <= 0 and not e.boss:
			arena.later.append([e.get_instance_id(), "blow_apart", [0.5]])
	arena.rest.scorched(position, WIDE * wide)
	arena.smash(arena.cell_of(position), velocity.normalized() + Vector3.UP * 0.5)
	var me = arena.player
	var far: float = (me.position - position).length()
	me.rattle(clampf(0.75 - far / 18, 0, 0.6))
	if far < WIDE * wide and not me.suit and me.safe <= 0:
		me.hurt(14, position)

func scorch() -> void:
	if marked.distance_to(position) > 0.55:
		marked = position
		arena.mark(position + Vector3.UP * 0.02, Vector3.UP, randf_range(1.6, 2.4) * wide, Arena.SOOT, 1)
	if Engine.get_physics_frames() % 2:
		var fire = arena.burst(position + Vector3.UP * 0.2, Color(["ff6a18", "ffb040"][randi() % 2]), 7, 0.36)
		fire.shine = 2.4
		fire.direction = Vector3.UP * 0.7
		fire.spread = 80
		fire.slowest = 3
		fire.fastest = 9
		fire.gravity = 3
		fire.life = 0.5
		fire.shrinks = true
	if Engine.get_physics_frames() % 5 == 0:
		var smoke = arena.burst(position + Vector3.UP * 0.6, Color("2a2420"), 4, 0.5)
		smoke.direction = Vector3.UP
		smoke.spread = 60
		smoke.fastest = 4
		smoke.gravity = 1.5
		smoke.life = 1.5
		smoke.shrinks = true

func swept(_way: Vector3) -> void:
	queue_free()

func _process(_delta: float) -> void:
	if not look.visible:
		return
	var much := smoothstep(COMES + LASTS + GOES, COMES + LASTS, t) * smoothstep(COMES, COMES + 0.15, t)
	show_pillar(look, t, much)
	lamp.light_energy = 9 * much * (0.85 + 0.15 * sin(t * 37))

# How the pillar flickers, here and on friends' screens.
static func show_pillar(light_pillar: Node3D, clock: float, much: float) -> void:
	for k in 3:
		var shell: Node3D = light_pillar.get_node("shell%d" % k)
		shell.rotation.y = clock * [2.3, -1.7, 1.1][k]
		var wide := (1 + 0.12 * sin(clock * [41, 29, 19][k])) * much
		shell.scale = Vector3(wide, 1, wide)
	light_pillar.get_child(0).scale = Vector3(much, 1, much)
