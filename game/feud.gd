extends RefCounted
# Zombies that fight zombies. A zombie that the player has raised with the necromancer's staff is a friendly zombie: the friendly zombie goes for the nearest enemy,
# tears at the enemy as the zombie would have torn at the player, and comes along between fights. An enemy that meets a friendly zombie fights the friendly zombie instead of the player.
# Both the friendly zombie and the enemy have a `feud` in enemy.gd, and `step` runs instead of the zombie's usual way of hunting.
# A friendly zombie isn't in the group "enemies" and isn't counted in `alive`, so nothing that asks for enemies finds the friendly zombie, and no floor waits for the
# friendly zombie. The player's shots and explosions do meet the friendly zombie, for half of the damage (`shot`). The friendly zombie is in the group "allies" and lasts until torn apart, on whatever floor (the user: the player has earned
# the friendly zombie). With friends in the game the machine of the player who raised the friendly zombie moves the zombie, and the friends see a puppet (`pals`
# in coop.gd). The friendly zombie climbs the stairs behind the player, the steps lift the friendly zombie up there when the steps close, and if the friendly zombie was too late for the steps, or the player got
# to another floor in any other way, the friendly zombie digs a way out there.

const Arena := preload("res://game/arena.gd")
const Revival := preload("res://game/revival.gd")
const Enemy := preload("res://game/enemy.gd")
const COLOR := Revival.COLOR
const FLAT := Vector3(1, 0, 1)
const MANY := 3
const SEES := 20.0 # metres from the player: no enemy further away than that is worth going for
const NOTICES := 3.2 # so near an enemy turns on a friendly zombie
const LOSES := 5.0 # and so far away the friendly zombie goes back to the player
const LIFE := 190.0 # what one friendly zombie can take
const HURTS := 44.0 # a friendly zombie's blow, times toughness
const TAKES := 34.0 # and what a blow costs the friendly zombie
const EVERY := 1.15 # seconds between two blows
const FAST := 4.2 # metres a second. The friendly zombies have to get there before the enemy gets to the player
const KEEPS := 3.4 # metres from the player, between fights
const LEAVES := 1.6 # seconds the friendly zombies look at the player when the player's run is over

var e: Enemy
var foe: Variant = null
var friend := false
var life := LIFE
var usual := 100 # what an enemy of that kind can take on this floor
var think := 0.0
var bye := -1.0
var wave := 0
var wedged := 0.0 # seconds since the zombie was at `was_at`: if the zombie is still there, something is in the way
var was_at := Vector3.INF
var slips := 0.0 # seconds that the zombie still goes past the obstacle
var lifts := false
var climbs := false # the stairs, behind the player
var place := 0.0 # where round the player the friendly zombie walks
var lamp: OmniLight3D

func _init(who: Enemy, against: Variant, on_your_side := false) -> void:
	e = who
	foe = against
	friend = on_your_side
	wave = e.arena.wave

# --- Raising friendly zombies ---

# Three friendly zombies, whatever lies about: bodies near there first, and the rest dig a way out of the floor.
static func raises(arena: Node3D, from: Callable, shown: Variant = null) -> Node3D:
	var r := Raising.new()
	r.arena = arena
	r.from = from
	r.shown = shown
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
	var tip := Vector3.ZERO
	var threads := MultiMeshInstance3D.new()
	var shown: Variant = null # what a friend's machine said, if a friend raises: [[body, where the body gets up, which way], places where the others dig out]
	func _ready() -> void:
		add_to_group("raisings")
		if shown == null:
			begins()
		else:
			for s: Array in shown[0]:
				var b: Enemy = arena.coop.body_of(s[0])
				if b and b.can_rise():
					bodies[b] = Revival.new(b, s[1], s[2])
			diggers = shown[1].map(func(at: Vector3) -> Array: return [null, at])
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = BoxMesh.new()
		m.instance_count = MANY * BITS
		threads.multimesh = m
		threads.material_override = Arena.glow(COLOR, 3)
		threads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		threads.top_level = true
		add_child(threads)
	func begins() -> void:
		var me: Vector3 = arena.player.position
		var all: Array = arena.get_tree().get_nodes_in_group("bodies").filter(func(b: Node3D) -> bool: return b.can_rise() and b.parts[0].position.distance_to(me) < FAR and absf(b.parts[0].position.y - me.y) < 3)
		all.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.parts[0].position.distance_to(me) < b.parts[0].position.distance_to(me))
		for b: Node3D in all.slice(0, MANY):
			bodies[b] = Revival.new(b)
		var spots := spots_near(arena, MANY - bodies.size())
		if arena.coop:
			arena.coop.net.tell("lifts", [bodies.keys().map(func(b: Node3D) -> Array: return [b.tag, bodies[b].base, bodies[b].facing]), spots])
		for at: Vector3 in spots:
			var one: Enemy = arena.make_enemy(["walker", "walker", "runner"].pick_random())
			one.position = at
			arena.game.add_child(one)
			arena.alive += 1
			one.position = at + Vector3.DOWN * Enemy.DEPTH * one.size
			one.ground = at.y
			one.haste = 1.3
			if arena.coop:
				arena.coop.born(one, arena.coop.net.me, -1)
			arena.Feud.befriend(one)
			diggers.append([one, at])
	# Open floor around you, not right under your feet.
	static func spots_near(arena: Node3D, many: int) -> Array:
		var me: Vector3 = arena.player.position
		var all := []
		for c: Vector2i in arena.map:
			if arena.map[c] == ".":
				var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * arena.floor_y(maxi(arena.wave, 1))
				var far := (at - me).length()
				if far > 2.6 and far < 9 and absf(at.y - me.y) < 2 and arena.get_tree().get_nodes_in_group("allies").all(func(o: Node3D) -> bool: return (o.position - at).slide(Vector3.UP).length() > 1.5) and arena.ray(me + Vector3.UP, at + Vector3.UP, Arena.WORLD).is_empty():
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
		if from.is_valid(): # the friend is still there
			tip = from.call()
		var n := 0
		for b: Variant in bodies:
			if is_instance_valid(b) and b.can_rise():
				arena.only_here(bodies[b].step.bind(minf(t, 1), delta))
				thread(n, tip, bodies[b].base + Vector3.UP * (0.4 + t))
			n += 1
		for d: Array in diggers:
			thread(n, tip, d[1] + Vector3.UP * 0.2)
			n += 1
		if t < ends():
			return
		for b: Variant in bodies:
			if shown == null and is_instance_valid(b) and b.can_rise():
				arena.only_here(bodies[b].finish)
				arena.Feud.befriend(b)
			else:
				bodies[b].drop()
		queue_free()
	func _exit_tree() -> void:
		for b: Variant in bodies if t < ends() else {}:
			bodies[b].drop()
	func ends() -> float:
		return 1.0 if shown == null else 1.5 # a friend's machine says which body is up, and that takes a moment
	# A friend's body has got up: nothing holds the body in the air any more.
	func lets_rise(b: Enemy) -> void:
		if bodies.has(b):
			bodies[b].clean()
			bodies.erase(b)
	# From block to block, never the same way twice, thicker the longer the thread goes on.
	func thread(n: int, a: Vector3, b: Vector3) -> void:
		var side := (b - a).cross(Vector3.UP).normalized()
		for k in BITS:
			var u := (k + 0.5) / BITS
			var bend := sin(u * PI)
			var at := a.lerp(b, u) + Vector3.UP * bend * 0.9 + (side * sin(u * 9.0 + t * 7.0 + n * 2.0) * 0.16 + Vector3.UP * sin(u * 13.0 - t * 9.0) * 0.1 + Vector3(randfn(0, 0.02), randfn(0, 0.02), randfn(0, 0.02))) * bend
			var on := smoothstep(u, u + 0.12, t * 3.0)
			threads.multimesh.set_instance_transform(n * BITS + k, Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU).scaled(Vector3.ONE * randf_range(0.012, 0.03) * on), at))

# From now on the zombie is on the player's side.
static func befriend(who: Enemy) -> void:
	var arena: Node3D = who.arena
	if arena.coop:
		arena.coop.befriends(who)
	else:
		arena.uncount(who)
	who.remove_from_group("enemies")
	who.add_to_group("allies")
	who.raised = true # no necromancer raises the friendly zombie again
	who.collision_layer = Arena.ENEMY # the player's shots meet the friendly zombie like any other zombie (the user)
	who.collision_mask = Arena.SOLID | Arena.FENCE
	who.points = 0
	var usual := int(Enemy.KINDS[who.kind].health * Enemy.toughness(maxi(arena.wave, 1))) if who.kind in Enemy.KINDS and Enemy.KINDS[who.kind].has("health") else maxi(who.max_health, 1)
	who.max_health = 100
	who.health = 100
	who.told = 100 # no friend has to hear of that
	who.feud = new(who, null, true)
	who.feud.usual = usual
	who.feud.place = who.get_tree().get_node_count_in_group("allies") * TAU / MANY
	who.feud.marks()

# What tells a friendly zombie from an enemy at a glance: green light in the eyes and on everything around, and green stitches that hold the friendly zombie together.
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

# Returns whether the zombie is busy with the feud.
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
	if arena.city.kaboom.sweeping() and arena.city.kaboom.due(e.position) <= 0: # that leaves nobody
		falls()
		return true
	if arena.wave != wave:
		moves_on()
		return true
	if lifts: # the step the friendly zombie stood on becomes the floor (seal_hole)
		e.position.y = minf(e.position.y + Arena.FLOOR_H / Arena.SEAL_TIME * delta, e.ground)
		e.velocity = Vector3.ZERO
		lifts = e.position.y < e.ground
		return true
	if bye < 0 and (arena.collapse or arena.over):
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
		goes(comes_along(), false, delta, 1.0 if climbs or e.position.distance_to(arena.player.position) > KEEPS else 0.0)
	return true

# Beside the player, and up the stairs when the player is on the stairs or up there: to the foot of the stairs, up the middle, and off at the top.
func comes_along() -> Vector3:
	var arena := e.arena
	var me: Vector3 = arena.player.position
	var ground: float = arena.floor_y(maxi(wave, 1))
	var well := Arena.stairwell(maxi(wave, 1))
	var up: float = Arena.stairs_of(maxi(wave, 1)).up
	var there: bool = me.y > ground + Arena.FLOOR_H - 0.5
	climbs = arena.next != null and (there or well.has_point(Vector2(me.x, me.z)) and me.y > ground + 0.3) and e.position.y < ground + Arena.FLOOR_H - 0.3
	if not climbs:
		var beside := me + Vector3(sin(place), 0, cos(place)) * KEEPS * 0.8
		return beside if arena.is_roof(beside) and not (there and well.grow(0.6).has_point(Vector2(beside.x, beside.z))) else me
	var foot := Vector3(well.get_center().x + sin(place) * (well.size.x / 2 - 0.7), 0, (well.position.y if up > 0 else well.end.y) - up * 0.9)
	var in_front := (e.position - foot) * FLAT
	if on_steps(0.0) > 0 or absf(in_front.x) < 1.0 and absf(in_front.z) < 0.9:
		e.route.clear()
		return foot + Vector3(0, 0, up * (well.size.y + 2.4))
	return foot

# How high the steps are where the friendly zombie stands, if the friendly zombie is on the steps and not under the steps. nowhere: what to say if the friendly zombie isn't.
func on_steps(nowhere: float) -> float:
	var well := Arena.stairwell(maxi(wave, 1))
	if not e.arena.next or not well.has_point(Vector2(e.position.x, e.position.z)):
		return nowhere
	var ground: float = e.arena.floor_y(maxi(wave, 1))
	var along := absf(e.position.z - (well.position.y if Arena.stairs_of(maxi(wave, 1)).up > 0 else well.end.y)) / well.size.y * Arena.FLOOR_H
	return ground + along if e.position.y > ground + along - 0.7 else nowhere

# The player is on another floor.
func moves_on() -> void:
	var arena := e.arena
	wave = arena.wave
	foe = null
	think = 0.0
	climbs = false
	e.route.clear()
	e.ground = arena.floor_y(maxi(wave, 1))
	var low: float = e.ground - e.position.y
	lifts = low > 0.05 and low < Arena.FLOOR_H - 0.3 and Arena.stairwell(maxi(wave - 1, 1)).has_point(Vector2(e.position.x, e.position.z))
	if not lifts and (absf(low) > 0.6 or not arena.is_roof(e.position)):
		digs_out()

# Out of the ground, near the player.
func digs_out() -> void:
	var at: Vector3 = Raising.spots_near(e.arena, 1)[0]
	e.ground = at.y
	e.position = at + Vector3.DOWN * Enemy.DEPTH * e.size
	e.velocity = Vector3.ZERO
	e.haste = randf_range(1.0, 1.5)
	e.rising = Enemy.RISE

# The enemy nearest to the friendly zombie, but enemies that are at the player's throat first.
func picks() -> void:
	var arena := e.arena
	var best: Variant = null
	var least := INF
	for o: Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.coop and arena.coop.in_a_fist(o):
			continue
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
	e.route = arena.path(e.position, best.position if best else comes_along(), false)
	if climbs and on_steps(0.0) > 0:
		e.route.clear()
	for o: Enemy in arena.near(e.position, NOTICES):
		angers(o)

func angers(o: Enemy) -> void:
	if not o.feud and o.health > 0 and o.rising <= 0 and not o.boss and not o.giant and not o.final and o.kind not in ["crow", "leech", "floater", "heap", "gargoyle"] and o.casting < 0:
		if e.arena.coop and not e.arena.coop.turns_on(o, e): # the enemy hunts a friend, and the friend's machine moves the enemy
			return
		o.feud = new(o, e)

# Towards there, and at any enemy there, tooth and nail.
func goes(there: Vector3, hits: bool, delta: float, keen := 1.0) -> void:
	var to := (there - e.position) * FLAT
	var far := to.length()
	var reach := e.reach_out()
	var dir := Vector3.ZERO
	if far > (reach * 0.65 if hits else 0.8) and keen > 0:
		dir = to
		if friend and e.route.size() > (1 if climbs else 2): # what stands by the stairs leaves no room to cut a corner
			dir = (e.arena.cell_center(e.route[1].x, e.route[1].y) - e.position) * FLAT
			if dir.length() < 0.6:
				e.route.remove_at(0)
	e.sees = true
	e.face(dir if dir and far > reach else to, delta)
	e.gaze = clampf(angle_difference(e.rotation.y, atan2(-to.x, -to.z)), -1.2, 1.2)
	var pace := maxf(e.speed, FAST) if friend else e.speed
	pace *= (1.6 if climbs else 1.0) * (0.45 if e.crawling else 1.0) * (0.4 if e.slow > 0 else 1.0) * clampf(far / 2.0, 0.5, 1)
	slips -= delta
	if friend and e.arena.next and dir and keen > 0 and slips <= 0: # the friendly zombie squeezes past the coffins and whatever else stands by the stairs
		wedged += delta
		if wedged > 0.35:
			wedged = 0.0
			slips = 0.8 if e.position.distance_to(was_at) < 0.5 else 0.0
			was_at = e.position
	if slips > 0 and e.arena.next:
		e.position += dir.normalized() * pace * delta
		e.position.y = on_steps(e.position.y)
		e.velocity = Vector3.ZERO
		e.shamble(pace * delta)
		return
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
	e.arena.play_for_all("friend_blows", on.middle())

func takes(much: float, where: int, way: Vector3) -> void:
	life -= much
	if e.parts or e.rising > 0:
		return
	e.hit_from = e.position - way
	if life < LIFE * 0.75 and not e.pieces[where].has("gone"): # the friendly zombie looks worse and worse, and goes on
		e.wound(where, Vector3(randf_range(-0.08, 0.08), randf_range(-0.1, 0.12), -0.1), 28)
	e.hit_from = null
	e.jolt += Vector3(0.3, randf_range(-0.3, 0.3), 0)
	e.arena.play_for_all("friend_hurt", e.middle())

# The player hits the friendly zombie: wounds as on any zombie (shots.gd), and half of the damage (the user), so twice as many shots as for an enemy.
func shot(amount: int) -> void:
	if e.rising > 0 or life <= 0:
		return
	if e.arena.coop and not e.arena.coop.mine(e): # the machine of the player who raised the friendly zombie keeps count
		e.arena.coop.net.tell("pal_hit", [e.tag, amount])
		return
	life -= LIFE * 0.5 * amount / usual
	e.jolt += Vector3(0.25, randf_range(-0.3, 0.3), 0)
	if randf() < 0.4:
		e.arena.play_for_all("friend_hurt", e.middle())

# Whatever held the friendly zombie together lets go.
func falls() -> void:
	var arena := e.arena
	life = 0
	bye = 0.0
	if arena.coop:
		arena.coop.unfriends(e)
	if is_instance_valid(lamp):
		lamp.queue_free()
	e.remove_from_group("allies")
	e.health = 0
	e.skin.emission_energy_multiplier = 0.0
	arena.only_here(func() -> void:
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
