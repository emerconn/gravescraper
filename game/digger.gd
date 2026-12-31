extends Node3D
# The gravedigger (issue 83): a dead teacher with a hat, a spade and a lantern, who climbs half out of a grave on floor 1 at the start of the very first climb, and shows the player the moves
# without which nobody gets far, one after the other. The floor waits meanwhile (`arena.timer`), and nothing can hurt the player. Everything else is on the page HOW TO PLAY (move_page.gd).
# A player who shoots the gravedigger is done with school. A step is a line in STEPS, a branch in `begins` for what the step needs, and a branch in `is_done`.

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const FLAT := Vector3(1, 0, 1)
const WAITS := 99.0 # seconds that arena.timer stands at: over 60 nothing else on the floor begins either
const RISES := 2.4 # seconds until the gravedigger is out as far as the gravedigger ever comes
const SUNK := 0.98 # metres of the gravedigger that stay in the grave
const PRAISE := 1.5 # seconds between two steps
const OFTEN := 2 # times the gravedigger comes without having been heard out, in all games
# [name, the tag on the display, what the gravedigger says, what the arrow says]
const STEPS := [
	["come", "[WASD] Walk to the gravedigger", "\"Another one who wants up there. Come closer.\"", "THE GRAVEDIGGER"],
	["run", "[SHIFT] Run to the lantern", "\"The dead walk. You run. The ribs on your left are your breath.\"", "THE LANTERN"],
	["over", "[SPACE] Over the coffin", "\"Run at the coffin and jump. Nobody in there minds.\"", "THE COFFIN"],
	["shoot", "[CLICK] Shoot the enemy", "\"RIGHT to aim. The head pays best, and legs come off.\"", ""],
	["reload", "[R] Reload", "\"Before the next enemy comes. Not after.\"", ""],
	["hit", "[V] Hit the enemy", "\"No ammunition? The gun has another end.\"", ""],
	["dodge", "[C] Dodge when the arm comes down", "\"One long stride, whichever way you walk. Then the enemy hits the air.\"", ""],
	["throat", "[F] Take the enemy by the throat", "\"With a small gun your left hand is free. F takes whatever is there.\"", ""],
	["shove", "[V] Shove the enemy over the edge", "\"Stand so that the edge is behind the enemy. No gun up here is better than the edge.\"", "THE EDGE"],
	["hang", "[SPACE] Over the edge", "\"Now you. One hand holds. Do not look down.\"", "THE EDGE"],
	["climb", "[SPACE] Pull yourself up", "\"You will hang there again. Not because I say so.\"", ""],
]
const HAT := [["1a1512", Vector3(0.74, 0.035, 0.74), Vector3(0, 0.17, 0), Vector3(0.05, 0.2, -0.04)], ["15110f", Vector3(0.44, 0.24, 0.44), Vector3(0.0, 0.3, 0), Vector3(-0.06, 0.2, -0.05)],
	["5a1410", Vector3(0.455, 0.05, 0.455), Vector3(0.0, 0.215, 0), Vector3(-0.06, 0.2, -0.05)]]

var arena: Node3D
var me: CharacterBody3D
var body: Node3D # the puppet
var hat: MeshInstance3D
var spade := Node3D.new()
var lamp := Node3D.new() # what the player runs to
var solid := StaticBody3D.new() # what shots meet
var step := -1
var t := 0.0 # seconds of the step
var since := -1.0 # seconds since the step was done, or -1
var up := 0.0 # how far the gravedigger is out, 0-1
var clock := 0.0
var foe: Variant = null # the enemy of the step
var target := Vector3.INF # where the arrow points
var stamps := 0 # what the step began with (`did_at`), in ms
var god := false # whether the player couldn't be hurt before school either
var leaving := false
var falls := Vector3.ZERO # the hat's speed, once the hat flies
var was: Dictionary

# At the start of a first climb, and only there: a player who plays alone, with a mouse, and without a wish of the command line.
static func wanted(on: Node3D) -> bool:
	return on.need_mouse and on.wave == 1 and not on.coop and not on.Trials.goes() and on.option("cmd") == "" and on.option("seed") == "" and DisplayServer.get_name() != "headless" \
		and on.hud.learnt("schooled") == 0 and on.hud.learnt("school") < OFTEN and (on.best == 0 or on.hud.learnt("school") > 0) # `best` is money: a player who has died once has some

func _init(on: Node3D) -> void:
	arena = on
	me = on.player
	name = "digger"

func _ready() -> void:
	arena.digger = self
	arena.hud.learn.call("school")
	god = me.god
	me.god = true
	build()
	arena.play("spade_earth", global_position)
	next()

# --- What the gravedigger is made of ---

# Where the gravedigger comes up: a few steps off with nothing in between, before the player's eyes if there is room.
func grave() -> Vector3:
	var best: Vector3 = me.position - me.basis.z * 5
	var most := -INF
	for c: Vector2i in arena.map:
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * me.position.y
		var to: Vector3 = (at - me.position) * FLAT
		if arena.map[c] != "." or to.length() < 4 or arena.Floors.kept_clear(c, arena.wave) or arena.ray(me.camera.global_position, at + Vector3.UP * 0.5, Arena.WORLD):
			continue
		var worth: float = to.normalized().dot(-me.basis.z) * 3 - absf(to.length() - 6.0) * 0.7 # after the helicopter the player looks out over the edge, and there is no floor ahead
		for way: Vector2i in arena.Floors.WAYS: # with room for the lantern, the spade and the earth
			worth -= float(arena.map.get(c + way, " ") != ".")
		if worth > most:
			most = worth
			best = at
	return best

func build() -> void:
	var at := grave()
	position = at * FLAT
	rotation.y = atan2(at.x - me.position.x, at.z - me.position.z) # with the face to the player
	body = arena.make_puppet("walker", self, Bodies.LOOKS + Bodies.GUISES.find("headsman"))
	hat = Bodies.prop("hat", HAT.map(func(b: Array) -> Array: return [Color(b[0]), b[1], b[2] + Vector3(0, 0.0, 0.0), b[3]]))
	body.pieces[1].mesh.add_child(hat)
	for part: Array in [["4a3826", Vector3(0.05, 1.15, 0.05), Vector3(0, 0.62, 0)], ["4a3826", Vector3(0.26, 0.05, 0.06), Vector3(0, 1.2, 0)], ["3c3a38", Vector3(0.27, 0.34, 0.03), Vector3(0, -0.02, 0)]]:
		spade.add_child(Arena.mesh_box(part[1], Arena.matte(Color(part[0])), part[2]))
	add_child(spade)
	spade.position = Vector3(0.52, 0, -0.32)
	spade.rotation = Vector3(-0.07, 0.2, 0.1)
	for i in 26: # the earth that the gravedigger has pushed up
		var a := i * TAU / 26 + randf() * 0.2
		var clod := Arena.mesh_box(Vector3(randf_range(0.16, 0.34), randf_range(0.1, 0.26), randf_range(0.16, 0.34)), Arena.matte(Color("2a1f16").lerp(Color("3a2c1e"), randf())), Vector3(sin(a), 0, cos(a)) * randf_range(0.42, 0.74) + Vector3.UP * 0.05)
		clod.rotation = Vector3(randf(), randf(), randf()) * 0.8
		add_child(clod)
	lantern(self, Vector3(-0.72, 0, -0.35))
	lantern(lamp, Vector3.ZERO)
	add_child(lamp)
	lamp.top_level = true
	lamp.hide()
	solid.collision_layer = Arena.WORLD
	solid.set_meta("target", self)
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.62, 1.05, 0.5)
	shape.position.y = 0.5
	solid.add_child(shape)
	add_child(solid)
	body.position.y = -2.2

func lantern(on: Node3D, at: Vector3) -> void:
	for part: Array in [[Vector3(0.22, 0.05, 0.22), 0.03, "2a2623"], [Vector3(0.24, 0.05, 0.24), 0.36, "2a2623"], [Vector3(0.1, 0.08, 0.1), 0.42, "1c1a18"]]:
		on.add_child(Arena.mesh_box(part[0], Arena.matte(Color(part[2])), at + Vector3.UP * part[1]))
	for k in 4:
		on.add_child(Arena.mesh_box(Vector3(0.025, 0.3, 0.025), Arena.matte(Color("2a2623")), at + Vector3(0.095 * (k % 2 * 2 - 1), 0.2, 0.095 * (k / 2 * 2 - 1))))
	on.add_child(Arena.mesh_box(Vector3(0.09, 0.15, 0.09), Arena.glow(Color("ffb347"), 5.0), at + Vector3.UP * 0.16))
	var light := OmniLight3D.new()
	light.light_color = Color("ffab52")
	light.light_energy = 2.6
	light.omni_range = 6.0
	light.position = at + Vector3.UP * 0.55
	on.add_child(light)

# --- School ---

func _physics_process(delta: float) -> void:
	clock += delta
	flies(delta)
	if leaving:
		up = move_toward(up, 0, delta / RISES)
		pose(delta)
		if up == 0 and body:
			body.queue_free()
			body = null
			solid.queue_free()
			lamp.hide()
		return
	up = move_toward(up, 1, delta / RISES)
	pose(delta)
	if arena.over or arena.wave != 1 or arena.coop or me.last.how or me.down or arena.next: # the player let go of the edge, or a friend came
		ends(false)
		return
	arena.timer = WAITS
	t += delta
	if since >= 0:
		since += delta
		if since > PRAISE:
			next()
	elif is_done():
		since = 0.0
		says("teacher_nod", 1.05)
	elif t > 1.0 and STEPS[step][0] in ["shoot", "hit", "dodge", "throat", "shove"] and not lives():
		calls()

func next() -> void:
	step += 1
	t = 0.0
	since = -1.0
	target = Vector3.INF
	lamp.hide()
	was = arena.hud.did_at.duplicate()
	if step >= STEPS.size():
		ends(true)
		return
	begins(STEPS[step][0])
	says("teacher_word", 1.0)

# Whether the player has done that since the step began.
func did(what: String) -> bool:
	return arena.hud.did_at.get(what, -1) != was.get(what, -1)

func lives() -> bool:
	return is_instance_valid(foe) and foe.health > 0 and foe.is_in_group("enemies")

# What the step needs before the player can do the step.
func begins(what: String) -> void:
	match what:
		"run":
			target = far_cell()
			lamp.global_position = target
			lamp.show()
			arena.play("lamp_match", target)
			target += Vector3.UP * 1.1
		"over":
			var crates: Array = arena.hud.console.places("crate")
			crates.sort_custom(func(a: Array, b: Array) -> bool: return a[0].distance_to(me.position) < b[0].distance_to(me.position))
			if not crates: # a tower without a coffin to jump over
				next()
				return
			target = crates[0][0] + Vector3.UP * 1.3
		"shoot", "shove":
			me.guns.map(me.loadout.fill)
			if lives(): # the next one stands at the edge
				foe.hurt(100000)
		"reload":
			var g: Dictionary = me.weapon()
			g.ammo = clampi(g.ammo, 1, maxi(g.stats.mag - 5, 1))
			g.reserve = maxi(g.reserve, g.stats.mag)
		"hang":
			var edge: Array = me.edge.nearest()
			target = edge[0] + Vector3.UP * 1.2 if edge else Vector3.INF

func is_done() -> bool:
	match STEPS[step][0]:
		"come": return up == 1 and flat_to(global_position) < 3.4
		"run": return did("sprint") and flat_to(target) < 2.2
		"over": return did("hurdle")
		"shoot": return foe != null and not lives()
		"reload": return did("reload") and me.reloading <= 0
		"hit": return did("hit") or did("crushes")
		"dodge": return did("sidestep") or did("dodge") and t > 16
		"throat":
			if me.holds.has("throat") and lives(): # so that the kick is the end of the enemy
				foe.health = mini(foe.health, 12)
			return did("throat") and not me.holds.has("throat")
		"shove": return (did("shove") or did("tip") or did("kick")) and not lives()
		"hang": return me.edge.hangs()
		"climb": return me.edge.how == "" and me.is_on_floor()
	return true

func flat_to(there: Vector3) -> float:
	return ((there - me.position) * FLAT).length()

# A free cell that the player has to run for, and sees.
func far_cell() -> Vector3:
	var best: Vector3 = me.position - me.basis.z * 6
	var least := INF
	for c: Vector2i in arena.map:
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * me.position.y
		if arena.map[c] != "." or arena.Floors.kept_clear(c, arena.wave) or arena.ray(me.camera.global_position, at + Vector3.UP * 0.6, Arena.WORLD):
			continue
		var off := absf(flat_to(at) - 13.0) + randf()
		if off < least:
			least = off
			best = at
	return best

# An enemy for the step, out of the next grave. For the shove the enemy stands at the edge, looks down at the city, and only turns round when the player is there.
func calls() -> void:
	var before := get_tree().get_nodes_in_group("enemies")
	arena.spawn_enemy("walker")
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if e not in before:
			foe = e
	if not lives():
		return
	if STEPS[step][0] != "shove": # not from the other end of the floor
		var near: Array = arena.spawns.filter(func(at: Vector3) -> bool: return flat_to(at) > 5)
		near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return flat_to(a) < flat_to(b))
		if near:
			foe.position = Vector3(near[0].x, foe.position.y, near[0].z)
		return
	var edge: Array = me.edge.nearest(0, me.position - me.basis.z * 5)
	if edge:
		foe.unearth()
		foe.position = edge[0] - edge[1].off * 0.35
		foe.ground = foe.position.y
		foe.rotation.y = atan2(-edge[1].off.x, -edge[1].off.z)
		foe.set_physics_process(false)
		foe.health = 400 # the edge has to kill this enemy, and not the butt of the gun
		target = foe.position + Vector3.UP * 2.1

func _process(_delta: float) -> void:
	if not lives() or foe.is_physics_processing():
		return
	var near := flat_to(foe.position)
	if near < 1.7 and arena.Enemy.Brink.edge(foe, foe.position - me.position) or near < 0.9 or did("hit") or leaving: # with the edge behind the enemy
		foe.set_physics_process(true)

func says(voice: String, pitch: float) -> void:
	arena.play(voice, global_position + Vector3.UP * 1.3, pitch)

# For signs.gd.
func tag() -> Array:
	if leaving or since >= 0 or up < 0.5 or step >= STEPS.size():
		return []
	if STEPS[step][0] == "throat" and me.holds.has("throat"):
		return ["[V] Kick the enemy off", ["\"Now the boot. Or RIGHT, and the gun goes under the chin.\""]]
	return [STEPS[step][1], [STEPS[step][2]]]

func arrow() -> Array:
	if leaving or since >= 0 or step >= STEPS.size() or not STEPS[step][3] or step and not target.is_finite():
		return []
	return [STEPS[step][3], target if step else global_position + Vector3.UP * 1.9, arena.hud.AMBER, 3.0]

# --- How the gravedigger moves ---

func pose(delta: float) -> void:
	if not body:
		return
	var to: Vector3 = (me.position - global_position) * FLAT
	var way := wrapf(atan2(-to.x, -to.z) - rotation.y, -PI, PI)
	var quick := 1 - exp(-delta * 7)
	var deep := lerpf(2.2, SUNK, smoothstep(0, 1, up))
	body.position.y = -deep + sin(clock * 1.7) * 0.012
	body.rotation.y = lerp_angle(body.rotation.y, clampf(way, -0.9, 0.9), quick * 0.6)
	if up < 1 and randf() < delta * 30:
		var dirt = arena.burst(global_position + Vector3(randfn(0, 0.3), 0.1, randfn(0, 0.3)), Color("3a2c1e"), 5, 0.07)
		dirt.direction = Vector3.UP
	var nod := sin(clock * 11) * 0.22 * float(since >= 0 and since < 0.9) # well done
	var talks := sin(clock * 19) * 0.07 * float(t < 1.6 and since < 0)
	body.turn(0, -0.12 + sin(clock * 1.1) * 0.04, 0, sin(clock * 0.8) * 0.05, quick)
	body.turn(1, 0.06 + nod + talks, clampf(way, -0.6, 0.6) * 0.4, sin(clock * 0.6) * 0.12, quick)
	body.reach(5, body.to_local(spade.to_global(Vector3(0, 1.06, 0.03))), Vector3(1, -0.4, 0.4), quick)
	if target.is_finite() and not leaving: # shows the way
		var there: Vector3 = body.to_local(target) - Vector3(-0.3, 1.4, 0)
		body.reach(3, Vector3(-0.3, 1.4, 0) + there.normalized() * 0.66, Vector3(-1, -0.5, 0.3), quick)
	else:
		body.reach(3, Vector3(-0.38, 0.95 + sin(clock * 1.4) * 0.03, -0.26 - 0.12 * absf(sin(clock * 2.6)) * float(t < 2.0)), Vector3(-1, -0.2, 0.5), quick)

# --- The end of school ---

func ends(whole: bool) -> void:
	leaving = true
	target = Vector3.INF
	me.god = god
	arena.digger = null
	arena.timer = 9.0 if whole else 4.0
	if whole:
		me.health = me.max_health
		me.guns.map(me.loadout.fill)
		arena.hud.learn.call("schooled")
		arena.hud.announce("SCHOOL IS OUT\nF takes, V hits. The rest you learn while dying")
		arena.hud.announce("THE HEART IS YOU\nblack means nearly dead. One medkit lies on every floor")
		says("buried_laugh", 1.0)
		arena.play("spade_earth", global_position, 0.93)

# A shot has met the gravedigger (`trace` in shots.gd): school is over, and in the gravedigger's place a zombie dies who can come apart.
func struck(at: Vector3, way: Vector3) -> void:
	if leaving or not body:
		return
	ends(false)
	arena.hud.learn.call("schooled")
	arena.hud.announce("NO MORE SCHOOL\nHOW TO PLAY in your grave has the rest")
	var e: Node3D = arena.make_enemy("walker")
	e.look = body.look
	e.position = body.global_position + Vector3.UP * SUNK
	e.rotation.y = body.global_rotation.y
	arena.game.add_child(e)
	arena.alive += 1
	e.unearth()
	e.ground = e.position.y
	hat.reparent(self)
	falls = way * 3.5 + Vector3(randfn(0, 0.8), 5.5, randfn(0, 0.8))
	body.queue_free()
	body = null
	solid.queue_free()
	arena.burst(at, Color("7a0c08"), 40, 0.06)
	e.wound(1, Vector3.ZERO, 400)
	e.hurt(100000, true)
	if is_instance_valid(e) and e.parts:
		e.shove(way * 5 + Vector3.UP * 2)

# The hat comes down again, and stays.
func flies(delta: float) -> void:
	if not falls:
		return
	falls.y -= 9.8 * delta
	hat.position += falls * delta
	hat.rotation += Vector3(2.6, 1.7, 0.9) * delta
	if hat.position.y < 0.02 and falls.y < 0:
		arena.play("teacher_hat", hat.global_position)
		falls = Vector3.ZERO
		hat.position.y = -0.13
		hat.rotation = Vector3(0.04, hat.rotation.y, 0.05)

func _exit_tree() -> void:
	if is_instance_valid(arena) and arena.digger == self:
		arena.digger = null
