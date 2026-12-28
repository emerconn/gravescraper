extends ReflectionProbe
# What puddles, fresh blood and steel mirror: a real picture of the towers, the steel overhead, the walls and the lamps, taken from where the player is, in all six
# directions. What the player sees at the same moment (zombies, muzzle flashes) comes from the engine's mirrors in the picture on the screen (`ssr_enabled` in arena.gd).

const Arena := preload("res://game/arena.gd")
const EVERY := 3.0 # seconds between two pictures, because lamps go out and towers burn,
const WALKED := 4.0 # or metres, because walls and walkways are near. Each picture costs six frames a little time
const LOW := 0.35 # metres over the floor

var arena: Node3D
var left := 0.0
var taken_at := Vector3.INF

func _init(from: Node3D) -> void:
	arena = from
	update_mode = UPDATE_ONCE # one direction in each frame
	cull_mask = 1 # no enemy and nothing in the player's hands, or both would stand still in every puddle
	ambient_mode = AMBIENT_DISABLED # all other light is in bounce.gd
	max_distance = 3000
	blend_distance = 0
	size = Vector3(120, 40, 120)

func step(delta: float) -> void:
	left -= delta
	var at: Vector3 = arena.player.position
	at.y = arena.floor_y(maxi(arena.wave, 1) + int(arena.goes_up(Arena.FLOOR_H - 0.5))) + LOW
	if (left > 0 and at.distance_to(taken_at) < WALKED) or arena.city.is_below():
		return
	left = EVERY
	taken_at = at
	position = at + Vector3(0, 0, 0.01 if position.z == at.z else 0.0) # a probe that hasn't moved takes no new picture
