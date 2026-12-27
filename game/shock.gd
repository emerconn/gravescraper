extends MultiMeshInstance3D
# Current. A generator that catches (goals.gd) lets go of the whole charge at once: block lightning jumps from the generator to every enemy the lightning can
# reach and on from one enemy to the next, and for LASTS seconds the enemies stand there up on tiptoe and can't do anything but shake, so the player can
# get away (the user). Then some enemies go down kneeling, some fall over like a board, and some reel about smoking.
# The current isn't a weapon: the current hurts enemies a little, kills only enemies that were nearly dead, and pays nothing. But an enemy the player shoots while the current holds the enemy goes
# off in sparks, an enemy the player pushes goes over as stiff as a board, and an enemy that gets near, or is thrown there, is caught as well.
# There's a single node of this kind (arena.shock), and the node draws everything in one go: arcs, the bones that shine through for a blink, and every enemy's
# shadow, because the engine's lamps throw none. enemy.gd calls `step` of a Held instead of the enemy's own `step`, through `volts`. Every machine does
# all of this alone for the machine's own zombies, and says so (SHOCKED in coop.gd): the other machines only show the current.

const Arena := preload("res://game/arena.gd")
const Bolt := preload("res://game/bolt.gd")
const Brink := preload("res://game/brink.gd")
const LASTS := 4.0 # seconds
const REACH := 9.0 # metres from the source of the current
const JUMPS := 4.6 # and from one to the next,
const WET := 1.6 # times as far where rain falls, or on steel
const FURTHEST := 16.0 # but nobody further off than this
const MOST := 24 # enemies at once
const NEAR_TO := 0.022 # seconds a metre until the current gets there: the player sees the current go from one enemy to the next
const HURTS := 0.07 # of an enemy's health, and only once. An enemy with less health dies
const LONGEST := 9.0 # whatever happens to the enemy, the current lets go after that: an enemy that stands there for good would keep the next floor away
const KNEELS := 1.45 # seconds
const REELS := 1.3
const TOPPLES := 10.0 # how fast a board falls over
const SMOKES := 2.6 # seconds after the current
const FLAT := Vector3(1, 0, 1)
const LIGHT := Color("4d8cff") # any paler and the film turns the light yellow (film.gd)
const THIN := [0.0045, 0.017] # how wide an arc is for each metre from the player's eyes: from across the room the player still has to see the arc, and an arc right before the player must not fill the view
const EMBER := Color("ffb050")

const SHADES := 170 # boxes of shadow, which are drawn first,
const SKELETONS := 2 # then bones, of so many at once,
const BLINK := 4 # steps
const ARCS := 460 # and then arcs. Each arc goes away alone, or when the arc's place is needed
const STRIKES := 0.5 # seconds at least between two that light up everything: more than three a second make some people ill

# How each cramp holds an enemy: how far back the chest and the head go, then for the left and the right arm: forwards, out to the side, and
# how far the elbow is bent. Head and chest together stay under 1, or from in front there's only a chin, and nothing of the face.
const CRAMPS := [
	[0.38, 0.5, [0.35, 1.45, 0.1], [0.3, 1.5, 0.15]], # flung out
	[0.3, 0.35, [0.75, -0.25, 2.2], [0.7, -0.3, 2.25]], # drawn up against the chest
	[0.28, 0.65, [2.75, 0.35, 1.0], [2.6, 0.3, 1.2]], # clawing at the ceiling
	[0.55, 0.35, [-0.95, 0.45, 0.1], [-0.9, 0.5, 0.15]], # behind the back
	[-0.12, 0.25, [2.15, -0.3, 2.05], [2.2, -0.25, 2.0]], # holding the head
	[0.35, 0.2, [0.6, -0.25, 2.25], [1.0, 1.35, 0.1]], # one of each
	[0.3, 0.7, [0.0, 0.1, 0.0], [0.05, 0.12, 0.0]], # like a post
	[0.1, 0.4, [1.5, 0.05, 0.1], [2.8, 0.4, 0.9]]] # one straight at you

# Where the bones are in each piece, as seen from the middle of the piece: [where, how big]
const SKULL := [[Vector3(0, 0.1, 0.02), Vector3(0.27, 0.12, 0.29)], [Vector3(0, 0.035, 0.09), Vector3(0.25, 0.09, 0.14)], [Vector3(0, 0.045, -0.13), Vector3(0.28, 0.035, 0.05)],
	[Vector3(-0.1, -0.04, -0.11), Vector3(0.06, 0.06, 0.08)], [Vector3(0.1, -0.04, -0.11), Vector3(0.06, 0.06, 0.08)], [Vector3(0, 0.0, -0.14), Vector3(0.03, 0.06, 0.03)],
	[Vector3(-0.066, -0.095, -0.14), Vector3(0.026, 0.042, 0.02)], [Vector3(-0.022, -0.095, -0.15), Vector3(0.028, 0.046, 0.02)], [Vector3(0.022, -0.095, -0.15), Vector3(0.028, 0.046, 0.02)], [Vector3(0.066, -0.095, -0.14), Vector3(0.026, 0.042, 0.02)],
	[Vector3(-0.045, -0.15, -0.14), Vector3(0.028, 0.034, 0.02)], [Vector3(0, -0.15, -0.145), Vector3(0.028, 0.034, 0.02)], [Vector3(0.045, -0.15, -0.14), Vector3(0.028, 0.034, 0.02)], [Vector3(0, -0.19, -0.1), Vector3(0.18, 0.035, 0.09)],
	[Vector3(-0.1, -0.15, 0.0), Vector3(0.03, 0.09, 0.13)], [Vector3(0.1, -0.15, 0.0), Vector3(0.03, 0.09, 0.13)]]
const RIBS := [[Vector3(0, 0.0, 0.1), Vector3(0.055, 0.5, 0.06)], [Vector3(0, 0.05, -0.15), Vector3(0.045, 0.26, 0.03)], [Vector3(-0.13, 0.215, -0.1), Vector3(0.22, 0.03, 0.04)], [Vector3(0.13, 0.215, -0.1), Vector3(0.22, 0.03, 0.04)],
	[Vector3(-0.115, 0.15, -0.14), Vector3(0.18, 0.028, 0.03)], [Vector3(0.115, 0.15, -0.14), Vector3(0.18, 0.028, 0.03)], [Vector3(-0.125, 0.085, -0.14), Vector3(0.2, 0.028, 0.03)], [Vector3(0.125, 0.085, -0.14), Vector3(0.2, 0.028, 0.03)],
	[Vector3(-0.13, 0.02, -0.14), Vector3(0.21, 0.028, 0.03)], [Vector3(0.13, 0.02, -0.14), Vector3(0.21, 0.028, 0.03)], [Vector3(-0.14, -0.045, -0.13), Vector3(0.17, 0.028, 0.03)], [Vector3(0.14, -0.045, -0.13), Vector3(0.17, 0.028, 0.03)], [Vector3(-0.16, -0.11, -0.11), Vector3(0.12, 0.028, 0.03)], [Vector3(0.16, -0.11, -0.11), Vector3(0.12, 0.028, 0.03)],
	[Vector3(-0.225, 0.12, 0), Vector3(0.028, 0.03, 0.22)], [Vector3(0.225, 0.12, 0), Vector3(0.028, 0.03, 0.22)], [Vector3(-0.235, 0.02, 0), Vector3(0.028, 0.03, 0.22)], [Vector3(0.235, 0.02, 0), Vector3(0.028, 0.03, 0.22)], [Vector3(-0.23, -0.08, 0), Vector3(0.028, 0.03, 0.2)], [Vector3(0.23, -0.08, 0), Vector3(0.028, 0.03, 0.2)]]
const PELVIS := [[Vector3(-0.11, 0.02, 0), Vector3(0.13, 0.13, 0.05)], [Vector3(0.11, 0.02, 0), Vector3(0.13, 0.13, 0.05)], [Vector3(0, 0.02, 0.06), Vector3(0.07, 0.14, 0.05)], [Vector3(0, -0.06, -0.02), Vector3(0.12, 0.04, 0.05)]]
const BONE := [[Vector3.ZERO, Vector3(0.045, 0.3, 0.045)], [Vector3(0, 0.15, 0), Vector3(0.085, 0.055, 0.075)]] # an arm or a leg
const FOOT := [[Vector3(-0.025, 0.02, 0.06), Vector3(0.035, 0.27, 0.035)], [Vector3(0.03, 0.02, 0.06), Vector3(0.028, 0.27, 0.028)], [Vector3(0, -0.14, -0.03), Vector3(0.07, 0.03, 0.22)]]
const HAND := [[Vector3(-0.025, 0.05, 0), Vector3(0.03, 0.26, 0.03)], [Vector3(0.025, 0.05, 0), Vector3(0.028, 0.26, 0.028)], [Vector3(0, -0.13, 0), Vector3(0.07, 0.05, 0.04)], [Vector3(-0.028, -0.185, 0), Vector3(0.018, 0.06, 0.02)], [Vector3(0.0, -0.19, 0), Vector3(0.018, 0.07, 0.02)], [Vector3(0.028, -0.185, 0), Vector3(0.018, 0.06, 0.02)]]
const BONES := [RIBS, SKULL, BONE, BONE, BONE, BONE, PELVIS, FOOT, HAND, FOOT, HAND] # as the pieces in enemy.gd
const SPINES := 72 # boxes that one skeleton has, at most
const LOOKS_LIKE := 0.36 # how bright the bones are

# A source that has caught, and is still sparking.
class Field:
	var at := Vector3.ZERO # what the current comes out of
	var t := 0.0
	var hum: AudioStreamPlayer3D
	var lasts := LASTS
	var reach := REACH
	var jumps := JUMPS
	var left := [] # the enemies the current may still get to, the nearest first
	var tried := 0 # how many enemies in a row the current didn't get to
	var who: Array[Held] = []
	var next := 0 # which enemy is looked at next, in case the enemy has come near meanwhile

var arena: Node3D
var clock := 0.0 # what each arc goes by
var fields: Array[Field] = []
var held := {} # by the number of the enemy: every enemy that the current holds, or that still smokes
var block := 0 # where the next one of an arc goes,
var shadow := 0 # and of a shadow
var up_next := 0 # whose shadow is drawn next
var blinking: Array[Held] = []
var glare := OmniLight3D.new() # at the source of the current,
var roams := OmniLight3D.new() # and a light that jumps about among the enemies
var moves := 0.0
var strikes := 0.0 # seconds until the next one that lights up everything
var bright := 0.0 # how much of the last one is left
var hums := 0.0
var tingles := 0.0 # you, for so many seconds
var twitching := 0

func _ready() -> void:
	name = "shock"
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = SHADES + SKELETONS * SPINES + ARCS
	var look := ShaderMaterial.new()
	look.shader = arena.city.bolt.material_override.shader # the same as the lightning outside, or the browser has another one to compile
	for what: String in ["heat", "side", "grown", "rim"]:
		look.set_shader_parameter(what, 1.0)
	material_override = look
	custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lamp: OmniLight3D in [glare, roams]:
		lamp.light_color = LIGHT
		lamp.hide()
		add_child(lamp)
	glare.omni_range = 15
	roams.omni_range = 8
	wipe()
	hide()

# No arc is there any more, and the clock starts again: the time that each block knows has only so many digits.
func wipe() -> void:
	clock = 0.0
	for i in multimesh.instance_count:
		multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0.001))

func is_on() -> bool:
	return not fields.is_empty()

# --- When the current goes off ---

# at: where the current comes out of, a little over what stands there. Every player's machine does this alone.
func discharge(at: Vector3, lasts := LASTS, reach := REACH) -> void:
	var far: float = WET if arena.rig or arena.rains_on(maxi(arena.wave, 1)) and not (arena.shell and arena.shell.is_covered(at)) else 1.0
	var f := Field.new()
	f.at = at
	f.lasts = lasts
	f.reach = reach
	f.jumps = JUMPS * far
	f.left = arena.near(at + Vector3.DOWN * 1.4, FURTHEST).filter(func(e: Node3D) -> bool: return arena.is_ours(e) and can(e))
	f.left.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	fields.append(f)
	show()
	spreads(f)
	strikes = 1.0
	bright = 1.0
	moves = 0.0
	glare.position = at + Vector3.UP * 0.5
	arena.bits.flare(at, LIGHT, 3.0, 5.0, 0.5)
	arena.play("cord_fault", at)
	f.hum = arena.play_on("cord_hum", at, 1.0, 0.0, self)
	arena.only_here(bursts_out.bind(at))
	for k in 7: # and into the floor and the walls around the source
		var out := Vector3(randfn(0, 1), randf_range(-0.6, 0.5), randfn(0, 1)).normalized()
		var hit: Dictionary = arena.ray(at, at + out * 6, Arena.WORLD)
		strand(at, hit.position if hit else at + out * 4, 9, 0.075, 0.3, 1.0, randf_range(0.16, 0.34))
		if hit and k < 4:
			arena.only_here(arena.splat.bind(hit.position, hit.normal, randf_range(0.5, 1.0), Arena.SOOT, 1))
	var off: float = at.distance_to(arena.player.position)
	if off < reach + 6:
		arena.city.bolt.glow(0.9, at)
		arena.player.shake = maxf(arena.player.shake, 1.2 * clampf(1.4 - off / 12, 0.3, 1))

# From each enemy to the nearest: first the enemies next to the source, and from there on, so the current runs through a crowd like a net. A few in every step,
# because each jump asks what's in between, and a few a step is as fast as the player can see the current go.
func spreads(f: Field) -> void:
	for k in 4:
		if f.left.is_empty() or f.who.size() >= MOST:
			f.left.clear()
			return
		var e: Variant = f.left.pop_front()
		if not can(e):
			continue
		if gets_at(f, e):
			f.tried = 0
		elif f.tried <= f.left.size(): # enemies that the current reaches later may be next to this enemy
			f.tried += 1
			f.left.append(e)

# Whether the current gets to the enemy, and from where.
func gets_at(f: Field, e: Node3D) -> bool:
	var chest := chest_of(e)
	var from: Held = null
	var way := INF
	if chest.distance_to(f.at) < f.reach and arena.ray(f.at, chest, Arena.WORLD).is_empty():
		way = chest.distance_to(f.at) * 0.75 # rather from here
	for h: Held in f.who:
		if not is_instance_valid(h.who) or h.at.distance_to(chest) > minf(f.jumps, way):
			continue
		if arena.ray(h.at, chest, Arena.WORLD).is_empty():
			from = h
			way = h.at.distance_to(chest)
	if way == INF:
		return false
	var h := Held.new(self, f.at, e, from)
	h.waits = maxf((from.waits if from else 0.0) + way * NEAR_TO - f.t, 0.001)
	h.long = maxf(f.lasts - f.t, 0.7) + randf_range(-0.1, 0.45)
	f.who.append(h)
	held[e.get_instance_id()] = h
	return true

# Another machine's zombies, when that machine says that the current holds the zombies.
func friends() -> void:
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) or not e.flags & arena.Coop.SHOCKED or held.has(e.get_instance_id()) and not held[e.get_instance_id()].over:
			continue
		var chest := chest_of(e)
		var from: Held = null
		var f: Field = fields[0]
		for other: Field in fields:
			if other.at.distance_to(chest) < f.at.distance_to(chest):
				f = other
		var way := f.at.distance_to(chest) * 0.75
		for h: Held in f.who:
			if is_instance_valid(h.who) and h.at.distance_to(chest) < way:
				from = h
				way = h.at.distance_to(chest)
		var h := Held.new(self, f.at, e, from)
		h.waits = 0.001
		f.who.append(h)
		held[e.get_instance_id()] = h

# A boss never meets the current, and the current leaves some enemies alone: in the ground still, on the player's face, over the edge, or held by the current already.
func can(e: Variant) -> bool:
	if not is_instance_valid(e) or e.boss or e.health <= 0 or e.is_queued_for_deletion() or held.has(e.get_instance_id()) and not held[e.get_instance_id()].over:
		return false
	if e.kind == "leech":
		return not (e.on or e.in_hand or e.rides or e.eats > 0 or e.rising > 0)
	return not (e.clinging or e.goes_down or e.lurks or e.rope or e.below > 0 or e.swallows > 0 or e.has_meta("full") or e.rising > e.RISE * 0.7 or e.position.y < e.ground - 2)

static func chest_of(e: Node3D) -> Vector3:
	if e.parts:
		return e.parts[0].global_position
	if e.giant:
		return e.nearest_to(e.position) + Vector3.UP * 0.8
	return e.middle() if e.rising > 0 or e.kind == "crow" else e.position + Vector3.UP * (0.45 if e.crawling else 0.25 if e.kind == "leech" else 1.15 * e.size)

# --- Every step ---

func _physics_process(delta: float) -> void:
	if fields.is_empty() and held.is_empty():
		return
	clock += delta
	for f: Field in fields.duplicate():
		f.t += delta
		if f.t > f.lasts:
			arena.hush(f.hum)
			fields.erase(f)
			if fields.is_empty():
				arena.play("cord_burn", f.at)
				blows_out(f.at)
			continue
		if is_instance_valid(f.hum):
			f.hum.pitch_scale = 0.48 + 0.52 * smoothstep(0.0, 0.63, f.lasts - f.t)
		elif f.lasts - f.t > 0.63:
			f.hum = arena.play_on("cord_hum", f.at, 1.0, 0.0, self)
		if f.left:
			spreads(f)
		elif f.t < f.lasts - 0.6 and f.who.size() < MOST: # an enemy that comes near the source, or is thrown there
			var all := get_tree().get_nodes_in_group("enemies")
			for k in 2 if all else 0:
				f.next += 1
				var e: Node3D = all[f.next % all.size()]
				if arena.is_ours(e) and can(e) and e.position.distance_to(f.at) < FURTHEST:
					gets_at(f, e)
		source(f, delta)
	if fields and arena.coop:
		friends()
	for id: int in held.keys():
		var h: Held = held[id]
		if not is_instance_valid(h.who) or h.who.is_queued_for_deletion() or h.done():
			h.lets_go()
			held.erase(id)
			continue
		h.goes_on(delta)
	for k in 2:
		cast_shadows()
	if fields:
		twitch()
		noise(delta)
	lights(delta)
	if tingles > 0:
		tingles -= delta
		var me: CharacterBody3D = arena.player
		me.neck.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1.3)) * 0.85 * minf(tingles, 0.7) * arena.hud.movement.value
		me.arms.speed += Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)) * 0.3 * minf(tingles, 0.7)
		if randf() < tingles * 0.35 and not me.grabbing: # some of the current is still in what the player holds
			var gun: Transform3D = me.gun.global_transform
			strand(gun * Vector3(randfn(0, 0.03), randf_range(-0.06, 0.05), randf_range(-0.3, 0.05)), gun * Vector3(randfn(0, 0.03), randf_range(-0.06, 0.05), randf_range(-0.35, 0.1)), 4, 0.005, 0.018, 0.8, 0.07, 0.04)
	if fields.is_empty() and held.is_empty():
		glare.hide()
		roams.hide()
		hide()
		wipe()

func _process(_delta: float) -> void:
	if visible:
		material_override.set_shader_parameter("now", clock + Engine.get_physics_interpolation_fraction() / 60)

# What crawls over the engine, and from the engine into the floor.
func source(f: Field, _delta: float) -> void:
	if randf() < 0.45:
		var from := f.at + Vector3(randfn(0, 0.35), randf_range(-0.9, 0.1), randfn(0, 0.35))
		var out := Vector3(randfn(0, 1), 0, randfn(0, 1)).normalized() * randf_range(0.5, 1.7)
		strand(from, Vector3(f.at.x + out.x, f.at.y - 1.42, f.at.z + out.z), 5, 0.035, 0.12, 0.8, 0.09)
	if randf() < 0.2:
		arena.only_here(sparks.bind(f.at + Vector3(randfn(0, 0.3), randf_range(-0.7, 0.1), randfn(0, 0.3)), 7))

# The dead aren't done, as always.
func twitch() -> void:
	twitching += 1
	var all := get_tree().get_nodes_in_group("bodies")
	if not all or twitching % 3:
		return
	var e: Node3D = all[twitching / 3 % all.size()]
	if not e.parts or held.has(e.get_instance_id()) or fields[0].at.distance_to(e.parts[0].position) > fields[0].reach * 0.75:
		return
	jerk(e, 1.5)
	if randf() < 0.5:
		var at: Vector3 = e.parts.pick_random().position
		strand(at, at + Vector3(randfn(0, 0.5), 0.15, randfn(0, 0.5)), 4, 0.03, 0.09, 0.8, 0.1)

static func jerk(e: Node3D, much: float) -> void:
	for b: RigidBody3D in e.parts:
		if not b.freeze:
			b.sleeping = false
			b.apply_central_impulse((e.random_direction() * much + Vector3.UP * much * 0.5) * b.mass)

func noise(delta: float) -> void:
	hums -= delta
	if hums > 0:
		return
	hums = randf_range(0.13, 0.3)
	var all := held.values().filter(func(h: Held) -> bool: return h.is_in())
	if all:
		arena.play("arc_jump", all.pick_random().at, randf_range(0.76, 1.32), randf_range(-3, 1))

# The light never goes dark and bright again more than twice a second: what flickers in between is only where the light comes from.
func lights(delta: float) -> void:
	bright = move_toward(bright, 0, delta * 5.5)
	strikes -= delta
	moves -= delta
	var on := is_on()
	glare.visible = on or glare.light_energy > 0.05
	roams.visible = glare.visible
	if not on:
		glare.light_energy = move_toward(glare.light_energy, 0, delta * 30)
		roams.light_energy = move_toward(roams.light_energy, 0, delta * 24)
		return
	var f: Field = fields[-1]
	if strikes <= 0:
		strikes = STRIKES + randf_range(0.0, 0.7)
		bright = randf_range(0.5, 0.8)
		var all := held.values().filter(func(h: Held) -> bool: return h.is_in())
		for k in 2 if all else 0:
			var h: Held = all.pick_random()
			h.spasm = 1.0
			strand(h.comes_from(), h.at, 11, 0.11, 0.3, 1.0, 0.16)
			arena.bits.flare(h.at, LIGHT, 1.6, 2.5, 0.2)
	if moves <= 0:
		moves = randf_range(0.05, 0.13)
		glare.position = f.at + Vector3(randfn(0, 0.45), randf_range(0.2, 0.75), randfn(0, 0.45))
		var all := held.values()
		roams.position = (all.pick_random().at + Vector3(randfn(0, 0.3), randf_range(-0.7, 0.9), randfn(0, 0.3))) if all else f.at + Vector3(randfn(0, 2), 0, randfn(0, 2))
	var fades := smoothstep(0, 0.35, f.lasts - f.t)
	glare.light_energy = (6.5 + 5.0 * bright * bright + randf_range(-0.4, 0.4)) * fades
	roams.light_energy = (6.5 + 2.5 * bright + randf_range(-0.4, 0.4)) * fades

# --- What the current looks like ---

# Crooked, and never the same way twice. The strand goes away alone after so many seconds. nearer: metres in front of the strand's place, or the strand would
# be inside the enemy that the strand crawls over.
func strand(from: Vector3, to: Vector3, many: int, wide: float, strays: float, hot := 1.0, lives := 0.1, nearer := 0.0) -> void:
	var how := Color(hot, 0, nearer, clock + lives)
	var eye: Vector3 = arena.player.camera.global_position
	var at := from
	for i in many:
		var next := to
		if i < many - 1:
			next = from.lerp(to, (i + 1.0) / many) + Vector3(randfn(0, strays), randfn(0, strays), randfn(0, strays))
		var off := minf(eye.distance_to(at), eye.distance_to(next))
		Bolt.put(multimesh, SHADES + SKELETONS * SPINES + block, at, next, clampf(wide * randf_range(0.65, 1.35), off * THIN[0], off * THIN[1]), how, i * 0.7)
		block = (block + 1) % ARCS
		at = next

func sparks(at: Vector3, many: int, big := 0.04, fast := 5.0, color := Color("cfe8ff")) -> void:
	var s = arena.burst(at, color, many, big)
	s.shine = 4.0
	s.direction = Vector3.UP
	s.spread = 150
	s.slowest = 0.5
	s.fastest = fast
	s.life = 0.55
	s.shrinks = true

func smoke(at: Vector3, many: int, big := 0.2) -> void:
	var s = arena.burst(at, Color("8d8f96").darkened(randf() * 0.6), many, big)
	s.smoke = true
	s.shine = 0.45
	s.direction = Vector3.UP
	s.spread = 26
	s.slowest = 0.3
	s.fastest = 1.4
	s.gravity = 0.5
	s.damping = 0.5
	s.life = 1.8
	s.smallest = 0.4
	s.shrinks = true

func bursts_out(at: Vector3) -> void:
	sparks(at, 48, 0.06, 13.0)
	sparks(at, 30, 0.05, 8.0, EMBER)
	smoke(at + Vector3.DOWN * 0.3, 14, 0.3)

func blows_out(at: Vector3) -> void:
	arena.only_here(func() -> void:
		sparks(at, 14, 0.045, 5.0, EMBER)
		smoke(at, 8, 0.26))

# The enemy's skull and ribs shine through the skin for a blink.
func bare(h: Held, slot: int) -> void:
	var from := SHADES + slot * SPINES
	var n := 0
	var how := Color(LOOKS_LIKE, 0, 0.34, clock + (BLINK + 1.5) / 60)
	for i in 11:
		var piece: Dictionary = h.who.pieces[i]
		if piece.has("gone"):
			continue
		var at: Transform3D = piece.mesh.global_transform
		var fits: float = piece.size.x / [0.6, 0.4, 0.2, 0.16, 0.2, 0.16, 0.44, 0.18, 0.17, 0.18, 0.17][i] if i < 2 else 1.0
		for b: Array in BONES[i]:
			if n >= SPINES:
				return
			multimesh.set_instance_transform(from + n, Transform3D(at.basis * Basis.from_scale(b[1] * fits), at * (b[0] * fits)))
			multimesh.set_instance_custom_data(from + n, how)
			n += 1

# The lamps here throw no shadows. So this function draws the shadows: every enemy's, from where the light is right now, over the floor and up the wall
# behind the enemy, which is why the shadows jump.
func cast_shadows() -> void:
	if fields.is_empty() or held.is_empty() or arena.Quality.level < 1:
		return
	var all := held.values()
	up_next = (up_next + 1) % all.size()
	var h: Held = all[up_next]
	var e = h.who
	if not is_instance_valid(e) or e.pieces.size() < 11 or e.rising > 0 or e.position.distance_to(arena.player.position) > 18:
		return
	var light := glare.position
	var low: float = e.position.y if e.is_on_floor() or not e.parts else e.ground
	var off: Vector3 = (h.at - light) * FLAT
	var far := off.length()
	if far < 0.5 or far > 13:
		return
	var way := off / far
	var hit: Dictionary = arena.ray(h.at, h.at + way * 9, Arena.WORLD)
	var out := Vector3.ZERO
	var wall := Vector3.ZERO
	if hit and absf(hit.normal.y) < 0.3:
		out = hit.normal
		wall = hit.position + out * 0.025
	var throws := func(p: Vector3) -> Array: # where the shadow falls: [there, whether the place is on the wall, how much bigger]
		var up := p.y - low
		var tall := light.y - low
		var d := p - light
		var s := tall / (tall - up) if up < tall - 0.2 else INF
		var most: float = 13.0 / maxf((d * FLAT).length(), 0.1)
		if out != Vector3.ZERO:
			var to_wall := (wall - light).dot(out) / minf(d.dot(out), -0.01)
			if to_wall < s:
				return [light + d * to_wall, true, to_wall]
		s = minf(s, most)
		var there := light + d * s
		return [Vector3(there.x, low + 0.03, there.z), false, s]
	var dark := -0.72 * (1 - far / 18)
	var how := Color(dark, 0, 0, clock + 0.16)
	var joint := func(i: int) -> Array: return throws.call(e.pieces[i].mesh.global_position)
	var hips: Array = joint.call(e.HIPS)
	var chest: Array = joint.call(0)
	var parts := [[hips, chest, 0.42]]
	if not e.pieces[1].has("gone"):
		parts.append([chest, joint.call(1), 0.3])
	for i: int in [7, 9]:
		if not e.pieces[i].has("gone"):
			parts.append([joint.call(i), hips, 0.17])
	for i: int in [8, 10]:
		if not e.pieces[i].has("gone"):
			parts.append([joint.call(i), chest, 0.14])
	for p: Array in parts:
		var a: Array = p[0]
		var b: Array = p[1]
		if a[1] == b[1]:
			shade(a[0], b[0], p[2] * e.size * (a[2] + b[2]) / 2, out if a[1] else Vector3.UP, how)
			continue
		var on_floor: Array = a if not a[1] else b
		var on_wall: Array = b if not a[1] else a
		var corner: Vector3 = (on_wall[0] * FLAT).lerp(on_floor[0] * FLAT, 0.12) # about where the shadow goes up
		corner -= out * (corner - wall).dot(out)
		corner.y = low + 0.03
		shade(on_floor[0], corner, p[2] * e.size * on_floor[2], Vector3.UP, how)
		shade(corner, on_wall[0], p[2] * e.size * on_wall[2], out, how)

func shade(from: Vector3, to: Vector3, wide: float, up: Vector3, how: Color) -> void:
	var along := to - from
	var long := along.length()
	if long < 0.03 or arena.map.get(arena.cell_of((from + to) / 2), " ") == " ":
		return
	along /= long
	var side := along.cross(up).normalized()
	if side == Vector3.ZERO:
		return
	wide = minf(wide, 1.7)
	multimesh.set_instance_transform(shadow, Transform3D(Basis(side * wide, up * 0.012, side.cross(up) * (long + wide * 0.35)), (from + to) / 2))
	multimesh.set_instance_custom_data(shadow, how)
	shadow = (shadow + 1) % SHADES

# --- One held enemy ---

class Held:
	var shock: Node3D
	var arena: Node3D
	var source := Vector3.ZERO # what the current came out of
	var from: Held # the enemy the current jumped over from. Null: from the source
	var who: CharacterBody3D
	var waits := 0.0 # seconds until the current gets there
	var long := LASTS # how many seconds the current holds the enemy, from then on
	var t := 0.0 # since then
	var began := Engine.get_physics_frames()
	var at := Vector3.ZERO # the enemy's chest
	var mine := false # this machine has taken hold of the enemy
	var over := false # the current has had enough of the enemy, and the enemy only smokes
	var dead := false
	var style := 0 # of CRAMPS
	var turns_at := 0.0 # when the current jerks the enemy into the next cramp
	var spasm := 0.0 # 0-1, how hard
	var ends := "" # what becomes of the enemy: kneels, board, reels or flat
	var falls := Vector3.ZERO # a board: which way. Set while the current still holds the enemy: then the enemy was pushed
	var pitch := 0.0
	var speed := 0.0
	var beat := 1.0
	var kick := 0 # which leg dances, and for how long
	var kicks := 0.0
	var hold := [] # how the enemy's joints were, if the enemy was in the middle of something
	var next_arc := 0.0
	var next_crawl := 0.0
	var next_blink := randf_range(0.25, 1.1)
	var blinks := 0 # steps left
	var slot := 0 # which skeleton slot the enemy's bones have
	var knelt := false
	var next_smoke := randf_range(0.8, 1.6)
	var bursts := INF # when one of the enemy's eyes bursts
	var hurts := randf_range(0.7, 1.3) # when the current hurts the enemy
	var shot := -9 # the last step in which the player hit the enemy
	var heavy := false # too much to bend: the brute fights the current standing, until one knee gives way,
	var knee := randf_range(0.7, 1.6) # after so many seconds
	var stone := false # as still as the statue the gargoyle was, with light in all of the cracks

	func _init(by: Node3D, f: Vector3, e: CharacterBody3D, over_from: Held) -> void:
		shock = by
		arena = by.arena
		source = f
		who = e
		from = over_from
		at = shock.chest_of(e)
		heavy = e.slams or e.giant or e.kind == "heap"
		stone = e.kind == "gargoyle" and e.crust > 0
		style = e.tag % CRAMPS.size()
		if e.eyes and e.tag % 3 == 0 and not stone:
			bursts = randf_range(0.9, 3.0)
		e.volts = self

	func is_in() -> bool: # right now
		return waits <= 0 and t < long and not over

	func done() -> bool:
		return over and t > long + SMOKES or Engine.get_physics_frames() - began > (LONGEST + SMOKES) * 60

	func comes_from() -> Vector3:
		return from.at if from and is_instance_valid(from.who) and not from.over else source

	# --- What everybody's machine shows ---

	func goes_on(delta: float) -> void:
		at = shock.chest_of(who)
		if waits > 0:
			waits -= delta
			if waits <= 0:
				strikes_zombie()
			return
		t += delta
		spasm = move_toward(spasm, 0, delta * 3.5)
		if stone and who.crust <= 0: # the stone has burst off, and what's under the stone feels everything
			stone = false
		if who.health <= 0 and not dead: # something else was faster
			over = true
		if not arena.is_ours(who) and not dead: # the other machine says when the current is over
			long = t + 1.0 if who.flags & arena.Coop.SHOCKED else minf(long, t)
		elif outside() and not over:
			from_outside()
		if mine and is_in() and t > hurts:
			hurts = INF
			burns()
			if over or not is_instance_valid(who):
				return
		if is_in() or dead and t < 0.8:
			crackles(delta)
		elif not over and (not mine or who.parts):
			lets_go()
		if blinks > 0:
			blinks -= 1
			if blinks == 0:
				unblinks()
		next_smoke -= delta
		if next_smoke <= 0 and not stone:
			next_smoke = randf_range(0.3, 0.6) if t < long + 1 else 0.7
			arena.only_here(shock.smoke.bind(at + Vector3(randfn(0, 0.15), randf_range(0.0, 0.5) * float(not who.crawling), randfn(0, 0.15)), 5 if t < long else 9, 0.17))

	# The current gets to the enemy.
	func strikes_zombie() -> void:
		shock.strand(comes_from(), at, 9, 0.1, 0.22, 1.0, 0.2)
		spasm = 1.0
		arena.only_here(shock.sparks.bind(at, 10))
		if stone: # the stone cracks
			who.glare(Color("d8ecff"), 1.9)
			arena.play("statue_strain", at)
			arena.only_here(who.grit.bind(14))
			if arena.is_ours(who):
				who.chip(maxi(who.crust_full / 10, 1))
			return
		if who.eyes and not who.giant:
			who.glare(Color("d8ecff"), 1.9)
		if not who.slams and randf() < 0.4:
			arena.play("strangled", at, who.throat * randf_range(1.0, 1.25))
		if who.brood:
			arena.play("arc_pod", at)

	func crackles(delta: float) -> void:
		next_arc -= delta
		next_crawl -= delta
		var near: bool = at.distance_to(arena.player.position) < 15
		if next_arc <= 0 and not dead:
			next_arc = randf_range(0.06, 0.14) * (1.0 if near else 1.6)
			shock.strand(comes_from(), somewhere(), clampi(int(comes_from().distance_to(at) / 0.45), 4, 10), randf_range(0.045, 0.08), 0.16, 1.0, next_arc + 0.03) # the current never lets go of the enemy
		if next_crawl <= 0:
			next_crawl = randf_range(0.04, 0.09) * (1.0 if near else 2.5)
			var a := somewhere()
			if randf() < 0.7:
				shock.strand(a, somewhere(), 4, 0.026, 0.06, 0.8, 0.09, 0.22)
			else: # out through the floor
				var low: float = who.position.y + 0.04 if not who.parts else a.y - 0.4
				var foot: Vector3 = a if who.parts or who.crawling or who.pieces.size() < 11 else who.pieces[[7, 9].pick_random()].mesh.global_position
				shock.strand(foot, Vector3(foot.x + randfn(0, 0.6), low, foot.z + randfn(0, 0.6)), 4, 0.03, 0.08, 0.8, 0.1)
		if randf() < 0.05:
			arena.only_here(shock.sparks.bind(somewhere(), 5))
		if who.parts:
			if t < long or dead:
				dances()
			return
		if stone and Engine.get_physics_frames() % 4 == 0:
			for s: MeshInstance3D in who.seams:
				s.visible = randf() < 0.65
			if randf() < 0.25:
				arena.play("arc_grit", at, randf_range(0.74, 1.26))
				arena.only_here(who.grit.bind(3))
		if stone or who.pieces.size() < 11 or who.giant:
			return
		if who.skin and who.cold <= 0 and blinks <= 0:
			if who.reddens:
				who.reddens.kill()
			who.skin.emission = Color("ccdbe0") # any bluer and the enemy turns to ice (paint.gd)
			who.skin.emission_energy_multiplier = 0.05 * randf() + 0.16 * spasm * spasm # any more and the enemy looks flat
		if who.eyes and Engine.get_physics_frames() % 3 == 0:
			for eye: MeshInstance3D in who.eyes:
				eye.scale = Vector3.ONE * randf_range(1.5, 2.3)
		if t > bursts:
			bursts = INF
			pops_an_eye()
		if who.brood:
			who.brood.scale = Vector3.ONE * (1.1 + 0.25 * randf())
		if who.kind == "spitter" and randf() < 0.12: # the acid boils
			arena.only_here(boils)
		next_blink -= delta
		if next_blink <= 0 and near and shock.blinking.size() < SKELETONS and not dead:
			next_blink = randf_range(0.45, 1.3)
			blinks = BLINK
			slot = 0 if shock.blinking.all(func(h: Held) -> bool: return h.slot > 0) else 1
			shock.bare(self, slot)
			shock.blinking.append(self)
			who.skin.set_shader_parameter("albedo_color", Color(0.02, 0.03, 0.07))
			who.skin.emission_energy_multiplier = 0.03

	func unblinks() -> void:
		shock.blinking.erase(self)
		if is_instance_valid(who) and who.skin:
			who.skin.albedo_color = who.skin.albedo_color # as the skin was

	func boils() -> void:
		var acid = arena.burst(who.mouth(), arena.Enemy.Orb.ACID, 9, 0.045)
		acid.direction = Vector3.UP
		acid.spread = 60
		acid.fastest = 2.6
		acid.shine = 0.6

	func pops_an_eye() -> void:
		var seen: Array = who.eyes.filter(func(e: MeshInstance3D) -> bool: return e.visible)
		if seen.is_empty() or who.pieces[1].has("gone"):
			return
		var eye: MeshInstance3D = seen.pick_random()
		var here := eye.global_position
		eye.hide()
		arena.only_here(func() -> void:
			shock.sparks(here, 16, 0.035, 4.5)
			arena.spray(here, -who.global_basis.z + Vector3.UP * 0.3, 0.5))
		arena.play("arc_eye", here)

	# Any place on the enemy.
	func somewhere() -> Vector3:
		if who.parts:
			return who.parts.pick_random().global_position
		if who.pieces.size() < 11:
			return at + Vector3(randfn(0, 0.15), randfn(0, 0.12), randfn(0, 0.15))
		var piece: Dictionary = who.pieces[randi() % 11]
		if piece.has("gone"):
			return at
		return piece.mesh.global_position

	# Nothing holds the enemy up, and the current still goes through the enemy.
	func dances() -> void:
		if not mine and not dead and not arena.is_ours(who):
			return
		if who.goals or who.toss_time > 0 or who.held > 0:
			return
		who.resting = minf(who.resting, 0.1)
		if Engine.get_physics_frames() % 3 == who.shift % 3:
			shock.jerk(who, (1.7 + 2.0 * spasm) * (1.0 if not dead else 1 - t / 0.8))

	# --- What the player does to the enemy meanwhile ---

	# The enemy is full of current, so the current comes out where the player hits the enemy, and every enemy close by feels the current.
	func hit() -> void:
		var step := Engine.get_physics_frames()
		if not is_in() or step - shot < 4 or stone:
			return
		shot = step
		spasm = 1.0
		var many := 0
		for h: Held in shock.held.values():
			if h != self and h.is_in() and many < 2 and h.at.distance_to(at) < 5:
				many += 1
				h.spasm = 1.0
				shock.strand(at, h.at, 7, 0.07, 0.2, 1.0, 0.13)
		shock.strand(at, Vector3(at.x + randfn(0, 1), who.position.y + 0.05, at.z + randfn(0, 1)), 6, 0.06, 0.15, 1.0, 0.13)
		arena.bits.flare(at, LIGHT, 1.5, 2.0, 0.15)
		arena.only_here(func() -> void:
			shock.sparks(at, 24, 0.05, 9.0)
			shock.sparks(at, 10, 0.045, 6.0, EMBER))
		arena.play("arc_wound", at, randf_range(0.95, 1.18))

	# The enemy dies in the current, and the whole charge goes at once.
	func goes_off() -> void:
		if not is_in() or dead:
			return
		dead = true
		over = true
		lets_go()
		t = 0.0
		long = 0.0
		if not who.kick and not who.shattered and who.rising <= 0:
			who.kick = who.away() * Vector3(3.2, 0, 3.2) + Vector3.UP * randf_range(3.5, 5.5)
		for k in 5:
			var out := Vector3(randfn(0, 1), randf_range(-0.8, 0.9), randfn(0, 1)).normalized()
			var hit: Dictionary = arena.ray(at, at + out * 3.5, Arena.WORLD)
			shock.strand(at, hit.position if hit else at + out * randf_range(1.2, 2.6), 7, 0.08, 0.2, 1.0, randf_range(0.12, 0.3))
		arena.bits.flare(at, LIGHT, 3.0, 3.5, 0.35)
		arena.only_here(func() -> void:
			shock.sparks(at, 46, 0.06, 12.0)
			shock.sparks(at, 34, 0.05, 8.0, EMBER)
			shock.smoke(at, 9, 0.3))
		arena.play("body_fuse", at, randf_range(0.87, 1.11))
		chars(0.7)

	func chars(much: float) -> void:
		if who.skin and not stone:
			who.skin.albedo_color = who.skin.albedo_color.lerp(Color("332c2a"), much)

	# --- Holding the enemy up, on the machine the enemy belongs to ---

	# Enemies with a special step, which doesn't ask for the step here.
	func outside() -> bool:
		return who.kind in ["crow", "leech"] or who.giant or who.kind == "gargoyle" and who.mood != "ground" and not who.parts

	func from_outside() -> void:
		if t >= long:
			lets_go()
			return
		if not mine:
			takes_hold()
		if who.kind == "crow": # the crow flops about on the floor
			who.since = minf(who.since, 0.4)
		elif who.kind == "leech": # the parasite lies upside down, with all legs in the air
			if not who.flying:
				who.dazed = maxf(who.dazed, 0.35)
				who.winding = 0
		elif who.kind == "gargoyle": # on the wall, or still kneeling
			who.since = minf(who.since, 0.3)
		else:
			shudders()
			if who.kind == "heap": # the heap's arms let go of the player, and the heap neither runs nor strikes
				if who.act == "holds":
					who.lets_go(true)
				elif who.act in ["paws", "gallops", "rears", "strikes", "gathers"]:
					who.begin("recovers")
				who.pace = minf(who.pace, 0.12)
				who.attack = maxf(who.attack, 0.7)

	# Instead of the enemy's own step. Returns whether the enemy does nothing else.
	func step(delta: float) -> bool:
		if over or waits > 0 or outside():
			return false
		if Engine.get_physics_frames() - began > LONGEST * 60 or who.swallows > 0:
			lets_go()
			return false
		if not mine:
			takes_hold()
		if over or who.health <= 0 or who.volts != self:
			return false
		if who.parts: # a limp body needs no more than this
			return true
		beat = -beat
		who.attack = maxf(who.attack, 0.7)
		who.pinned = 0
		if who.frozen > 0 or who.upset or who.toppling > 0 or heavy and who.teeter > 0:
			if t >= long:
				lets_go()
			return false
		if who.has_method("floats") and who.floats():
			hangs(delta)
			return true
		if arena.lean.far > 0 and arena.lean.carries(who, delta):
			return true
		who.velocity = Vector3(0, who.velocity.y - 18 * delta, 0)
		who.tighten(delta)
		who.flinch = 0
		who.jolt = Vector3.ZERO
		if who.clutch: # in your fist
			if t >= long:
				lets_go()
				return false
			who.clutch.step(delta)
			if who.volts == self and not who.parts:
				rattles(0.12, false)
			return true
		if who.rising > 0 or who.stake or who.getting_up > 0:
			if t >= long:
				lets_go()
				return false
			if not stone:
				rattles(0.14, true)
			return true
		who.move_and_slide()
		if (stone or heavy) and not who.crawling:
			if t >= long:
				lets_go()
				return false
			if heavy:
				strains(delta)
			else:
				who.stay = maxf(who.stay, 0.8) # the floater can't fly off either
			return true
		if t < long and falls == Vector3.ZERO:
			runs_into_you()
		if falls != Vector3.ZERO:
			topples(delta)
		elif t >= long:
			gives_out(delta)
		elif who.crawling:
			writhes()
		else:
			stands()
		return true

	func takes_hold() -> void:
		mine = true
		who.strike = 9.0
		who.kept = 0
		who.reeling = 0
		who.trip = 0
		who.harks = 0
		who.lost = 0
		if who.casting >= 0:
			who.spoil()
		if who.gear:
			who.gear.spoil()
		if who.kind == "crow":
			who.launch(who.random_direction(), 2.0)
		elif who.upset is Brink:
			who.upset.hit()
		elif who.vaults and who.rising > 0: # the enemy's hands let go of the edge
			who.unpaid = true
			who.loses_hold(Vector3.ZERO)
		elif who.kind == "gargoyle" and who.mood != "ground" and (not stone or who.mood in ["fly", "dive"]): # like a stone
			who.launch(who.random_direction(), 20)

	# What the current does to the enemy, once. An enemy that dies of the current was nearly dead, but no player gets money.
	func burns() -> void:
		var much := maxi(int(who.max_health * HURTS), 1)
		if who.health > much or who.giant:
			if not who.giant:
				who.health -= much
			return
		who.points = 0
		who.spared = 0
		who.doomed = true
		who.hurt(maxi(who.health, 1))

	func shudders() -> void:
		who.slow = maxf(who.slow, 0.3)
		if who.giant or who.parts:
			return
		who.trunk.speed += Vector3(randfn(0, 1.3), randfn(0, 1), randfn(0, 0.8)) * (0.8 + 1.5 * spasm) # any more and the enemy rolls about like a drunk
		who.jolt = Vector3(randfn(0, 0.1), randfn(0, 0.14), randfn(0, 0.1))
		if "swings" in who:
			for arm in who.swings:
				arm.speed += Vector3(randfn(0, 1), 0, randfn(0, 1)) * (2 + 4 * spasm)

	# 300 kilos. The brute stands there and fights the current with full strength, until one knee gives way.
	func strains(delta: float) -> void:
		who.going = Vector3.ZERO
		who.turning = 0
		who.reeling = 0
		who.guard = minf(who.guard, 0)
		var was: float = who.kneeling
		who.kneeling = move_toward(who.kneeling, float(t > knee), delta * 5)
		if was < 0.9 and who.kneeling >= 0.9:
			arena.play("locked_knee", who.position)
			who.puff(who.position, 1.4)
			who.sag.speed.y -= 1.5
			spasm = 1.0
		if t > turns_at:
			turns_at = t + randf_range(0.5, 1.2)
			spasm = 1.0
			arena.play("locked_jaw", at, who.throat * 1.44)
		shudders()
		who.stride += delta * 0.5
		who.walk()
		var u := smoothstep(0, 0.3, t)
		var hard := 0.55 + 0.45 * sin(t * 7.1 + who.shift) + 0.9 * spasm
		var shakes := beat * (0.03 + 0.05 * hard)
		who.turn(1, 0.85 + randfn(0, 0.12) * hard, randfn(0, 0.12) * hard, who.tilt * 0.6 + shakes, 0.75 * u)
		for k in 2:
			var side := k * 2 - 1.0
			if who.kneeling > 0.3 and k == 0: # the left arm props the brute up
				continue
			var up: float = 0.5 + 0.35 * (who.tag >> k & 1) if who.kneeling < 0.3 else 1.1 # both fists come up, or the fist that is left
			who.turn(3 + k * 2, up + randfn(0, 0.09) * hard + shakes, 0, side * (0.75 + randfn(0, 0.07) * hard), 0.6 * u)
			who.turn(8 + k * 2, 1.7 + randfn(0, 0.12) * hard, 0, 0, 0.6 * u)

	# In the middle of something, with every joint where the joint was, only that all joints tremble.
	func rattles(much: float, stays: bool) -> void:
		if who.pieces.size() < 11:
			return
		if hold.is_empty() and stays:
			hold = range(who.own).map(func(i: int) -> Quaternion: return who.pieces[i].node.quaternion)
		for i in who.own:
			var node: Node3D = who.pieces[i].node
			node.quaternion = (hold[i] if stays else node.quaternion) * Quaternion.from_euler(Vector3(randfn(0, much), randfn(0, much * 0.6), randfn(0, much)) * (1 + spasm))

	# Up on tiptoe, bent back like a bow, and every muscle as hard as a muscle goes.
	func stands() -> void:
		var body: Node3D = who.body
		if t > turns_at: # and then into another one, all at once
			turns_at = t + randf_range(0.6, 1.7)
			style = (style + 1 + randi() % (CRAMPS.size() - 1)) % CRAMPS.size() if turns_at > 1.8 else style
			spasm = 1.0
			kick = randi() % 2
			kicks = randf_range(0.12, 0.3) * float(randf() < 0.5)
			if who.is_on_floor():
				who.velocity.y = randf_range(0.6, 1.7)
		kicks -= 1 / 60.0
		var q: Array = CRAMPS[style]
		var hard := 0.55 + 0.45 * sin(t * 8.3 + who.shift) + 0.9 * spasm # the cramp comes in waves
		var shakes := beat * (0.035 + 0.06 * hard)
		var fast := 0.62
		body.rotation = Vector3(0.05 + shakes * 0.35, 0, randfn(0, 0.018) * hard)
		var lowest := 0.0
		for k in 2:
			var side := k * 2 - 1.0
			var hip: float = 0.32 + 0.05 * (who.tag >> k & 3) + shakes * (1.0 if k else -1.0)
			var shin: float = 0.3 + 0.04 * (who.tag >> (k + 2) & 3) + randfn(0, 0.03) * hard # how far the shin leans back, so the heels come off the floor
			if kicks > 0 and k == kick:
				hip += 0.55
				shin += 0.5
			who.turn(2 + k * 2, hip, 0, side * (0.1 + 0.09 * (who.tag >> k & 1)), fast)
			who.turn(7 + k * 2, -(hip + shin), 0, 0, fast)
			lowest = maxf(lowest, cos(hip) * who.THIGH + cos(shin) * who.SHIN + sin(shin) * 0.16 + 0.045)
		var pelvis: Node3D = who.pieces[who.HIPS].node
		pelvis.position = pelvis.position.lerp(Vector3(shakes * 0.12, lowest, -0.05), 0.6)
		who.turn(who.HIPS, 0.02 + shakes * 0.4, shakes * 0.6, 0, fast)
		who.turn(0, q[0] + shakes, randfn(0, 0.05) * hard, shakes * 0.7 + 0.12 * signf(who.tilt), fast)
		who.turn(1, q[1] + randfn(0, 0.13) * hard, randfn(0, 0.13) * hard + 0.2 * who.tilt, who.tilt * 0.7 + randfn(0, 0.08) * hard, 0.7)
		for k in 2:
			var side := k * 2 - 1.0
			var arm: Array = q[2 + k]
			who.turn(3 + k * 2, arm[0] + randfn(0, 0.09) * hard + shakes, randfn(0, 0.05) * hard, side * (arm[1] + randfn(0, 0.07) * hard), fast)
			who.turn(8 + k * 2, maxf(arm[2] + randfn(0, 0.1) * hard + shakes, 0), 0, 0, fast)

	# Belly down, chest and head up off the floor, hammering on the floor.
	func writhes() -> void:
		if t > turns_at:
			turns_at = t + randf_range(0.5, 1.3)
			spasm = 1.0
			if who.is_on_floor():
				who.velocity.y = randf_range(0.5, 1.3)
		var hard := 0.55 + 0.45 * sin(t * 8.3 + who.shift) + 0.9 * spasm
		var shakes := beat * (0.05 + 0.07 * hard)
		var pelvis: Node3D = who.pieces[who.HIPS].node
		pelvis.position = pelvis.position.lerp(Vector3(shakes * 0.2, 0.17, 0.4), 0.5)
		who.turn(who.HIPS, -1.42 + shakes * 0.5, shakes, 0, 0.55)
		who.turn(0, 0.75 + shakes, randfn(0, 0.07) * hard, shakes, 0.55)
		who.turn(1, 1.15 + randfn(0, 0.13) * hard, randfn(0, 0.15) * hard, who.tilt * 0.6, 0.65)
		for k in 2:
			var side := k * 2 - 1.0
			var up := maxf(sin(t * 31 + k * 2.4), 0) * 0.3
			who.reach(3 + k * 2, Vector3(side * 0.42, 0.04 + up, -0.5), Vector3(side, 0.8, 0.4), 0.55)
			who.turn(2 + k * 2, -0.1 + shakes * (k * 2 - 1), 0, side * 0.2, 0.5)
			who.turn(7 + k * 2, -0.35 + shakes, 0, 0, 0.5)

	# A floater: the floater can't get away either, and hangs there with everything sticking out.
	func hangs(delta: float) -> void:
		who.velocity = who.velocity.lerp(Vector3(randfn(0, 0.5), randfn(0, 0.4), randfn(0, 0.5)), 0.4)
		who.drift = Vector3.ZERO
		who.stride += delta * 3
		who.move_and_slide()
		who.swell()
		who.hang()
		if not who.parts and who.volts == self:
			rattles(0.13, false)
			for k in 2:
				who.turn(3 + k * 2, 0.4, 0, (k * 2 - 1) * 1.5, 0.35)
				who.turn(8 + k * 2, 0.1, 0, 0, 0.35)
		if t >= long:
			lets_go()

	# The enemy is as stiff as a board, so anybody that pushes the enemy, or walks into the enemy, knocks the enemy over. Returns whether the enemy was knocked over.
	func pushed(way: Vector3) -> bool:
		if not mine or not is_in() or heavy or stone or who.crawling or who.parts or who.rising > 0 or who.frozen > 0 or who.stake or who.clutch or who.upset or who.toppling > 0 or who.getting_up > 0 or outside() \
				or who.has_method("floats") and who.floats():
			return false
		if falls == Vector3.ZERO:
			falls = (way * FLAT).normalized()
			speed = 2.4
			arena.play("arc_shove", at)
		return true

	func runs_into_you() -> void:
		var me: CharacterBody3D = arena.player
		var off: Vector3 = (who.position - me.position) * FLAT
		if off.length() < 1.0 and absf(who.position.y - me.position.y) < 1.2 and me.velocity.length() > 2 and me.velocity.dot(off) > 0 and not me.down:
			var side := me.velocity.normalized().cross(Vector3.UP)
			pushed(off.normalized() + side * signf(side.dot(off)) * 1.2) # out of your way

	# --- The current lets go of the enemy ---

	func gives_out(_delta: float) -> void:
		if ends == "":
			choose()
		var u := t - long
		match ends:
			"reels":
				lets_go()
				who.lose_track(REELS)
				who.stumble_on()
				who.slow = REELS
			"kneels": kneels(u / KNEELS)
			"flat": lies(u / 0.9)

	func choose() -> void:
		who.usual_eyes()
		quiets()
		chars(randf_range(0.2, 0.55))
		arena.only_here(arena.splat.bind(who.position + Vector3.UP * 0.02, Vector3.UP, randf_range(0.35, 0.7), Arena.SOOT, 1)) # where the current went into the floor
		if who.crawling:
			ends = "flat"
			return
		ends = ["kneels", "board", "reels"][hash(who.tag) % 3]
		if ends == "board":
			var to: float = [-1.0, 1.0].pick_random()
			speed = 0.7
			for tries in 2:
				var chest := who.position + Vector3.UP * 0.9
				if arena.ray(chest, chest + who.basis.z * to * 1.9 * who.size, Arena.WORLD).is_empty() and arena.is_roof(who.position + who.basis.z * to * 1.2):
					falls = who.basis.z * to
					return
				to = -to
			ends = "kneels"

	func kneels(u: float) -> void:
		var down := smoothstep(0, 0.2, u) * (1 - smoothstep(0.66, 1.0, u))
		var bend := 1.62 * down
		var pelvis: Node3D = who.pieces[who.HIPS].node
		if u >= 0.2 and not knelt:
			knelt = true
			arena.play("stiff_knees", who.position)
		who.body.rotation = who.body.rotation.lerp(Vector3.ZERO, 0.2)
		pelvis.position = pelvis.position.lerp(Vector3(0, 0.05 + who.THIGH + who.SHIN * maxf(cos(bend), 0.12), 0), 0.45)
		var shiver := randfn(0, 0.05) * (1 - u)
		who.turn(who.HIPS, -0.2 * down, 0, 0.04, 0.4)
		who.turn(0, -0.55 * down + shiver, 0, shiver, 0.25)
		who.turn(1, -0.65 * down + 0.5 * smoothstep(0.55, 0.9, u) + shiver * 2, shiver, who.tilt, 0.2)
		for k in 2:
			var side := k * 2 - 1.0
			who.turn(2 + k * 2, 0.15 * down, 0, side * 0.12, 0.4)
			who.turn(7 + k * 2, -bend, 0, 0, 0.5)
			if down > 0.5 and k == who.shift % 2: # the arm props the body up
				who.reach(3 + k * 2, Vector3(side * 0.24, 0.04, -0.42), Vector3(side, 0.2, 0.6), 0.3)
			else:
				who.turn(3 + k * 2, 0.35 * down, 0, side * 0.1, 0.2)
				who.turn(8 + k * 2, 0.25, 0, 0, 0.2)
		if u >= 1:
			lets_go()

	func lies(u: float) -> void:
		var pelvis: Node3D = who.pieces[who.HIPS].node
		pelvis.position = pelvis.position.lerp(Vector3(0, 0.15, 0.4), 0.3)
		who.turn(who.HIPS, -1.45, 0, 0, 0.3)
		who.turn(0, -0.08, 0, 0, 0.3)
		who.turn(1, -0.1 + 0.9 * smoothstep(0.6, 1.0, u), randfn(0, 0.05), who.tilt, 0.25)
		for k in 2:
			who.reach(3 + k * 2, Vector3((k * 2 - 1) * 0.5, 0.03, -0.45), Vector3(k * 2 - 1, 0.7, 0.4), 0.25)
		if u >= 1:
			lets_go()

	# Still as stiff as before, all the way down.
	func topples(delta: float) -> void:
		speed += TOPPLES * maxf(sin(pitch), 0.12) * delta
		pitch += speed * delta
		var way := who.basis.inverse() * falls
		who.body.basis = Basis(Vector3.UP.cross(way).normalized(), pitch) * Basis.from_scale(Vector3.ONE * who.size)
		var q: Array = CRAMPS[style]
		var pelvis: Node3D = who.pieces[who.HIPS].node
		pelvis.position = pelvis.position.lerp(Vector3(0, 0.05 + who.THIGH + who.SHIN, 0), 0.4)
		who.turn(who.HIPS, 0, 0, 0, 0.4)
		who.turn(0, 0.08, 0, 0, 0.3)
		who.turn(1, 0.3 * way.z, 0, who.tilt * 0.5, 0.3)
		for k in 2:
			who.turn(2 + k * 2, 0, 0, (k * 2 - 1) * 0.05, 0.4)
			who.turn(7 + k * 2, 0, 0, 0, 0.4)
			who.turn(3 + k * 2, q[2 + k][0], 0, (k * 2 - 1) * q[2 + k][1], 0.3) # and the arms stay as the arms were in the cramp
			who.turn(8 + k * 2, q[2 + k][2], 0, 0, 0.3)
		if pitch < 1.35 or not Brink.turn_of_mine():
			return
		var to := falls
		who.velocity = to * 0.6
		who.limp()
		who.thrown = who.health > 0
		who.resting = 0
		for b: RigidBody3D in who.parts:
			b.linear_velocity = Vector3.DOWN * speed * (b.position.y - who.position.y + 0.4) * 0.6 + to * 0.4
		if who.parts:
			who.speed_before = who.parts[0].linear_velocity
		arena.play("board_fall", who.position)

	# The enemy as before, but for what the current did.
	func quiets() -> void:
		if blinks > 0:
			blinks = 0
			unblinks()
		if who.skin and who.cold <= 0 and not stone and who.frozen <= 0:
			who.tint()
		for eye: MeshInstance3D in who.eyes:
			eye.scale = Vector3.ONE
		if who.kind == "gargoyle": # only the cracks that the gargoyle really has (chip)
			for i: int in who.seams.size():
				who.seams[i].visible = who.crust > 0 and i < ceili((1 - float(who.crust) / who.crust_full) * who.seams.size())

	# The enemy is a body in the air now, or on the floor (limp in enemy.gd).
	func went_limp() -> void:
		falls = Vector3.ZERO
		who.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * who.size), Vector3.ZERO)
		if t >= long and not dead:
			lets_go()

	# Another machine moves the enemy from now on, so this machine only shows the current.
	func given_up() -> void:
		if mine and who.pieces.size() >= 11 and not who.giant and not heavy:
			who.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * who.size), Vector3.ZERO)
		mine = false
		hold.clear()

	func lets_go() -> void:
		if not over:
			over = true
			t = maxf(t, long) if not dead else t
			long = minf(long, t)
		if not is_instance_valid(who):
			shock.blinking.erase(self)
			return
		quiets()
		if who.volts != self:
			return
		who.volts = null
		if who.eyes and who.health > 0:
			who.usual_eyes()
		if mine and heavy and not who.giant and not who.parts and who.kneeling > 0:
			who.winded = 1.5 # and gets up again, slowly (temper in brute.gd)
		if mine and who.pieces.size() >= 11 and not who.parts and not who.upset and not who.giant and not heavy:
			who.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * who.size), Vector3.ZERO)
			who.spots.fill(Vector3.INF)
			who.think = 0
			who.unseen = 0
