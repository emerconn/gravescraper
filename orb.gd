extends Node3D
# A slow enemy shot.

const Arena := preload("res://arena.gd")

var arena: Node3D
var velocity := Vector3.ZERO
var life := 4.0

func _ready() -> void:
	var m := MeshInstance3D.new()
	m.mesh = SphereMesh.new()
	m.mesh.radius = 0.18
	m.mesh.height = 0.36
	m.material_override = Arena.glow(Color("e07bff"), 4)
	add_child(m)

func _physics_process(delta: float) -> void:
	var next := position + velocity * delta
	var hit: Dictionary = arena.ray(position, next, Arena.WORLD | Arena.PLAYER)
	life -= delta
	if hit and hit.collider == arena.player:
		arena.player.hurt(10, position - velocity)
	if hit or life <= 0:
		arena.burst(position, Color("e07bff"), 8)
		queue_free()
	position = next
