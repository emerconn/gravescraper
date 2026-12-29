extends Node3D
# What stands and drifts around the circle of graves in the lobby (lobby.gd): crooked stones and crosses, dead trees, red grave candles, an iron fence with a gate,
# and mist on the ground. The mist is the mist of the tower's floors (mist.gd) once more: the mist gives way around every player and around the dead who come up,
# a grave that breaks open blows the mist aside, and the rotor of the helicopter blows all of the mist away.

const Arena := preload("res://game/arena.gd")
const Dressing := preload("res://game/dressing.gd")
const Plot := preload("res://game/plot.gd")
const DEEP := Plot.DEEP
const FENCE := 21.0 # metres from the middle of the circle to each side
const BARS := 0.62 # metres from bar to bar
const MISTY := 26.0 # metres, how far the mist reaches to each side
const THICK := 0.13
const KNEE := 0.95 # metres, how high the mist lies
const SWEEPS := 5.0 # seconds until the mist is back
const LIT := 7 # so many stones have candles,
const WARM := 3 # and the candles of so many stones light the ground

var lobby: Node3D
var mist := FogVolume.new()
var look := ShaderMaterial.new()
var blasts: Array[Array] = [] # [where, how far, seconds]
var lights: Array[OmniLight3D] = []
var clock := randf() * 50

func _init(of: Node3D) -> void:
	lobby = of

func _ready() -> void:
	plant()
	fences()
	look.shader = lobby.arena.mist.material.shader
	mist.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	mist.size = Vector3(MISTY * 2, 5.0, MISTY * 2)
	mist.position = Vector3(0, DEEP + 1.0, -lobby.ROUND)
	mist.material = look
	add_child(mist)
	var middle := to_global(mist.position)
	look.set_shader_parameter("ground", middle.y - 1.0)
	look.set_shader_parameter("edge", Vector4(middle.x - MISTY + 5, middle.z - MISTY + 5, middle.x + MISTY - 5, middle.z + MISTY - 5))
	look.set_shader_parameter("knee", KNEE)

func plant() -> void:
	var d := Dressing.new({}, 72)
	d.stuff = "worn"
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var candles := 0
	for i in 52:
		var a := rng.randf() * TAU
		var far := rng.randf_range(9.6, 20.0)
		var at := Vector3(sin(a) * far, DEEP, cos(a) * far - lobby.ROUND)
		var paint := d.paint(["4f5652", "3f4643", "5a615c"][rng.randi() % 3])
		var tall := rng.randf_range(0.8, 1.9)
		var lean := Vector3(rng.randfn(0, 0.1), rng.randfn(a, 0.4), rng.randfn(0, 0.12))
		if i % 3 == 0:
			d.add(Vector3(0.2, tall * 1.3, 0.18), at + Vector3.UP * tall * 0.6, paint, lean)
			d.add(Vector3(0.85, 0.2, 0.18), at + Basis.from_euler(lean) * Vector3.UP * tall * 0.95, paint, lean)
		else:
			d.add(Vector3(0.85, tall * 0.8, 0.2), at + Vector3.UP * tall * 0.38, paint, lean)
			d.add(Vector3(0.62, tall * 0.18, 0.2), at + Basis.from_euler(lean) * Vector3.UP * tall * 0.86, paint, lean)
		if far < 15 and candles < LIT: # on the side of the players
			burns(d, at + Vector3(-sin(a), 0, -cos(a)) * 0.5, candles < WARM)
			candles += 1
	for at: Vector3 in [Vector3(-11.5, DEEP, -13.5), Vector3(12.5, DEEP, -14), Vector3(-13, DEEP, 1.5), Vector3(10.5, DEEP, 5)]:
		lobby.grave.limb(d, rng, at, Vector3(rng.randf_range(-0.15, 0.15), 1, rng.randf_range(-0.1, 0.1)), rng.randf_range(1.7, 2.3), 0.38, 5)
	Arena.batch(self, d.boxes)

# Red glasses with a flame inside, as on every old grave, and wax that has run down.
func burns(d: Dressing, at: Vector3, warm: bool) -> void:
	for k in d.rng.randi_range(2, 4):
		var there := at + Vector3(d.some(-0.35, 0.35), 0, d.some(-0.2, 0.2))
		var tall := d.some(0.12, 0.26)
		d.add(Vector3(0.12, 0.05, 0.12), there + Vector3.UP * 0.03, d.paint("1c1f22"))
		d.add(Vector3(0.095, tall, 0.095), there + Vector3.UP * (0.05 + tall / 2), Arena.glow(Color("c81a0c"), 1.5))
		d.add(Vector3(0.035, 0.07, 0.035), there + Vector3.UP * (0.08 + tall), Arena.glow(Color("ffa040"), 4.0))
	if not warm:
		return
	var light := OmniLight3D.new()
	light.position = at + Vector3.UP * 0.5
	light.light_color = Color("ff4a22")
	light.omni_range = 4.2
	light.add_to_group("bare") # no shadow is worth the price that far away
	add_child(light)
	lights.append(light)

# Iron bars with points, some bent and some gone, and the gate that stands open behind the sign.
func fences() -> void:
	var d := Dressing.new({}, 73)
	var iron := d.paint("15181a", 0.2)
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI / 2)
		for k in int(FENCE * 2 / BARS):
			var along := -FENCE + k * BARS
			if side == 0 and absf(along) < 2.2 or d.rng.randf() < 0.06: # the gate, and gaps
				continue
			var at := turn * Vector3(along, 0, -FENCE) + Vector3(0, DEEP, -lobby.ROUND)
			var bent := Vector3(d.some(-0.05, 0.05), side * PI / 2, d.some(-0.05, 0.05) if d.rng.randf() < 0.85 else d.some(-0.4, 0.4))
			var tall := d.some(1.9, 2.1)
			d.add(Vector3(0.05, tall, 0.05), at + Vector3.UP * tall / 2, iron, bent)
			d.add(Vector3(0.1, 0.16, 0.05), at + Basis.from_euler(bent) * Vector3.UP * tall, iron, bent)
		for high: float in [0.35, 1.6]:
			for half: float in [-1, 1]:
				d.add(Vector3(FENCE - 2.2, 0.06, 0.05), turn * Vector3(half * (FENCE + 2.2) / 2, high, -FENCE) + Vector3(0, DEEP, -lobby.ROUND), iron, Vector3(0, side * PI / 2, 0))
	var gate := Vector3(0, DEEP, -lobby.ROUND - FENCE)
	for side: float in [-1, 1]:
		d.add(Vector3(0.5, 3.4, 0.5), gate + Vector3(side * 2.5, 1.7, 0), d.paint("3f4643"))
		d.add(Vector3(0.7, 0.25, 0.7), gate + Vector3(side * 2.5, 3.45, 0), d.paint("4f5652"))
		d.skull(gate + Vector3(side * 2.5, 3.57, 0), Vector3(0, PI, 0))
		for k in 7: # the wings of the gate stand open
			var open := Basis(Vector3.UP, side * 1.0)
			d.add(Vector3(0.05, 2.5 - 0.16 * k, 0.05), gate + Vector3(side * 2.2, 1.3 - 0.08 * k, 0) + open * Vector3(-side * k * 0.3, 0, 0), iron)
	Arena.batch(self, d.boxes)

# The mist gives way there for a while. big: metres.
func sweep(at: Vector3, big: float) -> void:
	blasts.push_front([at, big, 0.0])
	blasts.resize(mini(blasts.size(), 4))

# shown: how much of the mist the player sees, because lying down the mist would hide the writing on the walls. gone: how much of the mist the rotor has blown away.
func step(delta: float, seen: float, gone: float) -> void:
	clock += delta
	for k in lights.size():
		lights[k].light_energy = 1.5 + 0.35 * sin(clock * 11 + k * 2) * sin(clock * 4.3 + k)
	mist.visible = seen > 0.01 and gone < 0.99
	if not mist.visible:
		return
	look.set_shader_parameter("deep", THICK * seen)
	look.set_shader_parameter("swept", gone)
	look.set_shader_parameter("drift", lobby.arena.flutter.drift + Vector3(clock * 0.05, clock * -0.02, 0))
	var bodies: Array[Vector4] = []
	for p: Node3D in lobby.plots.values():
		bodies.append(Vector4(p.global_position.x, middle_high(), p.global_position.z, 1.5 if p.mine else 1.9)) # nobody's face is pale behind the mist
	for z: Vector3 in lobby.dead.standing():
		bodies.append(Vector4(z.x, middle_high(), z.z, 0.8))
	bodies.resize(28)
	look.set_shader_parameter("bodies", bodies)
	look.set_shader_parameter("wakes", bodies)
	var all: Array[Vector4] = []
	var back := PackedFloat32Array()
	for b in blasts:
		b[2] += delta
		all.append(Vector4(b[0].x, b[0].y, b[0].z, b[1] * smoothstep(-0.1, 0.35, b[2])))
		back.append(smoothstep(SWEEPS * 0.35, SWEEPS, b[2]))
	all.resize(4)
	back.resize(4)
	blasts = blasts.filter(func(b: Array) -> bool: return b[2] < SWEEPS)
	look.set_shader_parameter("blasts", all)
	look.set_shader_parameter("back", back)

func middle_high() -> float:
	return global_position.y + DEEP + 0.5
