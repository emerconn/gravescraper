extends Node3D
# The dead who wake up between the graves when all bells of the lobby ring (lobby.gd): first a fist out of the earth, then the arms, the head and the chest, and
# all of the dead claw at the players. Nobody gets hurt, because the climb has begun. The zombies are only bodies that this script moves, as over the player's grave.

const Arena := preload("res://game/arena.gd")
const Plot := preload("res://game/plot.gd")
const KINDS := ["walker", "runner", "host", "walker", "spitter", "runner", "walker", "host", "walker", "runner"]
const DEEP := Plot.DEEP
const TALL := 1.75 # how far under the ground the dead begin
const OUT := 1.05 # and how much of the dead comes out
const FROM := [1.9, 7.5] # metres from the middle of the circle

var lobby: Node3D
var arena: Node3D
var dead: Array[Dictionary] = [] # {zombie, at, due, up, phase}
var t := -1.0 # seconds since the bells rang

func _init(of: Node3D) -> void:
	lobby = of
	arena = of.arena

# One body in a frame, long before the bells ring, or ten bodies would make one long frame.
func step(delta: float) -> void:
	if t < 0:
		if dead.size() < KINDS.size() and lobby.shown:
			lies_down(dead.size())
		return
	t += delta
	for d in dead:
		rises(d, delta)

func lies_down(i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 820 + i
	var at := Vector3.ZERO
	for tries in 40: # beside the graves, and not under the sign
		var a := rng.randf() * TAU
		at = lobby.common(Vector3(sin(a), 0, cos(a)) * rng.randf_range(FROM[0], FROM[1]))
		var free := true
		for id in 4:
			var there: Vector3 = lobby.placed(id).affine_inverse() * at
			free = free and not (absf(there.x) < 2.6 and there.z > -2.5 and there.z < 2.6)
		if free and dead.all(func(d: Dictionary) -> bool: return d.at.distance_to(at) > 1.3):
			break
	var e: Node3D = arena.make_enemy(KINDS[i])
	e.process_mode = PROCESS_MODE_DISABLED
	e.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	add_child(e)
	e.remove_from_group("enemies")
	e.hull.disabled = true
	e.rising = 0.0
	e.hide()
	dead.append({zombie = e, at = at, due = 0.1 + i * 0.16 + rng.randf() * 0.2, up = 0.0, phase = rng.randf() * 20})

func wake() -> void:
	t = 0.0

# Where the dead have come out of the ground by now.
func standing() -> Array:
	return dead.filter(func(d: Dictionary) -> bool: return d.up > 0.05).map(func(d: Dictionary) -> Vector3: return lobby.to_global(d.at))

func rises(d: Dictionary, delta: float) -> void:
	var since: float = t - d.due
	if since < 0:
		return
	var e = d.zombie
	var before: float = d.up
	d.up = smoothstep(0, 0.35, since) * 0.42 + smoothstep(0.5, 1.6, since) * 0.58
	if not e.visible:
		e.show()
		lobby.thumps(lobby.to_global(d.at), 0.5)
		lobby.noise(["groan", "snarl", "scream"].pick_random(), lobby.to_global(d.at), randf_range(0.8, 1.1), 2.0)
	if d.up - before > 0.002 and randf() < delta * 26:
		lobby.throws_dirt(lobby.to_global(d.at), 6, 3.0)
	var prey: Node3D = null
	for p: Node3D in lobby.plots.values():
		if not prey or p.position.distance_to(d.at) < prey.position.distance_to(d.at):
			prey = p
	var to: Vector3 = (prey.position - d.at) * Vector3(1, 0, 1)
	e.position = d.at * Vector3(1, 0, 1) + Vector3.UP * (DEEP - TALL + OUT * d.up) + Vector3(sin(t * 7 + d.phase), 0, cos(t * 6 + d.phase)) * 0.03
	e.rotation.y = atan2(-to.x, -to.z) + sin(t * 1.3 + d.phase) * 0.2
	var quick := 1 - exp(-delta * 10)
	e.turn(0, -0.25 * d.up, sin(t * 3 + d.phase) * 0.2, sin(t * 2.3 + d.phase) * 0.15, quick)
	e.turn(1, 0.35 + sin(t * 5 + d.phase) * 0.2, sin(t * 4 + d.phase) * 0.35, 0, quick)
	for k in 2:
		var side := k * 2 - 1.0
		var high := 2.0 + 0.12 * sin(t * 9 + k * 2 + d.phase) if d.up < 0.6 else 1.5 + 0.35 * sin(t * 6 + k * PI + d.phase)
		var ahead := -0.1 if d.up < 0.6 else -0.55
		e.reach(3 + k * 2, Vector3(side * 0.22 + sin(t * 8 + k + d.phase) * 0.08, high, ahead), Vector3(side, 0.3, 0.5), quick)
