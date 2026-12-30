extends Node3D
# Of several players on the ropes (arrival.gd) the slowest is pulled out of the grave with a zombie on the leg. The zombie hurts nobody, and hangs on until
# the players have thrown three bones at the zombie, or until the edge of the roof scrapes the zombie off. Pretended friends hang on the ropes here as well.
# Every machine shows the zombie and every bone, and counts the hits alike: each player's machine says what the player there has hit.

const Arena := preload("res://game/arena.gd")
const Sitter := preload("res://game/sitter.gd")
const Pelt := preload("res://game/pelt.gd")
const CLIMBS := 0.7 # seconds after the pull until the zombie has the boot
const HITS := 3
const FLIES := 0.34 # seconds a bone is in the air
const WIDE := 0.26 # radians beside the middle of the view that still count as aimed at
const AGAIN := 0.55 # seconds between two bones of one player
const BOOTS := 1.62 # metres from the upper hand on the rope down to the ankle
const HANDS := 1.86 # and from the zombie's feet up to the zombie's hands

var arrival: Node3D
var arena: Node3D
var on := -1 # which rope
var zombie: Node3D
var since := 0.0
var shine := OmniLight3D.new() # on the zombie, from the side of the player's eyes, or the zombie is a dark thing before a dark street
var hits := 0
var jerk := 0.0
var falls := false
var speed := Vector3.ZERO
var bones: Array[Dictionary] = [] # {node, from, to, t}: seen from the helicopter
var rested := 0.0
var riders := {} # number: Sitter, the pretended friends on the ropes

func _init(of: Node3D) -> void:
	arrival = of
	arena = of.arena
	top_level = true

func _ready() -> void:
	shine.light_color = Color("ffd9ae")
	shine.omni_range = 3.2
	shine.light_energy = 0.0
	shine.add_to_group("bare")
	add_child(shine)
	var lobby: Node3D = arrival.lobby_of()
	for id: int in lobby.pretends if lobby else []:
		var one := Sitter.new(id, false)
		one.top_level = true
		one.up = 1.0
		one.hangs_from = Vector3.ZERO
		one.hide()
		add_child(one)
		one.begins(Sitter.HANGS)
		riders[id] = one

func climbs_on(which: int) -> void:
	on = which
	zombie = arena.make_enemy("walker")
	zombie.process_mode = PROCESS_MODE_DISABLED
	zombie.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	add_child(zombie)
	zombie.remove_from_group("enemies")
	zombie.hull.disabled = true
	zombie.rising = 0.0
	zombie.hide()

# The ankle that the zombie holds on to.
func ankle(u: float) -> Vector3:
	return arrival.hold(on, u) + Vector3(0.1, -BOOTS, 0.1)

func _physics_process(delta: float) -> void:
	rested -= delta
	jerk = move_toward(jerk, 0, delta * 2.5)
	for b in bones.duplicate():
		b.t += delta
		if b.t >= FLIES:
			bones.erase(b)
			b.node.queue_free()
			if b.at_zombie:
				is_hit()
	if arrival.stage == "hangs" and arrival.t < arrival.ROOF - 1 and rested <= 0 and Input.is_action_just_pressed("shoot"):
		throws()
	if not zombie or on < 0:
		return
	if arrival.pull(on) > 0.5 and not falls:
		since += delta
		if since > CLIMBS and since - delta <= CLIMBS:
			arena.play("scream", zombie.global_position, 0.9)
			arena.play("snatch_ankle", zombie.global_position)
			if on == arrival.mine():
				arrival.me.shake = 1.0
		if arrival.t > arrival.ROOF - 2.4: # the edge of the roof takes the zombie
			arena.play("rim_slap", zombie.global_position)
			lets_go(true)
	if falls:
		speed.y -= 9.8 * delta
		zombie.global_position += speed * delta
		zombie.rotation += Vector3(2.4, 1.1, 1.7) * delta
		if zombie.global_position.y < arrival.middle.y - 5 or zombie.global_position.y < arrival.now.origin.y - 160:
			zombie.queue_free()
			zombie = null

# A bone at the zombie, if the player looks at the zombie, or past everything.
func throws() -> void:
	rested = AGAIN
	var see: Transform3D = arrival.me.camera.global_transform
	var way := -see.basis.z
	var there := zombie != null and not falls and since > 0.2 and way.angle_to(middle() - see.origin) < WIDE
	var to := middle() if there else see.origin + way * 9 + Vector3.DOWN * 2
	hurls(see * Vector3(0.25, -0.15, -0.4), to, there)
	arrival.hands_in[0] = 0.35 # the right hand leaves the rope for a moment
	if arena.coop:
		arena.coop.net.tell("bone", [there])

# A friend has thrown (coop.gd).
func friend_throws(id: int, there: bool) -> void:
	var i: int = arrival.order.find(id)
	if i < 0 or bones.size() > 12:
		return
	var from: Vector3 = arrival.hold(i, 1.0) + Vector3(0, -0.1, 0)
	hurls(from, middle() if there and zombie else from + arrival.speed.normalized() * 6 + Vector3.DOWN * 6, there and zombie != null)

func hurls(from: Vector3, to: Vector3, at_zombie: bool) -> void:
	var bone := Pelt.thing(randi() % 2)
	add_child(bone)
	var home: Transform3D = arrival.now.affine_inverse()
	bones.append({node = bone, from = home * from, to = home * to, t = 0.0, at_zombie = at_zombie})
	arena.play("cast", from, 1.1)

func middle() -> Vector3:
	return zombie.global_position + zombie.global_basis.y * 1.2

func is_hit() -> void:
	if not zombie or falls:
		return
	hits += 1
	jerk = 1.0
	arena.play("club_bone", zombie.global_position, 0.9 + 0.1 * hits, 3)
	arena.play("snarl" if hits < HITS else "scream", zombie.global_position, 1.1)
	bleeds(18)
	if hits >= HITS:
		lets_go(false)

func lets_go(by_edge: bool) -> void:
	falls = true
	speed = arrival.speed * (0.7 if not by_edge else 0.1) + Vector3(randfn(0, 1), 1.0, randfn(0, 1)) - (arrival.out * -4 if by_edge else Vector3.ZERO)
	if by_edge:
		bleeds(60)

func bleeds(many: int) -> void:
	arena.quiet = true # every machine sheds the blood of the machine's own
	var blood = arena.burst(middle(), Arena.BLOOD, many, 0.06)
	blood.spread = 180
	blood.fastest = 5.0
	arena.quiet = false

func _process(delta: float) -> void:
	var u := Engine.get_physics_interpolation_fraction()
	var here: Transform3D = arrival.was.interpolate_with(arrival.now, u)
	for b in bones:
		var s := clampf(b.t / FLIES, 0, 1)
		b.node.global_transform = Transform3D(Basis.from_euler(Vector3(b.t * 19, b.t * 7, 0)), here * (b.from.lerp(b.to, s) + Vector3.UP * sin(s * PI) * 0.35))
	for id: int in riders:
		var i: int = arrival.order.find(id)
		var one: Sitter = riders[id]
		one.visible = i >= 0 and arrival.has_lifted(id) and arrival.t < arrival.OFF + 14
		if i >= 0:
			one.global_transform = Transform3D(Basis(Vector3.UP, PI + 0.9 * i), arrival.hold(i, u) + (Vector3.UP * 0.4 if arrival.t > arrival.OFF else Vector3.ZERO))
			one.pitch = sin(arrival.t * 0.8 + i) * 0.3
			one.yaw = sin(arrival.t * 0.5 + i * 2) * 1.2
			one.step(delta)
	if zombie and on >= 0:
		hangs(u, delta)
		shine.light_energy = 1.5 * smoothstep(0, CLIMBS, since)
		shine.global_position = middle() + (arrival.me.camera.global_position - middle()).limit_length(0.9)
	else:
		shine.light_energy = 0.0

# Both hands around the ankle, the legs in the wind, and the mouth at the boot.
func hangs(u: float, delta: float) -> void:
	var quick := 1 - exp(-delta * 12)
	var e = zombie
	e.visible = arrival.pull(on) > 0.4
	var t: float = arrival.t
	if not falls:
		var to := ankle(u)
		var up := smoothstep(0, CLIMBS, since)
		var swing := Vector3(sin(t * 2.1) * 0.12, 0, cos(t * 1.7) * 0.12) - (arrival.speed * 0.008 as Vector3).limit_length(0.3)
		var way := (Vector3.UP - swing + Vector3(sin(t * 40), 0, cos(t * 33)) * 0.12 * jerk).normalized()
		var x := way.cross(Vector3.FORWARD.rotated(Vector3.UP, t * 0.4)).normalized()
		e.global_transform = Transform3D(Basis(x, way, x.cross(way)), to - way * (HANDS + (1 - up) * 2.2))
	e.turn(0, 0.1 + sin(t * 3) * 0.1, 0, 0, quick)
	var head: Node3D = e.pieces[1].node
	head.rotation.x = lerpf(head.rotation.x, 0.9 + sin(t * 9) * 0.25, quick)
	for k in 2:
		var side := k * 2 - 1.0
		var to_body: Transform3D = e.body.global_transform.affine_inverse()
		var grip: Vector3 = to_body * ankle(u) + Vector3(side * 0.07, -0.06 * k, 0) if not falls else Vector3(side * 0.5, 1.8 + sin(t * 17 + k * 2) * 0.3, -0.3)
		e.reach(3 + k * 2, grip, Vector3(side, 0.2, 0.5), quick)
		e.reach(2 + k * 2, Vector3(side * 0.13, 0.12, 0.25 * sin(t * 7 + k * PI)), Vector3(0, 0, -1), quick)
