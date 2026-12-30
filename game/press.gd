extends Node3D
# Pack-a-Punch: a press made of gravestones. The press takes the player's gun, hammers the gun faster and faster, and holds out what became of the gun.
# The money and the taking back are in shop.gd.

const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Vents := preload("res://game/vents.gd")
const TIME := 5.0 # seconds the press takes
const IN := 0.6 # of which this long to fly in
const SIDES := [1.0, 1.7, 2.35, 2.9, 3.35, 3.7, 3.96] # when the hammers on both sides hit
const TOP := [1.35, 2.05, 2.65, 3.15, 3.55, 3.84, 4.06] # and the one above
const DONE := 4.3 # when the gun turns into the new gun
const BED := Vector3(0, 1.25, 0.06) # where the gun lies
const LONG := 0.92
const COLOR := Color("c04dff")

var arena: Node3D
var at := -1.0 # seconds since the press began, or below 0 when the press is empty
var offering := false # the press is waiting for the player to take the gun
var held := Node3D.new()
var from := Transform3D()
var id := ""
var fit := "" # what the gunsmith put on the gun
var whose := -1 # a friend's number, if the gun is the friend's. Only the friend can take the gun out
var level := 0
var hammers: Array[Node3D] = [] # left, right, top
var gears: Array[Node3D] = []
var steam: Array[GPUParticles3D] = []
var lamp := OmniLight3D.new()
var flare := Arena.mesh_box(Vector3.ONE, Arena.glow(Color("e9c4ff"), 4))
var motor: Node
var hum := 0.0

func _ready() -> void:
	for side: float in [-1, 1, 0]:
		var h := Node3D.new()
		if side:
			for b: Array in [[Vector3(0.24, 0.46, 0.44), Vector3.ZERO, "4d5358"], [Vector3(0.05, 0.5, 0.48), Vector3(-side * 0.1, 0, 0), "23262b"], [Vector3(0.3, 0.13, 0.13), Vector3(side * 0.26, 0, 0), "b8892f"]]:
				h.add_child(Arena.mesh_box(b[0], Arena.matte(Color(b[2])), b[1]))
		else: # a headstone, upside down
			for b: Array in [[Vector3(0.62, 0.3, 0.4), Vector3.ZERO, "6b726c"], [Vector3(0.46, 0.08, 0.36), Vector3(0, -0.18, 0), "6b726c"], [Vector3(0.07, 0.2, 0.02), Vector3(0, 0, 0.205), "2b2f2c"], [Vector3(0.2, 0.06, 0.02), Vector3(0, -0.03, 0.205), "2b2f2c"], [Vector3(0.15, 0.5, 0.15), Vector3(0, 0.38, 0), "b8892f"]]:
				h.add_child(Arena.mesh_box(b[0], Arena.matte(Color(b[2])), b[1]))
		add_child(h)
		hammers.append(h)
	for g: Array in [[Vector3(-0.72, 2.56, 0.2), 0.26], [Vector3(0.72, 2.56, 0.2), 0.26], [Vector3(-0.37, 2.68, 0.24), 0.13], [Vector3(0.37, 2.68, 0.24), 0.13]]:
		var wheel := Node3D.new()
		wheel.position = g[0]
		for k in 4:
			var spoke := Arena.mesh_box(Vector3(g[1] * 2.1, g[1] * 0.42, 0.08), Arena.matte(Color("b8892f" if g[1] > 0.2 else "8d949c")))
			spoke.rotation.z = k * PI / 4
			spoke.position.z = k * 0.002
			wheel.add_child(spoke)
		wheel.add_child(Arena.mesh_box(Vector3(g[1] * 0.5, g[1] * 0.5, 0.14), Arena.matte(Color("23262b"))))
		add_child(wheel)
		gears.append(wheel)
	for side: float in [-1, 1]:
		var s := Vents.jet("puff")
		s.position = Vector3(side * 0.72, 2.75, 0)
		steam.append(s)
		add_child(s)
	lamp.light_color = COLOR
	lamp.omni_range = 6
	lamp.position = BED + Vector3(0, 0.1, 0.5)
	flare.position = BED
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.hide()
	for part: Node3D in [held, lamp, flare]:
		add_child(part)
	pose(0)

# where: how the gun was held. by: which friend put the gun in, or -1 for the player.
func take(gun_id: String, gun_level: int, where: Transform3D, by := -1) -> void:
	id = gun_id
	whose = by
	fit = arena.player.weapon().get("fit", "") if by < 0 else ""
	level = gun_level
	from = global_transform.affine_inverse() * Transform3D(where.basis.orthonormalized(), where.origin)
	at = 0
	offering = false
	show_gun(level)
	for s in steam:
		s.emitting = true
	motor = arena.sounds.play_on("gears", global_position, 0.68)
	arena.play("forge_open", global_position + BED)

func show_gun(which: int) -> void:
	for old in held.get_children():
		old.queue_free()
	held.add_child(Guns.displayed(id, which, LONG, 1.8, fit))

func _exit_tree() -> void:
	if is_instance_valid(motor) and is_instance_valid(arena):
		arena.hush(motor)

func give_back() -> void:
	arena.hush(motor)
	at = -1
	whose = -1
	offering = false
	for old in held.get_children():
		old.queue_free()

func _physics_process(delta: float) -> void:
	var busy := at >= 0 and not offering
	hum = move_toward(hum, 1.0 if busy else 0.0, delta * 1.5)
	for k in gears.size():
		gears[k].rotation.z += delta * (0.25 + hum * (4 + maxf(at, 0) * 1.6)) * [1, -1, -2, 2][k]
	lamp.light_energy = lerpf(lamp.light_energy, 1.1 + sin(Time.get_ticks_msec() / 500.0) * 0.25 + hum * 1.2, 0.12)
	if offering:
		held.position = BED + Vector3(0, sin(Time.get_ticks_msec() / 420.0) * 0.03, 0.34)
		held.rotation.y += delta * 1.1
	if not busy:
		return
	var before := at
	at += delta
	pose(at)
	if is_instance_valid(motor):
		motor.pitch_scale = 0.68 + minf(at, DONE) * 0.18
	if before < IN and at >= IN:
		arena.play("vise", global_position + BED)
	for hit: float in SIDES + TOP:
		if before < hit and at >= hit:
			arena.only_here(strike.bind(hit in TOP))
	if before < DONE and at >= DONE:
		show_gun(level + 1)
		arena.only_here(arena.burst.bind(global_transform * BED, COLOR, 60, 0.048))
		arena.hush(motor)
		arena.play("flare", global_position + BED)
		arena.player.shake = maxf(arena.player.shake, 0.9 * closeness())
	if at >= TIME:
		offering = true
		for s in steam:
			s.emitting = false
		arena.play("quench", global_position + BED)

func closeness() -> float:
	return clampf(1.3 - global_position.distance_to(arena.player.position) / 8, 0, 1)

func strike(above: bool) -> void:
	lamp.light_energy = 7
	var spot := global_transform * BED
	for k in 1 if above else 2:
		var p = arena.burst(spot + (Vector3.UP * 0.15 if above else global_basis.x * (k * 2 - 1.0) * LONG / 2), Color("ffb040"), 22, 0.03)
		p.direction = global_basis.z + Vector3.UP * 0.5
		p.spread = 60
		p.fastest = 5
	arena.play("die_stamp" if above else "hammer", spot, randf_range(0.92, 1.08))
	arena.player.shake = maxf(arena.player.shake, 0.5 * closeness())
	held.rotation += Vector3(randfn(0, 0.12), randfn(0, 0.05), randfn(0, 0.07))

# How far out a hammer is at a moment, 1 when the hammer hits: the hammer draws back slowly and comes down fast.
static func blow(hits: Array, t: float) -> float:
	var last: float = hits[0] - 0.7
	for hit: float in hits:
		if t < hit:
			var u := clampf((t - last) / (hit - last), 0, 1)
			return maxf(1 - smoothstep(0, 0.5, u) if last >= hits[0] else 0.0, pow(clampf((u - 0.6) / 0.4, 0, 1), 3))
		last = hit
	return 1 - smoothstep(0, 0.35, t - last)

func pose(t: float) -> void:
	var out := blow(SIDES, t)
	hammers[0].position = Vector3(-lerpf(0.9, 0.6, out), BED.y, BED.z)
	hammers[1].position = Vector3(lerpf(0.9, 0.6, out), BED.y, BED.z)
	hammers[2].position = Vector3(0, lerpf(1.88, 1.53, blow(TOP, t)), BED.z)
	if at < 0:
		return
	if t < IN: # out of your hands and in
		var u := smoothstep(0, 1, t / IN)
		held.transform = from.interpolate_with(Transform3D(Basis.IDENTITY, BED), u)
		held.position.y += sin(u * PI) * 0.25
		held.rotate_object_local(Vector3.UP, u * TAU)
	else:
		held.position = BED + Vector3(randfn(0, 0.004), randfn(0, 0.004), 0) * hum
		held.rotation = Vector3(lerp_angle(held.rotation.x, 0, 0.1), lerp_angle(held.rotation.y, 0, 0.1), lerp_angle(held.rotation.z, 0, 0.1))
		held.scale = Vector3.ONE
	var glare := clampf(1 - absf(t - DONE) / 0.42, 0, 1)
	flare.visible = glare > 0
	flare.scale = Vector3.ONE * maxf(glare * glare * 0.75, 0.01)
	flare.rotation += Vector3(0.11, 0.17, 0.07)
	if glare > 0:
		lamp.light_energy = maxf(lamp.light_energy, 2 + glare * 10)
