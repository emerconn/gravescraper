extends RefCounted
# Where the player's eyes go when the rest of the player stays put: down under an enemy who flies over the player (sidestep.gd), and over the edge
# with an enemy hanging on the player's arm (brink.gd). player.gd adds `shift` and `nod` to the player's head. Leaning out to look is ledge.gd.

const GOES_DOWN := 0.55 # radians further than the player's head goes out there without help (ledge.gd)
const DIP := {deep = 0.62, time = 0.34} # under one that flies over you

var me: CharacterBody3D
var at := Vector3.ZERO # how far the player's eyes are from the usual place, in the world
var nods := 0.0
var dips := 0.0 # seconds left of ducking
var last := Vector3.ZERO # where the eyes were when the enemy hung there
var since := 0.0 # seconds since then

func _init(player: CharacterBody3D) -> void:
	me = player

func duck() -> void:
	dips = DIP.time

func step(delta: float) -> void:
	var on_arm: Variant = me.holds.on.get("sleeve")
	var hung: Variant = on_arm.brink if is_instance_valid(on_arm) else null
	var want := Vector3.ZERO
	since += delta
	var looks := 0.0
	var quick := 7.0
	var eyes: Vector3 = me.position + Vector3.UP * me.EYES
	var much: float = me.arena.hud.movement.value
	if hung:
		var pulls: float = hung.pulls()
		want = hung.rim + hung.out * lerpf(-0.3, 0.02, pulls) + Vector3.UP * lerpf(0.52, 0.4, pulls) - eyes
		looks = 0.5 * clampf(1 + me.camera.rotation.x / 0.7, 0, 1)
		quick = 9.0
		last = want + eyes
		since = 0.0
	elif last and (me.ledge.glance > 0 or since < 0.1): # the enemy is gone, and the player looks after the enemy from where the player is
		want = (last - eyes) * (1 - smoothstep(0, 1, me.ledge.over))
	else:
		last = Vector3.ZERO
	if me.ledge.glance > 0 and not hung: # and down with the enemy, or the enemy would be out of the picture at once
		looks = GOES_DOWN * clampf(1 + me.camera.rotation.x / 0.9, 0, 1)
	if dips > 0:
		dips -= delta
		want += Vector3.DOWN * DIP.deep * much
		quick = 26.0
	at = at.lerp(want, 1 - exp(-delta * (quick if want else 8.0)))
	nods = lerpf(nods, looks * much, 1 - exp(-delta * 7))
	if at.length() < 0.002 and not want:
		at = Vector3.ZERO

func shift() -> Vector3:
	return at

func nod() -> float:
	return nods
