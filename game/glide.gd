extends Node
# The engine shows whatever moves in steps on the way from one step to the next (`Arena.GLIDES`, notes/glide.md). An enemy who has been put somewhere else must not fly there through the whole
# room, so after everything else in a step this script looks who is further from the last place than anybody can move in one step.

const FAR := 1.0 # metres in one step: 60 metres a second, and the gravity gun throws at 38

func _init() -> void:
	process_physics_priority = 100

func _physics_process(_delta: float) -> void:
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		e.moved_by = e.position - e.stood
		var jumps: bool = e.moved_by.length_squared() > FAR * FAR
		if jumps or e.jumped: # the pieces of the heap and of the bosses, which have places in the world, only follow a step later
			e.reset_physics_interpolation()
		if jumps:
			e.moved_by = Vector3.ZERO
		e.jumped = jumps
		e.stood = e.position
