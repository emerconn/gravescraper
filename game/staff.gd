extends RefCounted
# The necromancer's staff in the player's left hand, with the necromancer's dead hand still clenched round the staff. The staff falls when the necromancer dies or loses
# that arm (`drops_staff` in rites.gd) and lies there for a minute (`Lying`). F takes the staff by the stump of the dead forearm (grabs.gd). V lifts
# the staff, once: three friendly zombies get up (feud.gd), the light goes out, and the staff bursts.
# What the staff looks like is one number, `code`, as with an arm to beat enemies with (club.gd), and friends are told nothing else (mate.gd).

const Arena := preload("res://game/arena.gd")
const Club := preload("res://game/club.gd")
const Bodies := preload("res://game/bodies.gd")
const Feud := preload("res://game/feud.gd")
const COLOR := Feud.COLOR
const TIP := Vector3(0, -0.17, -1.06) # where the staff's light is, as the dead hand sees the light
const WOOD := "2a1d12"
const BONE := "9c8f69"
const LASTS := 60.0 # seconds that the staff lies there
const FADES := 4.0 # and the last seconds, in which the staff's light goes out
const LIFT := 0.35 # seconds from V until the ritual begins
const COMES := 0.3 # until the staff is where the player holds the staff
const GRIP := 0.21 # how far from the middle of the dead hand the player's fist is
# As the player's eyes see the staff: [where the fist is, which way the staff points].
const CARRIED := [Vector3(-0.54, -0.38, -0.68), Vector3(-0.2, 1.0, -0.5)]
const LIFTED := [Vector3(-0.38, -0.22, -0.72), Vector3(0.08, 0.7, -0.9)]

var me: CharacterBody3D
var arena: Node3D
var code := 0
var who := 0 # which necromancer the staff came from, for friends. 0: a necromancer friends don't know
var look: Look
var from: Transform3D
var t := 0.0
var lifting := -1.0 # seconds since V
var begun := false # the ritual, which begins only once
var refused := 0.0 # seconds that the tag still says why V does nothing
var light := Vector3.ZERO
var hum: Node
var over := false

# --- What the staff looks like ---

# The hand and the staff, a light that breathes, and two small skulls that turn round the light. The same on the floor, in the player's hand and in a friend's.
class Look extends Node3D:
	var hand := Node3D.new()
	var core := Arena.mesh_box(Vector3(0.1, 0.1, 0.13), Arena.glow(COLOR, 3), TIP)
	var lamp := OmniLight3D.new()
	var ring := Node3D.new()
	var bright := 1.0
	var clock := randf() * 9
	var pulse: AudioStreamPlayer3D
	func _init(number: int) -> void:
		add_child(hand)
		wears(number)
		add_child(wood(false))
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(core)
		lamp.light_color = COLOR
		lamp.omni_range = 4.5
		lamp.position = TIP
		add_child(lamp)
		ring.position = TIP
		add_child(ring)
		for k in 2:
			var skull := Arena.shown(Bodies.model("walker", k, "head").mesh, Arena.flesh)
			skull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			skull.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2).scaled(Vector3.ONE * 0.3), Vector3(0.24, 0, 0)).rotated(Vector3.BACK, k * PI)
			ring.add_child(skull)
	# The staff without the light, which burns separately.
	static func wood(lit := true) -> MeshInstance3D:
		var all := [[WOOD, Vector3(0.04, 0.04, 1.55), Vector3(0, -0.17, -0.2)]]
		if lit:
			all.append([Arena.glow(COLOR, 3), Vector3(0.1, 0.1, 0.13), TIP])
		for side: float in [-1, 1]:
			for k in 3:
				all.append([BONE, Vector3(0.025, 0.2 - k * 0.03, 0.025), Vector3(side * (0.1 - k * 0.012), -0.17, -0.98 - k * 0.07)])
			all.append([BONE, Vector3(0.09, 0.025, 0.025), Vector3(side * 0.05, -0.08, -0.98)])
			all.append([BONE, Vector3(0.09, 0.025, 0.025), Vector3(side * 0.05, -0.26, -0.98)])
		all.append([BONE, Vector3(0.05, 0.05, 0.16), Vector3(0, -0.17, -1.2)])
		return Bodies.prop("staff" if lit else "staff_unlit", all)
	func wears(number: int) -> void:
		Club.dress(hand, "hand", number)
	func _process(delta: float) -> void:
		clock += delta * (1 + maxf(bright - 1, 0) * 3)
		var breath := 0.5 + 0.5 * sin(clock * 2.2)
		if is_instance_valid(pulse):
			pulse.pitch_scale = 0.93 + 0.12 * breath
			pulse.volume_db = Arena.Sfx.LEVELS.staff_light + linear_to_db(maxf(0.001, bright * (0.43 + breath * 0.57)))
		core.scale = Vector3.ONE * (0.75 + 0.35 * breath) * bright
		core.visible = bright > 0.02
		lamp.light_energy = (1.0 + 1.0 * breath) * bright
		ring.rotation.z = clock * 1.1

# --- On the floor ---

class Lying extends RigidBody3D:
	var arena: Node3D
	var code := 0
	var who := 0
	var wave := 0
	var t := 0.0
	var look: Look
	var dropping := false
	var landed := false
	func _init() -> void:
		physics_interpolation_mode = Arena.GLIDES
		collision_layer = Arena.DEAD
		collision_mask = Arena.SOLID
		mass = 3
		continuous_cd = true
		for box: Array in [[Vector3(0.12, 0.12, 1.85), Vector3(0, -0.17, -0.35)], [Vector3(0.15, 0.36, 0.17), Vector3.ZERO]]:
			var shape := Arena.box_shape(box[0], box[1])
			add_child(shape)
		add_to_group("staffs")
	func worn() -> float: # for friends (`laid` in coop.gd)
		return code
	func _physics_process(delta: float) -> void:
		t += delta
		if not landed:
			if linear_velocity.y < -0.65:
				dropping = true
			elif dropping and linear_velocity.y > -0.21:
				arena.play("staff_floor", global_position)
				landed = true
		look.bright = clampf((LASTS - t) / FADES, 0, 1)
		var low: float = position.y - arena.floor_y(maxi(arena.wave, 1))
		if t > LASTS or low < -12 or arena.wave != wave and absf(low) > 2: # the staff fell off the tower, or the player is on another floor by now
			queue_free()

static func lies(where: Node3D, number: int, at: Transform3D, speed: Vector3, whose := 0) -> Lying:
	var b := Lying.new()
	b.arena = where
	b.code = number
	b.who = whose if whose else randi()
	b.wave = where.wave
	b.look = Look.new(number)
	b.add_child(b.look)
	b.transform = at.orthonormalized()
	b.linear_velocity = speed.limit_length(6)
	b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-3, 3), randf_range(-2, 2))
	where.game.add_child(b)
	b.look.pulse = where.sounds.play_on("staff_light", b.look.global_transform * TIP, 1.0, 0.0, b.look)
	if not whose and where.coop: # a staff that all machines lay down alone has a number already
		where.coop.lays(b)
	return b

# One of nobody's, for the console, tests and pictures.
static func out_of_nothing(where: Node3D, at: Vector3) -> Lying:
	return lies(where, Club.code_for("necromancer", 0, 1), Transform3D(Basis.from_euler(Vector3(0.2, randf() * TAU, 0.3)), at), Vector3.UP * 1.5)

# --- For grabs.gd and signs.gd ---

static func finds(player: CharacterBody3D, near: float, ahead: float) -> Node3D:
	if not player.fall.armed() or player.holds.has("staff") or player.holds.has("stump"):
		return null
	return player.grabs.closest(lying(player).filter(func(b: Lying) -> bool: return absf(b.global_position.y - player.global_position.y) < 1.5), near, ahead)

static func lying(player: CharacterBody3D) -> Array:
	return player.get_tree().get_nodes_in_group("staffs").filter(func(b: Lying) -> bool: return not b.is_queued_for_deletion())

static func takes(player: CharacterBody3D, b: Lying) -> void:
	var ritual := new(player, b.code, b.global_transform, b.who)
	if ritual.over:
		return
	b.queue_free()
	if player.arena.coop and b.who: # one for everybody
		player.arena.coop.net.tell("staff", [b.who])

# --- In the player's hand ---

func _init(player: CharacterBody3D, looks: int, at: Transform3D, whose := 0) -> void:
	me = player
	arena = me.arena
	if not me.holds.take("staff", self):
		over = true
		return
	code = looks
	who = whose
	from = at.orthonormalized()
	look = Look.new(code)
	look.top_level = true
	arena.game.add_child(look)
	look.global_transform = from
	light = from * TIP
	me.limbs.hold_on(fist, "fist")
	arena.play("staff_take")
	look.pulse = arena.sounds.play_on("staff_light", light, 1.0, 0.0, look)
	arena.hud.learn.call("staff")

# [which of LOOSE in mate.gd, the staff's code, where], for friends.
func seen() -> Array:
	return [["staff", code, look]]

func still() -> bool:
	return is_instance_valid(look)

# Why V would do nothing now, or "".
func idle() -> String:
	if arena.next or arena.collapse or arena.alive + arena.to_spawn <= 0:
		return "Save the staff for enemies"
	return ""

func says() -> String:
	if lifting >= 0 or me.grabs.what not in ["", "throat", "club"]: # what's before the player comes first
		return ""
	var why := idle()
	if why: # said for the first three staffs, and later only after V
		return why if refused > 0 or arena.hud.learnt("raised") < 3 else ""
	return "[V] Raise three friendly zombies, once" # always, because a staff is rare (the user)

# Something stronger wants that hand. Once the ritual has begun nothing can stop the ritual, and then there's nothing left to fall.
func let_go() -> void:
	if begun:
		bursts()
	else:
		falls()

# V kept down, R and whatever else puts down what the player beats enemies with. Not while the staff is up there.
func put_down() -> void:
	if lifting < 0:
		me.holds.drop("staff")

func falls() -> void:
	if ends():
		lies(arena, code, look.global_transform, me.velocity - me.basis.z * 1.5 + Vector3.UP)
		arena.play("staff_drop")
		look.queue_free()

# A friend had the staff first.
func loses() -> void:
	if not begun and ends():
		look.queue_free()

func ends() -> bool:
	if over:
		return false
	over = true
	arena.hush(hum)
	me.limbs.lets_go()
	me.holds.end("staff")
	return is_instance_valid(look)

# --- V ---

func hit() -> bool:
	if lifting >= 0 or t < COMES * 0.5:
		return true
	if idle():
		refused = 2.5
		arena.play("staff_dull")
		return true
	lifting = 0.0
	me.body.speed += Vector3(0.1, -0.2, 0.4)
	arena.hush(look.pulse)
	look.pulse = null
	hum = arena.play("staff_call", null, 1.0, 0.0, look)
	return true

func begins() -> void:
	arena.hud.learn.call("raised")
	var ritual := self # the ritual goes on without the player, and then the ritual still has to know where the light was
	begun = true
	Feud.raises(arena, func() -> Vector3: return ritual.light)
	me.rattle(0.4)

# The light goes out, the wood and the bones fly apart, and the dead hand falls.
func bursts() -> void:
	if not ends():
		return
	var at := look.global_transform
	for k in 6:
		var bits = arena.burst(at * Vector3(0, -0.17, 0.5 - k * 0.3), Color(WOOD if k < 4 else BONE), 12, 0.045)
		bits.shine = 0
		bits.fastest = 4.5
	var sparks = arena.burst(light, COLOR, 40, 0.04)
	sparks.fastest = 5.0
	arena.play_for_all("staff_burst", at.origin)
	arena.play("staff_dark", light)
	var m := MeshInstance3D.new()
	var hand: MeshInstance3D = look.hand.get_child(0)
	m.mesh = hand.mesh
	arena.gib_body(m, at, hand.get_aabb(), me.velocity - me.basis.z + Vector3.UP * 1.5)
	me.body.speed += Vector3(0, 0.2, 0.6)
	look.queue_free()

# --- Where the staff is ---

func pose() -> Array:
	var up := smoothstep(0, LIFT, lifting)
	var at: Vector3 = CARRIED[0].lerp(LIFTED[0], up)
	var way: Vector3 = CARRIED[1].lerp(LIFTED[1], up)
	if lifting >= 0: # the staff shakes, more and more
		var much := 0.004 + 0.014 * clampf(lifting / (LIFT + Feud.Raising.TAKES), 0, 1)
		at += Vector3(sin(lifting * 61), sin(lifting * 73 + 1), 0) * much
		way += Vector3(sin(lifting * 53), 0, sin(lifting * 67)) * much * 2
	else:
		way += Vector3(sin(t * 1.3) * 0.02, 0, sin(t * 0.9) * 0.03)
	at += me.arms.at + me.shove.at * 0.4 + Vector3(-me.wrist.at.y, me.wrist.at.x, 0) * 0.35 # the staff goes along with the player's steps, as the gun does
	at += me.PUMPS * me.pumps() * 0.6 * smoothstep(0, 1, me.dash)
	return [me.fall.wards(at), way.normalized()]

func fist() -> Transform3D:
	var eyes: Transform3D = me.camera.global_transform
	return me.limbs.clenched(eyes * (pose()[0] as Vector3), -eyes.basis.z)

# Every frame.
func show_at(_base: Vector3, delta: float) -> void:
	if not still() or arena.get_tree().paused:
		return
	delta = minf(delta, 0.05)
	t += delta
	refused -= delta
	var p := pose()
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var up: Vector3 = eyes.basis * (p[1] as Vector3)
	var out := (-eyes.basis.z).slide(up).normalized() # which way the dead forearm points, from the player's fist to the staff
	var to := Transform3D(Basis((-out).cross(-up), -out, -up), eyes * (p[0] as Vector3) + out * GRIP)
	look.global_transform = from.interpolate_with(to, smoothstep(0, COMES, t))
	light = look.global_transform * TIP
	if lifting < 0:
		return
	lifting += delta
	look.bright = 1 + 1.4 * smoothstep(0, LIFT + Feud.Raising.TAKES, lifting)
	if is_instance_valid(hum):
		hum.volume_db = Arena.Sfx.LEVELS.staff_call - 10.0 * (1.0 - smoothstep(0, LIFT + Feud.Raising.TAKES, lifting))
	if lifting >= LIFT and not begun:
		begins()
	if lifting >= LIFT + Feud.Raising.TAKES + 0.05:
		bursts()
