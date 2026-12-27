extends RefCounted
# Zombies that fight zombies. One that the player has raised with the necromancer's staff is a friendly zombie: it goes for the nearest enemy,
# tears at it as it would have torn at the player, and comes along between fights. An enemy that meets one fights that instead of the player.
# Both have one of these as `feud` in enemy.gd, and `step` runs instead of their own way of hunting.
# A friendly zombie isn't in the group "enemies", isn't counted in `alive` and is on no layer, so nothing that asks for enemies finds it, no
# shot meets it, and no floor waits for it. It's in the group "allies". It lasts until it's torn apart or its floor is over.

const Arena := preload("res://game/arena.gd")
const Revival := preload("res://game/revival.gd")
const Enemy := preload("res://game/enemy.gd")
const COLOR := Revival.COLOR
const FLAT := Vector3(1, 0, 1)
const MANY := 3
const SEES := 20.0 # metres from the player: no enemy further away than that is worth going for
const NOTICES := 3.2 # so near an enemy turns on a friendly zombie
const LOSES := 5.0 # and so far away it goes back to the player
const LIFE := 420.0 # what one of them can take
const HURTS := 60.0 # a blow of theirs, times toughness
const TAKES := 34.0 # and what a blow costs them
const EVERY := 1.05 # seconds between two blows
const FAST := 4.2 # metres a second. They have to get there before the enemy gets to you
const KEEPS := 3.4 # metres from the player, between fights
const LEAVES := 1.6 # seconds they look at you when it's over

var e: Enemy
var foe: Variant = null
var friend := false
var life := LIFE
var think := 0.0
var bye := -1.0
var wave := 0
var place := 0.0 # where round the player it walks
var lamp: OmniLight3D

func _init(who: Enemy, against: Variant, on_your_side := false) -> void:
	e = who
	foe = against
	friend = on_your_side
	wave = e.arena.wave

# --- Raising them ---

# Three of them, whatever lies about: bodies near there first, and the rest dig themselves out.
static func raises(arena: Node3D, from: Callable) -> Node3D:
	var r := Raising.new()
	r.arena = arena
	r.from = from
	arena.game.add_child(r)
	return r

class Raising extends Node3D:
	const TAKES := 2.1
	const FAR := 17.0
	const BITS := 46 # blocks in each thread
	var arena: Node3D
	var from: Callable # where the staff's light is
	var bodies := {} # body: revival
	var diggers := []
	var t := 0.0
	var threads := MultiMeshInstance3D.new()
	func _ready() -> void:
		var me: Vector3 = arena.player.position
		var all: Array = arena.get_tree().get_nodes_in_group("bodies").filter(func(b: Node3D) -> bool: return b.can_rise() and b.parts[0].position.distance_to(me) < FAR and absf(b.parts[0].position.y - me.y) < 3)
		all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.parts[0].position.distance_to(me) < b.parts[0].position.distance_to(me))
		for b: Node3D in all.slice(0, MANY):
			bodies[b] = Revival.new(b)
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = BoxMesh.new()
		m.instance_count = MANY * BITS
		threads.multimesh = m
		threads.material_override = Arena.glow(COLOR, 3)
		threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		threads.top_level = true
		add_child(threads)
		var spots := spots_near(MANY - bodies.size())
		for at: Vector3 in spots:
			var one: Enemy = arena.make_enemy(["walker", "walker", "runner"].pick_random())
			one.position = at
			arena.game.add_child(one)
			arena.alive += 1
			one.position = at + Vector3.DOWN * Enemy.DEPTH * one.size
			one.ground = at.y
			one.haste = 1.3
			arena.Feud.befriend(one)
			diggers.append([one, at])
	# Open floor around you, not right under your feet.
	func spots_near(many: int) -> Array:
		var me: Vector3 = arena.player.position
		var all := []
		for c: Vector2i in arena.map:
			if arena.map[c] == ".":
				var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * arena.floor_y(maxi(arena.wave, 1))
				var far := (at - me).length()
				if far > 2.6 and far < 9 and absf(at.y - me.y) < 2 and arena.ray(me + Vector3.UP, at + Vector3.UP, Arena.WORLD).is_empty():
					all.append(at)
		all.shuffle()
		var out := []
		for at: Vector3 in all:
			if out.size() < many and out.all(func(o: Vector3) -> bool: return o.distance_to(at) > 1.8):
				out.append(at)
		while out.size() < many:
			out.append(me + arena.player.basis.x * (out.size() - 1.0))
		return out
	func _process(delta: float) -> void:
		t += delta / TAKES
		var tip: Vector3 = from.call()
		var n := 0
		for b: Variant in bodies:
			if is_instance_valid(b) and b.can_rise():
				arena.by_itself(bodies[b].step.bind(minf(t, 1), delta))
				thread(n, tip, bodies[b].base + Vector3.UP * (0.4 + t))
			n += 1
		for d: Array in diggers:
			thread(n, tip, d[1] + Vector3.UP * 0.2)
			n += 1
		if t < 1:
			return
		for b: Variant in bodies:
			if is_instance_valid(b) and b.can_rise():
				arena.by_itself(bodies[b].finish)
				arena.Feud.befriend(b)
			else:
				bodies[b].drop()
		queue_free()
	func _exit_tree() -> void:
		for b: Variant in bodies if t < 1 else {}:
			bodies[b].drop()
	# From block to block, never the same way twice, thicker the longer it goes on.
	func thread(n: int, a: Vector3, b: Vector3) -> void:
		var side := (b - a).cross(Vector3.UP).normalized()
		for k in BITS:
			var u := (k + 0.5) / BITS
			var bend := sin(u * PI)
			var at := a.lerp(b, u) + Vector3.UP * bend * 0.9 + (side * sin(u * 9.0 + t * 7.0 + n * 2.0) * 0.16 + Vector3.UP * sin(u * 13.0 - t * 9.0) * 0.1 + Vector3(randfn(0, 0.02), randfn(0, 0.02), randfn(0, 0.02))) * bend
			var on := smoothstep(u, u + 0.12, t * 3.0)
			threads.multimesh.set_instance_transform(n * BITS + k, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * randf_range(0.012, 0.03) * on), at))

# From now on it's yours.
static func befriend(who: Enemy) -> void:
	var arena: Node3D = who.arena
	arena.uncount(who)
	who.remove_from_group("enemies")
	who.add_to_group("allies")
	who.raised = true # nobody raises it again
	who.collision_layer = 0
	who.collision_mask = Arena.SOLID | Arena.FENCE
	who.points = 0
	who.max_health = 100
	who.health = 100
	who.feud = new(who, null, true)
	who.feud.place = who.get_tree().get_node_count_in_group("allies") * TAU / MANY
	who.feud.marks()

# What tells it from an enemy at a glance: green light in its eyes and on everything around it, and green stitches that hold it together.
func marks() -> void:
	lamp = OmniLight3D.new()
	lamp.light_color = COLOR
	lamp.light_energy = 1.1
	lamp.omni_range = 3.6
	lamp.position = Vector3.UP * 1.3
	e.add_child(lamp)
	e.skin.emission = COLOR
	e.skin.emission_energy_multiplier = 0.1
	for piece in e.pieces:
		if not piece.has("on") or piece.has("gone") or not is_instance_valid(piece.get("mesh")) or piece.mesh.has_meta("stitched"):
			continue
		piece.mesh.set_meta("stitched", true)
		var width: float = minf(piece.size.x, piece.size.z) * 0.5 + 0.014
		for k in 6:
			var a := k * TAU / 6
			var stitch := Arena.mesh_box(Vector3(0.026, 0.13, 0.026), Arena.glow(COLOR, 2.5), piece.hinge * 0.92 + Vector3(cos(a), 0, sin(a)) * width)
			stitch.rotation = Vector3(0, -a, 0.5 if k % 2 else -0.5)
			stitch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.mesh.add_child(stitch)
	stares()

func stares() -> void:
	for eye in e.eyes:
		if is_instance_valid(eye):
			eye.material_override = Arena.glow(COLOR, 6)
			eye.scale = Vector3.ONE * 1.9

# --- Every step ---

# Returns whether it's busy with this.
func step(delta: float) -> bool:
	var arena := e.arena
	if not friend:
		if not is_instance_valid(foe) or not foe.feud or foe.feud.bye >= 0 or not foe.parts.is_empty() or e.position.distance_to(foe.position) > LOSES or e.final or e.called != Vector3.INF:
			e.feud = null
			return false
		goes(foe.position, true, delta)
		return true
	if e.rising > 0:
		e.climb(delta)
		return true
	if e.doomed or life <= 0:
		falls()
		return true
	if bye < 0 and (arena.next or arena.collapse or arena.wave != wave or arena.over or arena.city.kaboom.sweeping()):
		bye = LEAVES * randf_range(0.7, 1.4)
	if bye >= 0:
		bye -= delta
		goes(arena.player.position, false, delta, 0.0)
		if bye <= 0:
			falls()
		return true
	think -= delta
	if think <= 0:
		think = 0.3
		stares()
		picks()
	if is_instance_valid(foe) and foe.health > 0:
		goes(foe.position, true, delta)
	else:
		var me: Vector3 = arena.player.position
		var beside := me + Vector3(sin(place), 0, cos(place)) * KEEPS * 0.8
		goes(beside if arena.is_roof(beside) else me, false, delta, 1.0 if e.position.distance_to(me) > KEEPS else 0.0)
	return true

# The nearest enemy to it, but the ones that are at the player's throat first.
func picks() -> void:
	var arena := e.arena
	var best: Variant = null
	var least := INF
	for o: Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if o.health <= 0 or o.rising > 0 or o.lurks or o.below > 0 or o.clutch or arena.player.holds.keeps(o) or absf(o.position.y - e.position.y) > 2.5 or o.kind in ["crow", "leech"] and o.position.y > e.position.y + 1:
			continue
		var from_you := o.position.distance_to(arena.player.position)
		if from_you > SEES:
			continue
		var far := o.position.distance_to(e.position) + from_you * 0.5
		for other in arena.get_tree().get_nodes_in_group("allies"): # not all three on one
			far += 3.0 * float(other != e and other.feud and other.feud.foe == o)
		if far < least:
			least = far
			best = o
	foe = best
	e.route = arena.path(e.position, best.position if best else arena.player.position, false)
	for o: Enemy in arena.near(e.position, NOTICES):
		angers(o)

func angers(o: Enemy) -> void:
	if not o.feud and o.health > 0 and o.rising <= 0 and not o.boss and not o.giant and not o.final and o.kind not in ["crow", "leech", "floater", "heap", "gargoyle"] and o.casting < 0:
		o.feud = new(o, e)

# Towards there, and at whoever is there, tooth and nail.
func goes(there: Vector3, hits: bool, delta: float, keen := 1.0) -> void:
	var to := (there - e.position) * FLAT
	var far := to.length()
	var reach := e.reach_out()
	var dir := Vector3.ZERO
	if far > (reach * 0.65 if hits else 0.8) and keen > 0:
		dir = to
		if friend and e.route.size() > 2:
			dir = (e.arena.cell_center(e.route[1].x, e.route[1].y) - e.position) * FLAT
			if dir.length() < 0.6:
				e.route.remove_at(0)
	e.sees = true
	e.face(dir if dir and far > reach else to, delta)
	e.gaze = clampf(angle_difference(e.rotation.y, atan2(-to.x, -to.z)), -1.2, 1.2)
	var pace := maxf(e.speed, FAST) if friend else e.speed
	pace *= (0.45 if e.crawling else 1.0) * (0.4 if e.slow > 0 else 1.0) * clampf(far / 2.0, 0.5, 1)
	e.drive(dir.normalized() * pace * keen, delta)
	e.shamble(Vector2(e.velocity.x, e.velocity.z).length() * delta)
	if not hits:
		return
	e.attack -= delta
	if far < reach and e.attack <= 0 and e.strike > e.wind_up + Enemy.STRIKE:
		e.attack = EVERY if friend else 1.3
		e.strike = 0.0
		e.blow = randi() % 3
		e.arena.play("friend_voice" if friend else "snarl", e.mouth(), e.throat)
	if e.strike < e.wind_up + Enemy.STRIKE:
		var landing := e.strike < e.wind_up + 0.06
		e.strike += delta
		if landing and e.strike >= e.wind_up + 0.06 and is_instance_valid(foe) and far < reach * 1.3 and absf(foe.position.y - e.position.y) < 2:
			lands(foe)

func lands(on: Enemy) -> void:
	var way := (on.position - e.position) * FLAT
	var where: int = [0, 0, 1, 3, 5, 0].pick_random()
	if on.feud and on.feud.friend:
		on.feud.takes(TAKES * e.strength() * (2.5 if e.slams else 1.0), where, way)
		return
	angers(on)
	on.hit_from = e.position
	if on.pieces.size() > where and not on.pieces[where].has("gone") and is_instance_valid(on.pieces[where].get("mesh")) and on.parts.is_empty():
		on.wound(where, Vector3(randf_range(-0.08, 0.08), randf_range(-0.1, 0.12), -0.1), 45)
	on.hurt(int(HURTS * sqrt(Enemy.toughness(e.arena.wave))))
	on.hit_from = null
	if on.health > 0:
		on.stagger(way, 5.0)
	e.arena.play("friend_blows", on.middle())

func takes(much: float, where: int, way: Vector3) -> void:
	life -= much
	if e.parts or e.rising > 0:
		return
	e.hit_from = e.position - way
	if life < LIFE * 0.75 and not e.pieces[where].has("gone"): # it gets worse and worse, and goes on
		e.wound(where, Vector3(randf_range(-0.08, 0.08), randf_range(-0.1, 0.12), -0.1), 28)
	e.hit_from = null
	e.jolt += Vector3(0.3, randf_range(-0.3, 0.3), 0)
	e.arena.play("friend_hurt", e.middle())

# Whatever held it together lets go.
func falls() -> void:
	var arena := e.arena
	life = 0
	bye = 0.0
	if is_instance_valid(lamp):
		lamp.queue_free()
	e.remove_from_group("allies")
	e.health = 0
	e.skin.emission_energy_multiplier = 0.0
	arena.by_itself(func() -> void:
		var out = arena.burst(e.middle(), COLOR, 40, 0.05)
		out.fastest = 6.0
		out.life = 0.6)
	arena.play("friend_unravel", e.middle(), randf_range(0.81, 1.16))
	for eye in e.eyes:
		if is_instance_valid(eye):
			eye.hide()
	e.feud = null
	e.add_to_group("bodies")
	if not e.parts:
		e.limp(false)
	e.shove(Vector3(randfn(0, 1), 1.5, randfn(0, 1)))
	e.left = 4.0
