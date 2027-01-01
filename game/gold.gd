extends Node3D
# A golden skull on the floor: every kill pays double for a while, for all friends ("we need a floor drop for double points. We had that before", the user, 2026-12-31). Once in a while an enemy
# leaves one (`died` in carrier.gd). The player walks over the skull, and the skull bursts into coins. Nothing floats or turns in the air: the skull falls out of the body, rolls and lies there.

const Arena := preload("res://game/arena.gd")
const Giants := preload("res://game/giants.gd")
const Armory := preload("res://game/armory.gd")
const REACH := 1.05 # metres
const LASTS := 30.0 # seconds that everything pays double

static var mesh: Mesh

var arena: Node3D
var id := 0
var speed := Vector3.ZERO
var t := 0.0
var still := false
var look: MeshInstance3D
var shine: OmniLight3D

func _ready() -> void:
	look = Arena.shown(skull(), Armory.spotless())
	look.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.5, 0.5))
	look.scale = Vector3.ONE * 1.25
	add_child(look)
	shine = Arena.lamp_of(Color("ffc24a"), 2.8, 0.0, Vector3.UP * 0.3)
	add_child(shine)
	arena.play("coins", position, 0.8, -4)

# Small blocks of gold: a dome, a jaw with teeth, black holes for eyes and nose.
static func skull() -> Mesh:
	if mesh:
		return mesh
	var made: Array = Giants.work_out("gold skull", Vector3(0.26, 0.29, 0.31), Vector3i(22, 25, 26), func(p: Vector3, c: Vector3i, rng: RandomNumberGenerator) -> Variant:
		var dome := Vector3(p.x / 0.86, (p.y - 0.3) / 0.68, (p.z + 0.08) / 0.9).length()
		var face := absf(p.x) < 0.56 - 0.16 * smoothstep(-0.2, -1.0, p.y) and p.y > -0.96 and p.y < 0.2 and p.z > -0.15 and p.z < 0.78 - 0.12 * absf(p.x)
		if dome > 1 and not face:
			return null
		if p.z > 0.25:
			if Vector2((absf(p.x) - 0.33) / 0.2, (p.y - 0.02) / 0.19).length() < 1 or absf(p.x) < 0.12 - 0.3 * (p.y + 0.14) and p.y > -0.4 and p.y < -0.14:
				return null if p.z > 0.5 else Color("1a0d02")
			if p.y < -0.48 and p.y > -0.86 and p.z > 0.62 and (c.x % 3 == 0 or absf(p.y + 0.68) < 0.04): # between the teeth
				return Color("3a1f06")
		return Color("fff0b0") if rng.randf() < 0.12 else Color("f0b43c"), {stuff = 3}).arrays
	var ways := PackedVector2Array()
	for c: Color in made[Mesh.ARRAY_COLOR]:
		ways.append(Vector2(-0.28 if c.r > 0.5 else 0.0, 0.2)) # gold glows a little, or nobody finds the skull in the dark
	var none := PackedVector2Array()
	none.resize(ways.size())
	made[Mesh.ARRAY_TEX_UV] = ways
	made[Mesh.ARRAY_TEX_UV2] = none
	mesh = Arena.Gore.mesh_of(made)
	return mesh

func _physics_process(delta: float) -> void:
	t += delta
	shine.light_energy = smoothstep(0, 0.6, t) * (0.9 + 0.35 * sin(t * 2.6))
	if not still:
		speed.y -= 9.8 * delta
		var to := position + speed * delta
		var hit: Dictionary = arena.ray(position + Vector3.UP * 0.1, to + Vector3.DOWN * 0.17, Arena.SOLID)
		if hit and hit.normal.y > 0.6:
			to.y = hit.position.y + 0.17
			still = absf(speed.y) < 1.2
			if still: # on the jaw, with the face to one side
				create_tween().tween_property(look, "rotation", Vector3(0.1, look.rotation.y, 0.16), 0.25)
			speed = Vector3(speed.x * 0.55, -speed.y * 0.35, speed.z * 0.55)
			if not still:
				arena.play("coins", position, 1.1, -12)
		elif hit:
			to = position
			speed = speed.bounce(hit.normal) * 0.3
		look.rotate(Vector3.UP.cross(speed).normalized() if speed.length() > 0.1 and absf(speed.normalized().y) < 0.99 else Vector3.RIGHT, speed.length() * delta * 3)
		position = to
		if position.y < arena.floor_y(arena.wave) - 3: # over the edge
			arena.carriers.gone(self)
			queue_free()
			return
	var me: Node3D = arena.player
	if t > 0.4 and not me.down and not arena.over and absf(me.position.y - position.y) < 1.6 and ((me.position - position) * Vector3(1, 0, 1)).length() < REACH:
		arena.carriers.tell(["gilt", id])
		arena.carriers.gilt(self)

func bursts() -> void:
	var at := position
	arena.only_here(func() -> void:
		for k in 3:
			var bits = arena.burst(at + Vector3.UP * 0.15 * k, Color(["ffd24a", "e8a42a", "fff0b0"][k]), 30, 0.035)
			bits.direction = Vector3.UP
			bits.spread = 55
			bits.slowest = 1.5
			bits.fastest = 5.5
			bits.life = 1.1
			bits.smallest = 0.5)
	for k in 3:
		arena.play("coins", at, 0.9 + 0.14 * k, 2 - 3 * k)
