extends RefCounted
# Noise that enemies hear (`arena.noise`, issue 88). One function for everything that is loud: `made(where, how many metres away an enemy still hears the noise, which player made the noise)`.
# Call `made` on the one machine on which the noise is made. That machine tells the friends, and every machine decides only about the enemies that the machine moves.
# Until now only the players' voices make noise (voices.gd), and only when the host wants so. Every enemy always knows the way to the player that the enemy hunts, so a noise can do three things: an enemy who
# doesn't see anybody stops, turns to the place and listens, and then hurries. An enemy who hunts another player may turn to the loud player (`lure`, coop.gd). A scream brings enemies who were still to come.
# A noise never sets `unseen` back: an enemy who is stuck has to go into the ground after a while, or the floor never ends.

const LISTENS := 0.8 # seconds an enemy stands and listens,
const AGAIN := 9.0 # and so long after that the same enemy only hurries, or friends could hold a crowd still by talking
const HURRIES := 3.0
const BESIDE := 6.0 # metres: an enemy that near has the player already
const DRAWS := 10.0 # seconds the enemies remember a loud player
const WALL := 0.55 # of the way a noise goes when a wall is in between
const SCREAM := 28.0 # metres, from which on a noise brings more enemies,
const BRINGS := 9.0 # and not again for so many seconds
const MOST := 45.0

var arena: Node3D
var loud := {} # number of a player: [where, how many metres, until when]
var listened := {} # tag of an enemy: until when that enemy won't stop to listen again
var brought := 0.0 # when a scream may bring enemies again
var clock := 0.0

func _init(from: Node3D) -> void:
	arena = from

func step(delta: float) -> void:
	clock += delta

func made(at: Vector3, reach: float, who := -1) -> void:
	if arena.coop:
		arena.coop.net.tell("loud", [at, reach, who])
	spreads(at, reach, who)

# A friend's machine has made a noise.
func hear(from: int, v: Array) -> void:
	if arena.coop.fits(v, [TYPE_VECTOR3, TYPE_FLOAT, TYPE_INT]) and v[0].is_finite() and v[1] > 0 and v[1] <= MOST and v[2] in [from, -1]:
		spreads(v[0], v[1], v[2])

func spreads(at: Vector3, reach: float, who: int) -> void:
	if arena.wave < 1 or arena.over or arena.next or arena.collapse:
		return
	if who >= 0:
		loud[who] = [at, reach, clock + DRAWS]
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.lives_here() and reaches(e, at, reach):
			heeds(e, at)
	if reach >= SCREAM and clock > brought and arena.rush.leads():
		brought = clock + BRINGS
		arena.rush.hurries_in()

func reaches(e: Node3D, at: Vector3, reach: float) -> bool:
	if e.health <= 0 or e.boss or e.final or e.lurks or e.rising > 0 or e.called != Vector3.INF or e.position.distance_to(at) > reach:
		return false
	return e.position.distance_to(at) < reach * WALL or arena.ray(e.position + Vector3.UP * 1.5, at, arena.WORLD).is_empty()

func heeds(e: Node3D, at: Vector3) -> void:
	e.lost = 0.0 # an enemy who had lost the player knows again where to go
	if e.storms or e.harks > 0 or e.strike < e.wind_up + e.STRIKE:
		return
	if not e.sees and e.position.distance_to(at) > BESIDE and clock > listened.get(e.tag, -1.0):
		listened[e.tag] = clock + AGAIN
		e.hark(LISTENS * randf_range(0.75, 1.25))
		arena.play_for_all("heard_words", e.mouth(), e.throat)
		e.hears = at
	else:
		e.pacing = 1.45
		e.pacing_left = HURRIES

# By how many metres a loud player counts as nearer for an enemy there (hand_over in coop.gd).
func lure(who: int, from: Vector3) -> float:
	var n: Array = loud.get(who, [])
	return maxf(n[1] - from.distance_to(n[0]), 0) * 0.5 if n and clock < n[2] else 0.0
