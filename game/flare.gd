extends Node3D
# A signal flare that burns: a white-hot tip too bright to look at, sparks that spit out of the tip, red light that shakes on floor and walls, and
# thick coloured smoke that wells up, is lit from below and leans away with the wind. The Apache's is red, the iron coffin's orange. The flare hangs
# on whatever is the stick (lit), in the player's hand, on the floor and in a friend's game, and each game makes the whole flare alone.

const Arena := preload("res://game/arena.gd")
const KINDS := { # smoke, light, sparks. The smoke is nearly grey, and only the light makes the smoke red: as red as the light the smoke looked like blood
	red = ["927470", "ff2a18", "ffb0a0"],
	orange = ["94826c", "ff8a1c", "ffe0a0"],
}
const BURNS := 9.0 # seconds, and then the flare sputters
const DIES := 1.6
const AFTER := 2.5 # a thread of grey smoke out of what's left
const EVERY := 0.05 # seconds between two puffs
const BRIGHT := 7.0

var arena: Node3D
var kind := "red"
var in_hand := false # small, or you'd see nothing else
var t := 0.0
var next := 0.0
var spit := 0.0
var strong := 0.0
var light := OmniLight3D.new()
var core: Array[MeshInstance3D] = []

# On a stick whose hot end is at -z.
static func lit(on: Node3D, where: Node3D, of: String, held := false) -> Node3D:
	var f = new()
	f.arena = where
	f.kind = of
	f.in_hand = held
	f.position = Vector3(0, 0, -0.16)
	on.add_child(f)
	return f

func _ready() -> void:
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF # the fire changes in every frame, whatever the flare hangs on (notes/glide.md)
	light.light_color = Color(KINDS[kind][1])
	light.omni_range = 5.0 if in_hand else 17.0
	light.omni_attenuation = 1.3
	light.light_energy = 0
	light.top_level = true # a little over the flare, or the floor the flare lies on takes no light
	add_child(light)
	for k in 4:
		var b := Arena.mesh_box(Vector3.ONE, Arena.glow(Color("fff4ea") if k < 2 else Color(KINDS[kind][1]).lightened(0.35), 7.0 if k < 2 else 4.0))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.hide()
		add_child(b)
		core.append(b)

func _process(delta: float) -> void:
	t += delta
	var over := t - BURNS
	if over > DIES + AFTER:
		queue_free()
		return
	var want := 1.0 if over < 0 else float(randf() < 1 - over / DIES) * (1 - over / DIES) # the flare catches again and again, and less each time
	strong = move_toward(strong, want, delta * (9 if want > strong else 14))
	var shakes := strong * randf_range(0.72, 1.12) * (1.5 - minf(t * 2, 0.5)) # the flare blazes up when the flare catches
	light.light_energy = BRIGHT * shakes * (0.18 if in_hand else 1.0)
	light.global_position = (global_position if in_hand else get_global_transform_interpolated().origin) + Vector3.UP * (0.05 if in_hand else 0.45)
	var big := (0.026 if in_hand else 0.09) * shakes
	for k in core.size():
		core[k].visible = strong > 0.05
		core[k].scale = Vector3.ONE * big * randf_range(0.7, 1.25) * (1.0 if k < 2 else 1.5)
		core[k].position = Vector3(randfn(0, 0.2), randfn(0, 0.2), -absf(randfn(0.2, 0.35 if k < 2 else 0.7))) * big * 1.4
		core[k].rotation = Vector3(randf(), randf(), randf()) * TAU
	next -= delta
	spit -= delta
	if next <= 0:
		next = EVERY * (1.4 if in_hand else 1.0)
		arena.only_here(smokes if strong > 0.15 else dies)
	if spit <= 0 and strong > 0.15:
		spit = 0.04
		arena.only_here(sparks)

func tip() -> Vector3:
	return global_position - global_basis.z.normalized() * 0.03

# Lit from inside down there, and dark higher up. The smoke wells up in heaps, not in a stream.
func smokes() -> void:
	var at := tip()
	if not in_hand:
		arena.bits.flare(at + Vector3.UP * 0.1, Color(KINDS[kind][1]).lightened(0.12), 5.0 * strong * randf_range(0.7, 1.1), 0.85, 0.12)
	var heap := 0.6 + 0.4 * sin(t * 5.3) * sin(t * 2.1)
	var s = arena.burst(at + Vector3.UP * (0.05 if in_hand else 0.12), Color(KINDS[kind][0]).darkened(randf() * 0.35), 1 if in_hand else 4, randf_range(0.03, 0.045) if in_hand else randf_range(0.26, 0.4) * (0.7 + 0.5 * heap))
	s.smoke = true
	s.shine = 0.3 if in_hand else 0.4
	s.direction = Vector3.UP - global_basis.z.normalized() * 0.3
	s.spread = 13 if in_hand else 24
	s.slowest = 0.5
	s.fastest = 1.2 if in_hand else 1.5 + 1.1 * heap
	s.damping = 0.45
	s.gravity = 0.3
	s.smallest = 0.5
	s.life = 0.9 if in_hand else randf_range(3.0, 5.0)

func sparks() -> void:
	var out := -global_basis.z.normalized()
	var hot = arena.burst(tip(), Color(KINDS[kind][2]), 3, 0.009 if in_hand else 0.02)
	hot.shine = 3.0
	hot.direction = out + Vector3.UP * 0.5
	hot.spread = 38
	hot.slowest = 0.8
	hot.fastest = 2.2 if in_hand else 5.5
	hot.life = 0.3 if in_hand else 0.55
	hot.gravity = -7

func dies() -> void:
	var s = arena.burst(tip(), Color("8d8880"), 1, 0.03)
	s.smoke = true
	s.shine = 0.2
	s.direction = Vector3.UP
	s.spread = 5
	s.slowest = 0.35
	s.fastest = 0.45
	s.damping = 0.1
	s.gravity = 0.1
	s.life = 1.8
