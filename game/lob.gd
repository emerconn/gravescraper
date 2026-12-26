extends Node3D
# Something that's thrown and flies in a curve until it hits something. What happens then is up to whoever threw it.

const Arena := preload("res://game/arena.gd")

var arena: Node3D
var velocity := Vector3.ZERO
var spin := Vector3.ZERO
var falls := 15.0
var trail := Color.TRANSPARENT # of dust or embers behind it
var lands: Callable # with where it is, and what's under it
var life := 6.0

func _ready() -> void:
	add_to_group("lobs")

func _physics_process(delta: float) -> void:
	life -= delta
	velocity += arena.lean.down * falls * delta
	rotation += spin * delta
	var to := position + velocity * delta
	var hit: Dictionary = arena.ray(position, to, Arena.SOLID | Arena.ENEMY | Arena.ROOF)
	if trail.a > 0:
		var dust = arena.burst(position, trail, 2, 0.06)
		dust.life = 0.5
		dust.fastest = 0.6
		dust.shrinks = true
	if hit or life <= 0:
		if hit:
			position = hit.position + hit.normal * 0.1
			if hit.collider.has_meta("bell"):
				hit.collider.get_meta("bell").struck(hit.position, velocity.normalized())
			lands.call(position, hit)
		queue_free()
		return
	position = to
