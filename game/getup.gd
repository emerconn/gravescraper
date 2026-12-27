extends RefCounted
# Getting off the floor after being thrown, dropped through the ceiling or knocked down (the user: the zombies stood up "like a lifeless
# pencil"). How depends on how a zombie came to lie: on the belly the zombie pushes up on both hands, now and then collapses again, and gets a
# knee under the body. On the back the zombie jerks upright and rocks forward over the feet, or rolls over first. Runners scramble straight
# into a run, and a zombie without legs only gets onto the elbows. Hands and feet are planted, and the weight goes over the hands and feet.
# One Getup per zombie getting up, as `rouse`. A friend sees the zombie get up without being told, because every pose goes over the line.

const LOWER := 5
const HIPS := 6
const HANG := Vector3.INF # a hand that holds on to nothing
const DOWN := Vector3(0, -1, -0.3) # which way a knee points: at the floor,
const KNEELS := Vector3(0, -1, -0.8)
const AHEAD := Vector3(0.15, 0.4, -1)
const DRAWN := Vector3(0.1, 1, -0.3) # or up, sitting

# [seconds, where the hips are, how the hips, the chest and the head are turned, the leading and the other hand, the leading and the
# other foot, the knees, how far the zombie has rolled over (1 on the back)]. As seen from the feet, facing -z. x is away from the middle.
const FLAT := [0.0, Vector3(0, 0.15, 0.36), Vector3(-1.46, 0, 0), Vector3(0.04, 0, 0), Vector3(0, 0.6, 0), Vector3(0.42, 0.04, -0.5), Vector3(0.4, 0.04, -0.3), Vector3(0.15, 0.05, 0.98), Vector3(0.17, 0.05, 0.96), DOWN, DOWN, 0.0]
const LOOKS := [0.22, Vector3(0, 0.15, 0.36), Vector3(-1.44, 0, 0), Vector3(0.1, 0, 0), Vector3(0.75, -0.2, 0.25), Vector3(0.34, 0.04, -0.3), Vector3(0.38, 0.04, -0.28), Vector3(0.15, 0.05, 0.97), Vector3(0.17, 0.05, 0.96), DOWN, DOWN, 0.0]
const PUSHES := [0.42, Vector3(0, 0.25, 0.33), Vector3(-1.2, 0, 0.06), Vector3(0.36, 0.1, 0.08), Vector3(0.4, 0.15, 0), Vector3(0.3, 0.04, -0.26), Vector3(0.31, 0.04, -0.2), Vector3(0.15, 0.05, 0.92), Vector3(0.16, 0.05, 0.92), DOWN, DOWN, 0.0]
const SLUMPS := [0.2, Vector3(0, 0.16, 0.36), Vector3(-1.44, 0, 0.1), Vector3(0.02, 0, 0.1), Vector3(-0.2, 0.5, 0), Vector3(0.38, 0.04, -0.3), Vector3(0.4, 0.04, -0.18), Vector3(0.15, 0.05, 0.96), Vector3(0.17, 0.05, 0.95), DOWN, DOWN, 0.0]
const FOURS := [0.4, Vector3(0.02, 0.4, 0.24), Vector3(-1.12, 0, 0.08), Vector3(-0.06, 0, -0.05), Vector3(-0.3, 0.1, 0.1), Vector3(0.26, 0.04, -0.4), Vector3(0.27, 0.04, -0.33), Vector3(0.13, 0.05, 0.54), Vector3(0.14, 0.05, 0.57), KNEELS, KNEELS, 0.0]
const LUNGES := [0.38, Vector3(-0.02, 0.46, 0.17), Vector3(-0.85, 0.15, 0.1), Vector3(-0.12, 0.1, 0.05), Vector3(0.45, 0, 0), Vector3(0.17, 0.42, -0.2), Vector3(0.27, 0.04, -0.4), Vector3(0.15, 0.04, -0.07), Vector3(0.14, 0.05, 0.52), AHEAD, KNEELS, 0.0]
const HEAVES := [0.34, Vector3(0.05, 0.58, 0.04), Vector3(-0.55, 0.1, 0.12), Vector3(-0.38, -0.1, -0.1), Vector3(0.3, 0, 0), Vector3(0.18, 0.5, -0.16), HANG, Vector3(0.15, 0.03, -0.04), Vector3(0.16, 0.05, 0.3), AHEAD, AHEAD, 0.0]
const STANDS := [0.36, Vector3(0, 0.675, 0), Vector3(-0.05, 0, 0), Vector3(-0.14, 0, 0), Vector3(-0.05, 0, 0), HANG, HANG, Vector3(0.14, 0.03, -0.02), Vector3(0.14, 0.03, 0.03), AHEAD, AHEAD, 0.0]
const SUPINE := [0.0, Vector3(0, 0.15, 0.42), Vector3(1.46, 0, 0), Vector3(-0.05, 0, 0), Vector3(-0.1, 0.5, 0), Vector3(0.5, 0.04, 0.8), Vector3(0.45, 0.04, 0.55), Vector3(0.15, 0.05, -0.2), Vector3(0.17, 0.05, -0.18), DRAWN, DRAWN, 0.0]
const STARES := [0.26, Vector3(0, 0.15, 0.42), Vector3(1.4, 0, 0), Vector3(-0.3, 0, 0), Vector3(-0.85, 0, 0.2), Vector3(0.45, 0.04, 0.66), Vector3(0.42, 0.04, 0.6), Vector3(0.15, 0.05, -0.2), Vector3(0.16, 0.05, -0.1), DRAWN, DRAWN, 0.0]
const SITS := [0.24, Vector3(0, 0.16, 0.4), Vector3(0.28, 0, 0.05), Vector3(-0.6, 0, 0), Vector3(-0.25, 0, -0.2), Vector3(0.36, 0.04, 0.68), Vector3(0.35, 0.04, 0.64), Vector3(0.16, 0.03, -0.1), Vector3(0.17, 0.03, -0.04), DRAWN, DRAWN, 0.0]
const SWAYS := [0.32, Vector3(0, 0.16, 0.4), Vector3(0.18, 0.1, -0.12), Vector3(-0.55, -0.2, 0.15), Vector3(0.2, 0.5, 0.35), Vector3(0.36, 0.04, 0.66), HANG, Vector3(0.16, 0.03, -0.06), Vector3(0.17, 0.03, 0.0), DRAWN, DRAWN, 0.0]
const ROCKS := [0.34, Vector3(0, 0.3, 0.2), Vector3(-0.65, 0, 0.05), Vector3(-0.45, 0.1, 0), Vector3(0.45, 0, 0), Vector3(0.28, 0.04, -0.36), Vector3(0.28, 0.04, -0.26), Vector3(0.16, 0.03, -0.02), Vector3(0.17, 0.03, 0.02), AHEAD, AHEAD, 0.0]
const SQUATS := [0.3, Vector3(0.03, 0.45, 0.1), Vector3(-0.85, 0.1, 0.1), Vector3(-0.32, 0.1, 0), Vector3(0.5, 0, 0), Vector3(0.28, 0.04, -0.4), HANG, Vector3(0.16, 0.03, -0.02), Vector3(0.17, 0.03, 0.04), AHEAD, AHEAD, 0.0]
const TURNS := [0.62, Vector3(0, 0.19, 0.36), Vector3(-1.42, 0, 0), Vector3(0.05, 0.25, 0), Vector3(0.1, 0.5, 0), Vector3(0.3, 0.05, -0.34), Vector3(0.36, 0.05, -0.3), Vector3(0.15, 0.06, 0.96), Vector3(0.1, 0.12, 0.9), DOWN, DOWN, 0.0]
const SPRINTS := [0.24, Vector3(0, 0.44, 0.12), Vector3(-1.0, 0.1, 0.05), Vector3(-0.1, 0, 0), Vector3(0.6, 0, 0), Vector3(0.24, 0.04, -0.44), Vector3(0.24, 0.04, -0.4), Vector3(0.14, 0.04, -0.02), Vector3(0.14, 0.06, 0.5), AHEAD, KNEELS, 0.0]
const BOLTS := [0.26, Vector3(0, 0.62, 0), Vector3(-0.3, 0, 0), Vector3(-0.5, 0, 0), Vector3(0.4, 0, 0), HANG, HANG, Vector3(0.14, 0.03, -0.08), Vector3(0.14, 0.05, 0.24), AHEAD, AHEAD, 0.0]

var me: CharacterBody3D
var arena: Node3D
var keys := []
var n := 1
var t := 0.0
var pace := 1.0 # how fast
var speed := 0.0 # how firmly every part of the zombie goes to the right place
var side := 1.0 # which hand and foot lead: 1 the right hand and foot
var old_hull := []

# Every part of the zombie is still where the part came to lie. ground: the floor under the zombie's chest.
func _init(who: CharacterBody3D, ground: Vector3) -> void:
	me = who
	arena = me.arena
	side = 1.0 if randf() < 0.5 else -1.0
	var lies: Basis = me.pieces[0].node.global_basis.orthonormalized()
	var face := -lies.z
	var head := lies.y * Vector3(1, 0, 1)
	var over := 0.0 # how far the zombie has to roll to lie on the belly
	var quick: bool = me.kind == "runner"
	if head.length() < 0.35: # the zombie came to sit
		head = face * Vector3(1, 0, 1)
		keys = [SITS, SWAYS, ROCKS, SQUATS, HEAVES, STANDS] if not me.crawling else [FLAT, LOOKS, PUSHES]
	elif me.crawling:
		over = signf(lies.x.y) * acos(clampf(-face.y, -1, 1))
		keys = [FLAT, TURNS, PUSHES] if absf(over) > 0.7 else [FLAT, PUSHES]
	elif face.y > 0.4 and randf() < 0.6:
		head = -head # the zombie will look where the feet are now
		keys = [SUPINE, STARES, SITS, SPRINTS, BOLTS] if quick else [SUPINE, STARES, SITS, SWAYS, ROCKS, SQUATS, HEAVES, STANDS]
	else:
		if face.y > -0.5:
			over = signf(lies.x.y) * acos(clampf(-face.y, -1, 1))
		keys = [FLAT] + ([TURNS] if over else [LOOKS]) + [PUSHES]
		if quick:
			keys += [SPRINTS, BOLTS]
		else:
			if randf() < 0.35: # not yet
				keys += [SLUMPS, PUSHES]
			keys += [FOURS, LUNGES, HEAVES, STANDS]
	pace = randf_range(1.25, 1.6) if quick else randf_range(0.65, 0.8) if me.slams else randf_range(0.85, 1.25)
	keys = keys.duplicate(true)
	keys[0][11] = over
	t = -randf_range(0.0, 0.1 if quick else 0.45) # the zombie just lies there
	# Where the zombie's feet will be when the zombie stands, if there's room.
	head = head.normalized()
	var hips: Vector3 = me.pieces[HIPS].node.global_position
	var there: Vector3 = Vector3(hips.x, ground.y, hips.z) + head * keys[0][1].z * me.size
	if not arena.ray(hips + Vector3.UP * 0.35, there + Vector3.UP * 0.6, Arena.WORLD).is_empty() or not arena.is_roof(there) \
		or arena.ray(there + Vector3.UP * 0.5, there + Vector3.DOWN * 0.4, Arena.SOLID).is_empty():
		there = ground
	me.position = there
	me.rotation.y = atan2(-head.x, -head.z)
	# What shots meet lies on the floor as well.
	var c: CapsuleShape3D = me.hull.shape
	old_hull = [me.hull.transform, c.radius, c.height]
	c.radius = 0.42 * me.size
	c.height = 1.75 * me.size
	me.hull.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.42, 0.55 if keys[0] == SUPINE else 0.2) * me.size)
	arena.play("twitch", me.position + Vector3.UP * 0.4, me.throat, -2)

const Arena := preload("res://game/arena.gd")

# Up again, or cut short by something.
func lets_go() -> void:
	if old_hull:
		me.hull.shape.radius = old_hull[1]
		me.hull.shape.height = old_hull[2]
		me.hull.transform = old_hull[0]
		old_hull = []

func step(delta: float) -> void:
	me.tighten(delta)
	t += delta * pace * (0.5 if me.slow > 0 else 1.0)
	while t >= keys[n][0]:
		t -= keys[n][0]
		lands(keys[n])
		n += 1
		if n == keys.size():
			lets_go()
			me.getting_up = 0
			me.rouse = null
			for piece: Dictionary in me.pieces:
				if piece != me.pieces[HIPS]:
					piece.node.position = piece.at
			me.trunk.at = Vector3(-0.2, 0, 0)
			me.trunk.speed = Vector3(-1.5, randf_range(-1, 1), side * randf_range(1.5, 3.5)) # not quite steady yet
			return
	var from: Array = keys[n - 1]
	var to: Array = keys[n]
	var u := smoothstep(0, 1, clampf(t / to[0], 0, 1))
	speed = move_toward(speed, 0.09 if n == 1 else 0.34, delta * (0.25 if n == 1 else 0.7)) # out of whatever way the zombie lies, slowly
	for i in me.pieces.size():
		if i != HIPS and me.pieces[i].node:
			me.pieces[i].node.position = me.pieces[i].node.position.lerp(me.pieces[i].at, 0.15)
	var strains: float = (0.5 if to in [PUSHES, HEAVES] else 0.2) * sin(me.clock * 37) * 0.07
	var pelvis: Node3D = me.pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(from[1].lerp(to[1], u) * Vector3(side, 1, 1), speed)
	me.bring(HIPS, Quaternion.from_euler(mirrored(from[2].lerp(to[2], u))) * Quaternion(Vector3.UP, lerpf(from[11], to[11], u)), speed)
	me.bring(0, Quaternion.from_euler(mirrored(from[3].lerp(to[3], u)) + Vector3(strains, 0, strains)), speed)
	me.bring(1, Quaternion.from_euler(mirrored(from[4].lerp(to[4], u)) + Vector3(0, strains * 2, me.tilt)), speed * (1.6 if to in [LOOKS, STARES] else 0.6)) # the head is what's awake first
	for k in 2:
		var s := side if k == 0 else -side
		var hand := 3 + int(s > 0) * 2
		if from[5 + k] == HANG and to[5 + k] == HANG or to[5 + k] == HANG and u > 0.3:
			me.turn(hand, 0.35 + strains * 3, 0, s * 0.16, 0.12)
			me.turn(hand + LOWER, 0.5, 0, 0, 0.12)
		else:
			var at: Vector3 = to[5 + k] if from[5 + k] == HANG else from[5 + k] if to[5 + k] == HANG else from[5 + k].lerp(to[5 + k], u)
			at.y += sin(PI * u) * 0.1 * float(from[5 + k] != HANG and to[5 + k] != HANG and from[5 + k].distance_to(to[5 + k]) > 0.12) # lifted, not dragged
			me.reach(hand, at * Vector3(s, 1, 1), Vector3(s, 0.7, 0.5), speed)
		var foot := 2 + int(s > 0) * 2
		var where: Vector3 = from[7 + k].lerp(to[7 + k], u)
		me.reach(foot, where * Vector3(s, 1, 1), from[9 + k].lerp(to[9 + k], u) * Vector3(s, 1, 1), speed)

func mirrored(v: Vector3) -> Vector3:
	return v * Vector3(1, side, side)

# What the player hears, and the floor feels, as the zombie gets into each pose.
func lands(key: Array) -> void:
	var at: Vector3 = me.position + Vector3.UP * 0.1
	if key in [LOOKS, TURNS, ROCKS, SPRINTS]: # a hand slaps down
		arena.play("brace", at, 1.07 / me.size)
	elif key == SLUMPS or key == SITS:
		arena.play("slump", at, 1.06)
	elif key == LUNGES or key == HEAVES or key == BOLTS:
		arena.play("scramble" if me.kind == "runner" else "shuffle", at, 0.85, 1)
	if key in [PUSHES, HEAVES] and not me.crawling and randf() < 0.6:
		arena.play("heave_up", at + Vector3.UP * 0.6, me.throat)
	if key == LUNGES or key == SQUATS or key == SPRINTS: # from here on the zombie is more up than down
		lets_go()
