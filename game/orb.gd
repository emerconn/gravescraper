extends Node3D
# A slow glob of acid.

const Arena := preload("res://game/arena.gd")

var arena: Node3D
var velocity := Vector3.ZERO
var life := 7.0

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = SphereMesh.new()
	m.mesh.radius = 0.23
	m.mesh.height = 0.46
	m.material_override = Arena.glow(Color("a6ff3a"), 4)
	add_child(m)

func _physics_process(delta: float) -> void:
	var next := position + velocity * delta
	var hit: Dictionary = arena.ray(position, next, Arena.WORLD | Arena.PLAYER)
	life -= delta
	if hit and hit.collider == arena.player:
		arena.player.hurt(10, position - velocity)
	if hit or life <= 0:
		arena.burst(position, Color("a6ff3a"), 8)
		queue_free()
	position = next
