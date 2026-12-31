extends Node3D
# Once in a run the floor breaks away in the middle of a fight, and the fight goes on in the air (issue 84, number 6; arena.freefall).
#   cracks  cracks run across the floor, the floor drops half a metre, and then there is no sound for a moment
#   falls   twenty seconds in the gutted tower (gutted.gd), with everything that was on the floor (adrift.gd) and the enemies (faller.gd). The player steers,
#           shoots, and is pushed by each shot. In the end a roof comes up, and the player needs something under the boots
#   lands   through the roof, into what is left of the floor. The enemies who live go on fighting there, and then the next floor comes down as after any floor
# The number of the floor stays: the broken floor is thrown away while the player falls, and the floor the player lands on is another floor with the same number (`way`), so
# neither the number on the display nor the way up nor what the tower remembers has to know about the fall.
# Nobody really falls. The player hangs `LIFT` metres over the place where the floor was, and the tower goes up past the player.
# With friends the leader says when, and every machine works out the rest from the clock.

const Arena := preload("res://game/arena.gd")
const Gutted := preload("res://game/gutted.gd")
const Adrift := preload("res://game/adrift.gd")
const Faller := preload("res://game/faller.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const FLAT := Vector3(1, 0, 1)
const LEAST := [9, 5, 2] # enemies who are left, who are there, and who are close to the player. A bot that never misses met five enemies within nine metres on no floor, and the floor never broke
const IN_THE_END := [4, 3, 1] # and in the last tide or right after the last tide, or the moment never comes for a player who shoots well
const CLOSE := 14.0
const MORE := 8 # so many zombies further off at least come nearer during the fall
const DROPS := 3.3 # seconds after the first crack the floor drops half a metre
const BREAKS := 4.8 # and is gone
const FALLS := 20.0 # seconds in the air
const FASTEST := 27.0 # metres a second
const LIFT := 16.0 # metres over the floor where the player hangs, so the floor the player lands on can be there already
const PLANS := ["hall", "nave"] # inside, because the player has to fall through a roof
const STEERS := 6.0 # metres a second through the air
const HEAVY := 7.5 # how quickly the player gets there, in m/s²
const HIGH := [-5.5, 4.5] # as far as the player gets from the middle, down and up
const STEP := 0.4 # metres, the longest way in a sixtieth of a second
const RECOIL := 2.6 # metres a second for each shot, times KICK in shots.gd
const KICKS_OFF := 7.0 # metres a second, away from a slab or an enemy
const PULLS := 4.2 # metres: F gets the player to a slab this near
const WALL := 14 # health the player loses at the wall
const REAL := 9 # so many real enemies at least are around the player, as long as more are to come
const HUMAN := ["walker", "runner", "spitter"] # the other kinds don't swim: a zombie further off takes the place of each, and brutes come down with the wreck
const LANDS := {soft = 0.08, body = 0.16, hard = 0.45} # of all health: with a slab or a coffin under the boots, with an enemy, with nothing
const LEFT := 10 # enemies at most who live through the landing
const WINGS := "WASD steers, look where you want to go"

# What an enemy in the air asks (hauler.gd).
class Seat extends RefCounted:
	var me: CharacterBody3D
	var arena: Node3D
	var way := Vector3.FORWARD
	func eyes_at() -> Vector3:
		return Vector3.ZERO
	func lost(_who: RefCounted) -> void:
		pass

var arena: Node3D
var me: CharacterBody3D
var how := "" # "", cracks, falls
var t := 0.0
var done := false # in this run
var breaking := false # the change to the other floor is this script's own
var broke := 0 # which floor did
var dice := 0
var site: Node # what the player will land on
var way := {} # which floor that is
var shared := Vector3.INF # with friends: where the leader was at the first crack, so that all friends fall down the same hole
var middle := Vector3.ZERO # of the hole, at the height where the player hangs
var spot := Vector3.ZERO # where the player lands
var gutted: Gutted
var adrift: Adrift
var air: Area3D
var seat := Seat.new()
var fallers: Array[Faller] = []
var places := {} # what of the player is taken: by which enemy
var limp_for := {} # enemy: seconds since a shot or a blast has thrown the enemy about
var heavy: Array[String] = [] # brutes and the like, who come down with the wreck
var drift := Vector3.ZERO # how fast the player goes through the air
var stood := Vector3.ZERO # where the player was before the last step
var shoved := Vector3.ZERO # and what pushes the player: shots, kicks, walls
var shot := 9.0 # seconds since the player's last one
var scraped := 9.0 # and since the player touched the wall
var knocked := 0 # how often the player has had no health left up there
var roof_said := false
var cracks: MultiMeshInstance3D
var embers: MultiMeshInstance3D # the fire far below, which shines through the cracks once the floor has dropped
var under_light: OmniLight3D
var struck := Vector3.ZERO # where the cracks begin
var cracked := 0.0
var wind: Node

func _init(of: Node3D) -> void:
	arena = of
	name = "freefall"
	process_priority = -2 # before the player moves

func _ready() -> void:
	me = arena.player
	seat.me = me
	seat.arena = arena

# --- When ---

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

func due() -> int:
	return maxi(Arena.Floors.falling_floor(arena.tower_seed), Arena.Floors.FALLS)

# The tower keeps a floor free for the moment (`falls` in floors.gd). If the moment didn't come there, the next ordinary floor with nothing else that is big will do.
func fits() -> bool:
	return not done and how == "" and arena.wave >= due() and arena.wave % Arena.BOSS_EVERY != 0 and not (arena.rig or arena.crane or arena.lift or arena.slab or arena.train or arena.goal or arena.bowels or arena.rift or arena.next or arena.over or arena.collapse or arena.is_dark() or arena.press_stand() and arena.press_stand().press.at >= 0 or is_instance_valid(arena.mast) and arena.mast.number > arena.wave or Arena.Worm.is_due(arena.tower_seed, arena.wave)) # nor beside a crane that waits for the next floor, nor while a gun is in the Black Forge, which stands on every floor

func wants() -> bool:
	var rush: Node3D = arena.rush
	if not fits() or not leads() or rush.mood not in ["tide", "end"] or arena.timer > rush.STOPPED or rush.tide * 2 < rush.tides or arena.horde.is_there() or arena.stage.now() not in ["tide", ""] or not is_ready():
		return false
	if arena.get_tree().get_nodes_in_group("drones").any(func(d: Node) -> bool: return not (d is Arena.Player.Kit.Mech and d.mood == "open")) or arena.city.topple.t >= 0 and arena.city.topple.t < 40:
		return false
	var least: Array = LEAST if rush.tide < rush.tides else IN_THE_END
	return holds_up() and arena.alive + arena.to_spawn >= least[0] and arena.alive >= least[1] and arena.near(me.position, CLOSE).size() >= least[2]

# Whether the player is in no other trouble that has to end first.
func holds_up() -> bool:
	return not me.suit and not me.down and me.edge.how == "" and me.last.how == "" and me.flight.how == "" and me.fall.how in ["", "lands"] and not me.leech and me.stab.how == "" and not me.holds.pulled()

func is_ready() -> bool:
	return is_instance_valid(site) and site.built and not Adrift.made.is_empty()

func is_falling() -> bool:
	return how == "falls" and t < FALLS - 1.3

# The leader says when.
func goes() -> bool:
	if how or arena.wave < 1 or arena.next or arena.slab or arena.over or arena.collapse or not holds_up():
		return false
	dice = randi()
	if arena.coop:
		arena.coop.net.tell("freefall", [arena.wave, dice, me.position])
	begin(dice, me.position)
	return true

func begin(number: int, leader_at: Vector3) -> void:
	dice = number
	shared = leader_at if arena.coop else Vector3.INF
	done = true
	how = "cracks"
	t = 0.0
	embers = null
	prepare()
	Adrift.prepare()
	gutted = Gutted.new(arena, Vector3.ZERO, dice)
	gutted.hide()
	arena.game.add_child(gutted)
	struck = me.position * FLAT + Vector3.UP * (Arena.floor_y(arena.wave) + 0.015)
	cracks = crack(struck, dice, 11.0)
	wind = arena.play("split_run", struck)
	if wind:
		wind.pitch_scale = 1
		wind.create_tween().tween_property(wind, "global_position", struck + me.basis.x * 11, DROPS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

# For a friend who joins (coop.gd): the friend cracks along, or waits on the floor on which everybody lands, with the same wreckage.
func about() -> Array:
	return [done, how, dice, t, spot, broke, shared if shared.is_finite() else me.position]

func joins(v: Array) -> void:
	done = v[0]
	broke = v[5]
	if v[1] == "cracks" and how == "":
		begin(v[2], v[6])
		t = clampf(v[3], 0, BREAKS - 0.5)
	elif done and broke == arena.wave:
		dice = v[2]
		spot = v[4]
		crack(spot + Vector3.UP * 0.015, dice, 7.0).multimesh.visible_instance_count = -1
		wreckage()

# Another floor with this floor's number, under a roof. Made ready long before, and far over the player until the moment the player falls.
func prepare() -> void:
	if is_instance_valid(site) and site.number == arena.wave:
		return
	var rng := Arena.seeded(hash(["wreck", arena.tower_seed, arena.wave]))
	var plans := PLANS.filter(func(p: String) -> bool: return p != Arena.Floors.plan_of(arena.tower_seed, arena.wave))
	way = {plan = plans[rng.randi() % plans.size()], twist = ""}
	site = arena.mason.ask(arena.wave, {way = way, ready = true, high = 60.0})

# Black lines that run out from a place, thinner and thinner, and fork.
func crack(at: Vector3, seed_of: int, reach: float, look: Material = Arena.matte(Color("050403")), wide := 1.0) -> MultiMeshInstance3D:
	var rng := Arena.seeded(seed_of)
	var ends := []
	for i in 8:
		ends.append([Vector3.ZERO, i * TAU / 8 + rng.randf_range(-0.3, 0.3), 1.0])
	var all := []
	while ends and all.size() < 260:
		var one: Array = ends.pop_front()
		var long := rng.randf_range(0.5, 1.3)
		var turn: float = one[1] + rng.randf_range(-0.55, 0.55)
		var to: Vector3 = one[0] + Vector3(cos(turn), 0, sin(turn)) * long
		if to.length() > reach or not arena.is_roof(at + to):
			continue
		all.append([Transform3D(Basis(Vector3.UP, -turn), at + (one[0] + to) / 2 + Vector3.UP * 0.0004 * (all.size() % 9)), Vector3(long + 0.05, 0.012, (0.16 * one[2] + 0.02) * wide), look])
		ends.append([to, lerp_angle(turn, one[1], 0.6), one[2] * 0.9])
		if rng.randf() < 0.3:
			ends.append([to, turn + rng.randf_range(0.6, 1.2) * (1 if rng.randf() < 0.5 else -1), one[2] * 0.7])
	if all.is_empty():
		all.append([Transform3D(Basis(), at), Vector3(0.3, 0.012, 0.1), look])
	var root := Node3D.new()
	Arena.batch(root, all)
	var out: MultiMeshInstance3D = root.get_child(0)
	root.remove_child(out)
	root.free()
	out.multimesh.visible_instance_count = 0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.level.add_child(out)
	out.global_transform = Transform3D.IDENTITY
	return out

# --- Sixty times a second ---

func _physics_process(delta: float) -> void:
	if how == "":
		if Engine.get_physics_frames() % 15 == 0 and arena.rush.tide > 0 and fits():
			prepare() # long before, so that nothing has to hurry
			Adrift.prepare()
			if wants():
				goes()
		return
	t += delta
	if how == "cracks":
		cracking(delta)
	elif arena.over: # the player's grave takes over
		stops()
	else:
		falling(delta)

func cracking(delta: float) -> void:
	if arena.over or arena.next or arena.collapse:
		stops()
		return
	var many := cracks.multimesh.instance_count if is_instance_valid(cracks) else 0
	if many:
		cracks.multimesh.visible_instance_count = mini(int(many * pow(clampf(t / DROPS, 0, 1), 1.4)) + 1, many)
	cracked -= delta
	if cracked <= 0 and t < DROPS:
		cracked = lerpf(0.55, 0.12, t / DROPS)
		me.rattle(0.35 + 0.6 * t / DROPS)
		var at := me.position + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(1.5, 8)
		arena.play("split_chip", at, randf_range(0.74, 1.18), 4 * t / DROPS)
		if arena.is_roof(at):
			dust(at, 14, 2.2)
	if t < 0.4 and t >= 0.4 - delta and is_instance_valid(site) and site.number == arena.wave:
		site.place(DROPS)
		site.root.hide()
	if t >= DROPS and not is_instance_valid(embers):
		drops()
	gutted.builds()
	if t >= DROPS and t < BREAKS: # nothing moves, and there is no sound
		arena.rush.hush = 1.0
		var spreads := smoothstep(DROPS, DROPS + 0.9, t)
		embers.multimesh.visible_instance_count = ceili(embers.multimesh.instance_count * spreads)
		under_light.light_energy = 5.0 * spreads
		if not adrift:
			lays_out()
	if t >= BREAKS - 0.7 and t - delta < BREAKS - 0.7:
		wind = arena.play("gap_air")
	if t >= BREAKS:
		if not holds_up() and arena.coop: # the friends fall, so this player falls as well, whatever the player was doing
			lets_go_of_all()
		if holds_up() or arena.coop:
			breaks()
		else: # the player hangs from the edge, sits in the iron coffin or is dying: the floor holds, for now
			stops()
			done = false

func lets_go_of_all() -> void:
	me.last.stops()
	if me.edge.how:
		me.edge.ends()
	if me.suit: # the iron coffin falls as well, and stands open in the crater (`brings_enemies`)
		var coffin: Node3D = me.suit
		coffin.get_off()
		coffin.lid = coffin.LID
		coffin.turn_to("open")
	if me.leech:
		me.leech.slip()
	me.flight.ends()
	for held: String in me.holds.on.keys(): # a brute's back, a rope, a fist
		if me.holds.ALL[held].needs & me.holds.LEGS:
			me.holds.drop(held)

# Half a metre down, all at once.
func drops() -> void:
	arena.hush(wind)
	wind = null
	arena.play("slab_jolt")
	embers = crack(struck + Vector3.UP * 0.008, dice, 11.0, Arena.glow(Color("ff5a14"), 2.8), 0.5)
	under_light = Arena.lamp_of(Color("ff6a1c"), 11.0, 0.0)
	under_light.add_to_group("bare")
	embers.add_child(under_light)
	under_light.position = struck + Vector3.UP * 0.5
	me.shake = 2.0
	me.body.speed.y -= 7.0
	me.neck.speed += Vector3(-3.5, 0, 1.5)
	me.arms.speed.y += 3.0
	me.wrist.speed.x += 3.0
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and e.health > 0 and e.rising <= 0 and not e.parts and not e.clutch:
			e.stagger(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 4.0)
	for i in 12:
		var at := me.position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12) * randf_range(2, 9)
		if arena.is_roof(at):
			dust(at, 26, 4.0)

func dust(at: Vector3, many: int, fast: float) -> void:
	var b: Variant = arena.burst(at + Vector3.UP * 0.05, Color("8a8274"), many, 0.06)
	b.direction = Vector3.UP
	b.spread = 40
	b.slowest = fast * 0.3
	b.fastest = fast
	b.life = 0.9
	b.shrinks = true

# --- The floor is gone ---

func breaks() -> void:
	how = "falls"
	broke = arena.wave
	t = 0.0
	me.kit.cancel() # a drone half out of the pocket stays there
	drift = Vector3.DOWN * 2.0
	shoved = Vector3.ZERO
	scraped = 9.0
	knocked = 0
	roof_said = false
	fallers.clear()
	places.clear()
	limp_for.clear()
	heavy.clear()
	if leads():
		arena.to_spawn = maxi(arena.to_spawn, MORE)
	var under_roof: bool = arena.shell != null
	while not gutted.builds(): # all there long ago, but for the console
		pass
	if not adrift:
		lays_out()
	centre()
	arena.hush(wind)
	wind = null
	arena.play("floor_burst")
	arena.Floors.picked[arena.wave] = way
	if not is_instance_valid(site) or site.number != arena.wave:
		site = arena.mason.ask(arena.wave, {way = way, ready = true, high = 60.0})
	site.wanted = true
	breaking = true
	var was: Node3D = arena.come_to(site)
	breaking = false
	site.root.position.y = Arena.floor_y(arena.wave) # before the old floor goes, or the tower would reach up to where this floor was, right through the fall
	site.root.hide()
	arena.memory.notes.erase(arena.wave)
	arena.next = null
	if was and was != site.root:
		arena.mason.clear_away(was)
	spot = roomiest()
	arena.yard.coffins.clear()
	arena.stains.splat_count = 0
	arena.stains.splats.multimesh.visible_instance_count = 0
	for system: Node3D in [arena.debt, arena.rest]:
		system.process_mode = PROCESS_MODE_DISABLED
	gutted.roofed = under_roof
	gutted.show()
	adrift.show()
	adrift.fills(clampi(40 - arena.alive, 12, Adrift.FAR))
	weightless()
	lifts_all()
	stood = me.position
	me.velocity = Vector3.ZERO
	me.fall.how = ""
	me.shake = 2.0
	me.neck.speed += Vector3(-2, 0, 2)
	arena.Sfx.stunned(arena.get_tree(), 0.35)
	for i in 7:
		var at := me.position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 7) * 3.0 + Vector3.DOWN
		dust(at, 60, 9.0)
	shows()

# The slabs lie where the floor is, out of sight until the floor breaks.
func lays_out() -> void:
	centre()
	adrift = Adrift.new(arena, middle, dice, Gutted.HALF)
	adrift.hide()
	arena.game.add_child(adrift)
	var theme: Dictionary = arena.Floors.theme(arena.tower_seed, arena.wave)
	adrift.breaks(Arena.matte(Color(theme.ground)), Arena.matte(Color(theme.stone)), arena.map, (me.position - middle) * FLAT)

# The hole is around the player, but the player isn't always right in the middle of the hole.
func centre() -> void:
	var at := me.position if not shared.is_finite() else shared
	var off: Vector3 = (at - arena.cell_center(9, 8)) * FLAT
	middle = at * FLAT - off.limit_length(5.5) + Vector3.UP * (Arena.floor_y(arena.wave) + LIFT)
	for thing: Node3D in [gutted, adrift]:
		if thing:
			thing.position = middle

# Around the player: loose parts, bodies and empty cases weigh nothing there, and blood goes up.
func weightless() -> void:
	air = Area3D.new()
	air.collision_layer = 0
	air.collision_mask = 0xffffffff
	air.gravity_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	air.gravity_direction = Vector3.UP
	air.gravity = 1.6
	air.linear_damp_space_override = Area3D.SPACE_OVERRIDE_REPLACE
	air.linear_damp = 0.35
	air.add_child(Arena.box_shape(Vector3(Gutted.HALF.x * 2 + 8, 60, Gutted.HALF.y * 2 + 8)))
	arena.game.add_child(air)
	air.position = middle + Vector3.UP * 14
	arena.bits.tell("upwards", Vector3.DOWN)

# Everything that was on the floor hangs `LIFT` metres higher in the same step in which the floor goes, so nobody sees a jump.
func lifts_all() -> void:
	var to := middle.y - Arena.floor_y(arena.wave)
	me.position.y += to
	var room := Vector3(Gutted.HALF.x - 2, 9, Gutted.HALF.y - 2)
	me.position = middle + (me.position - middle).clamp(-room, room) # a friend at the other end of the floor falls down the same hole
	me.shown.clear()
	me.shown_was.clear()
	for e: Node in arena.get_tree().get_nodes_in_group("enemies"):
		if e.is_queued_for_deletion() or not arena.is_ours(e):
			continue
		if e.kind not in HUMAN or e.gear or e.stake: # a crow, a brute, a parasite, a zombie with a warhead
			if leads() and e.kind == "brute":
				heavy.append(e.kind)
			elif leads():
				arena.to_spawn += 1
			e.queue_free()
			continue
		e.unearth() # and `keeps_all` lets one enemy after the other fall
		e.position.y += to + 0.9
		e.ground += to + 0.9
		for b: Variant in e.parts:
			if is_instance_valid(b):
				floats(b, to)
	for e: Node in arena.get_tree().get_nodes_in_group("bodies"):
		for b: Variant in e.parts:
			if is_instance_valid(b):
				floats(b, to)
	for g: Node in arena.get_tree().get_nodes_in_group("gibs"):
		if g is RigidBody3D:
			floats(g, to)

func floats(b: RigidBody3D, up: float) -> void:
	b.freeze = false
	b.sleeping = false
	b.position.y += up + 0.4
	b.reset_physics_interpolation()
	b.linear_velocity = Vector3(randfn(0, 1), randf_range(0.2, 2.5), randfn(0, 1))
	b.angular_velocity = Vector3(randfn(0, 2), randfn(0, 2), randfn(0, 2))

# From now on this enemy is in the air, whatever the enemy was doing.
func adopt(e: CharacterBody3D, at: Vector3, fast: Vector3) -> void:
	if e.calm() and not e.crawling:
		e.taken_over()
	else: # which takes long
		Ragdoll.recovers_fully(e)
	limp_for.erase(e)
	var room := Gutted.HALF - Vector2(1.2, 1.2)
	at = middle + (at - middle).clamp(Vector3(-room.x, -14, -room.y), Vector3(room.x, 12, room.y))
	e.ground = Arena.floor_y(arena.wave)
	fallers.append(Faller.new(seat, e, at, fast))

# The place on the map with the most room around, not too near the stairs.
func roomiest() -> Vector3:
	var best := Vector2i.ZERO
	var most := -INF
	var foot: Vector3 = arena.stairs_foot()
	var map: Dictionary = arena.map
	var box: Rect2i = arena.area.grow(4)
	var wide := box.size.x
	var sums := PackedInt32Array() # free cells above and to the left of each cell, so that a square of cells is four numbers and not 49
	sums.resize(box.get_area())
	for y in range(1, box.size.y):
		var row := 0
		for x in range(1, wide):
			row += int(map.get(box.position + Vector2i(x, y), " ") == ".")
			sums[y * wide + x] = sums[(y - 1) * wide + x] + row
	for c: Vector2i in arena.map:
		if arena.map[c] != "." or arena.grid.is_point_solid(c) or arena.Floors.kept_clear(c, arena.wave):
			continue
		var k := (c.y - box.position.y + 3) * wide + c.x - box.position.x + 3
		var free := sums[k] - sums[k - 7] - sums[k - 7 * wide] + sums[k - 7 * wide - 7]
		var here: Vector3 = arena.cell_center(c.x, c.y)
		var much := free - (12.0 if ((here - foot) * FLAT).length() < 9 else 0.0) - 0.05 * ((here - middle) * FLAT).length()
		if much > most:
			most = much
			best = c
	return arena.cell_center(best.x, best.y) + Vector3.UP * Arena.floor_y(arena.wave)

# --- In the air ---

# How far the tower has gone up after so many seconds.
static func fallen(secs: float) -> float:
	const FIRST := 3.0
	const FASTER := 11.0
	var runs := (FASTEST - FIRST) / FASTER
	var early := minf(secs, runs)
	return FIRST * early + FASTER * early * early / 2 + FASTEST * maxf(secs - runs, 0)

func _process(delta: float) -> void:
	if how != "falls" or not is_instance_valid(gutted):
		return
	shows()
	if not arena.get_tree().paused:
		adrift.show_crowd(delta, me.camera.global_position)

# How many degrees more the player sees, because the tower races past.
func wider() -> float:
	return 11.0 * smoothstep(0.0, 3.5, t) * arena.hud.movement.value if how == "falls" else 0.0

func shows() -> void:
	var now := t + (Engine.get_physics_interpolation_fraction() - 1) / Engine.physics_ticks_per_second if not Engine.is_in_physics_frame() else t
	arena.city.visible = now < 1.6 # by then the walls are all around, and the city would only cost time and shine through
	gutted.shows(fallen(maxf(now, 0)), fallen(FALLS) - fallen(minf(now, FALLS)))

func falling(delta: float) -> void:
	if t >= 2.5 and t - delta < 2.5: # long before anybody sees the crater
		crack(spot + Vector3.UP * 0.015, dice, 7.0).multimesh.visible_instance_count = -1
		wreckage()
	adrift.step(delta, me.position + Vector3.UP * me.EYES)
	keeps_all(delta)
	steers(delta)
	catches()
	if t < 2.2 and Engine.get_physics_frames() % 6 == 0:
		dust(me.position + Vector3(randf_range(-4, 4), -3, randf_range(-4, 4)), 20, 7.0)
	if t < FALLS - 0.5 and delta > 0:
		if not is_instance_valid(wind):
			wind = arena.sounds.play_on("shaft_roar")
		var floor_now := floori(fallen(t) / Gutted.PITCH)
		if floor_now > floori(fallen(t - delta) / Gutted.PITCH):
			arena.sounds.storey_pass(me, (fallen(t) - fallen(t - delta)) / delta, floor_now)
	if is_instance_valid(wind):
		wind.pitch_scale = 0.62 + 0.4 * smoothstep(0, 5, t)
		wind.volume_db = Arena.Sfx.LEVELS.shaft_roar - 11 * (1 - smoothstep(0, 4, t))
	me.rattle(0.32 + 0.25 * smoothstep(FALLS - 4, FALLS, t))
	if not roof_said and t > FALLS - 4.2:
		roof_said = true
		arena.play("roof_rise")
	if t > FALLS - 1:
		meets_roof(fallen(t) - fallen(FALLS))
	if t >= FALLS:
		lands()

# What hangs far below the player meets the roof first. ground: how high the roof is, seen from the middle.
func meets_roof(ground: float) -> void:
	for s in adrift.things:
		if not s.gone and s.node.position.y < minf(ground, -2.6):
			dust(middle + s.node.position * FLAT + Vector3.UP * ground, 40, 9.0)
			arena.play("masonry", middle + s.node.position)
			adrift.lose(s)
	for f in fallers:
		f.at.y = maxf(f.at.y, middle.y + ground + 0.6)

func steers(delta: float) -> void:
	shot += delta
	scraped += delta
	if me.holds.free_for("airborne") and not me.holds.has("airborne"):
		me.holds.take("airborne", self)
	if me.recoil.max() > 0.9 and shot > 0.05: # nothing holds the player, so each shot pushes
		shot = 0.0
		shoved += me.camera.global_basis.z * me.shots.KICK.get(me.weapon().id, 0.5) * RECOIL
	var move := Input.get_vector("left", "right", "forward", "back") if not me.fall.helpless() else Vector2.ZERO
	var on := me.is_on_floor()
	var want: Vector3 = (me.camera.global_basis if not on else me.basis) * Vector3(move.x, 0, move.y) * STEERS * pow(0.78, places.size())
	if on: # on a slab the player walks
		want = want * 0.7 + Vector3.DOWN * 2.0
	drift = drift.move_toward(want, (HEAVY if move else 3.0) * (3.0 if on else 1.0) * delta)
	shoved = shoved.lerp(Vector3.ZERO, 1 - exp(-delta * 1.7))
	if Input.is_action_just_pressed("jump") and not me.fall.helpless():
		pushes_off()
	var at := me.position - middle
	if on: # whatever the player rides stays where the fight is
		var under_boots := adrift.nearest(me.position, 0.5, true)
		if under_boots:
			under_boots.off.y += (clampf(at.y, -3.0, 2.0) - at.y) * delta * 1.5
	var inside := at.clamp(Vector3(-Gutted.HALF.x + 0.5, HIGH[0] - 2, -Gutted.HALF.y + 0.5), Vector3(Gutted.HALF.x - 0.5, HIGH[1] + 2, Gutted.HALF.y - 0.5))
	if inside != at: # a slab has squeezed the player out
		me.position = middle + inside
		at = inside
	var low: float = HIGH[0] if t < FALLS - 3 else lerpf(HIGH[0], 0.6, smoothstep(FALLS - 3, FALLS - 0.6, t)) # nobody is under the roof when the roof comes
	drift.y += (clampf(at.y, low, HIGH[1]) - at.y) * delta * 14
	var out := Vector3.ZERO
	for i: int in [0, 2]:
		var room: float = (Gutted.HALF.x if i == 0 else Gutted.HALF.y) - 1.0
		if absf(at[i]) > room:
			out[i] = -signf(at[i])
	if out:
		scrapes(out)
	me.dragged = drift + shoved + Vector3.ONE * 1e-4
	me.edge.yours()
	stood = me.position

# Right after the player has moved (player.gd). A slab or a wall that turns into the player throws the player out on the other side in a single step, once six metres
# out through the wall of the tower, and the player saw that for a moment. So no step is longer than `STEP`.
func keeps_in() -> void:
	if how == "falls":
		me.position = middle + (stood + (me.position - stood).limit_length(STEP) - middle).clamp(Vector3(-Gutted.HALF.x + 0.4, -99, -Gutted.HALF.y + 0.4), Vector3(Gutted.HALF.x - 0.4, 99, Gutted.HALF.y - 0.4))

# The wall goes by at ninety kilometres an hour.
func scrapes(out: Vector3) -> void:
	for i: int in [0, 2]:
		if out[i]:
			drift[i] = maxf(absf(drift[i]), 2.5) * out[i]
			shoved[i] = 6.0 * out[i]
	if scraped < 0.7:
		return
	scraped = 0.0
	me.hurt(WALL, me.position - out, true)
	me.shake = 2.0
	me.neck.speed += Vector3(randf_range(-3, 3), 0, randf_range(-4, 4))
	arena.play("skull_wall")
	arena.play("masonry", me.position - out)
	arena.burst(me.position - out * 0.7 + Vector3.UP, Color("ffb040"), 40, 0.04).shine = 3.0
	arena.burst(me.position - out * 0.6 + Vector3.UP, Arena.BLOOD, 40, 0.06)

# SPACE: off whatever is near, the way the player looks. The slab goes the other way.
func pushes_off() -> void:
	var to: Vector3 = -me.camera.global_basis.z
	var s := adrift.nearest(me.position, 1.6)
	var near: Array = arena.near(me.position + Vector3.UP * 0.5, 1.9)
	if not s and near.is_empty():
		return
	if me.is_on_floor():
		to = (to * FLAT).normalized() * 0.8 + Vector3.UP * 0.6
	drift = to * KICKS_OFF
	if s:
		adrift.push(s, -to * 4.0)
	else:
		for f in fallers:
			if f.e == near[0] and f.still():
				f.thrown(-to * 7.0)
				f.kicked()
				break
	arena.play("push_off")
	arena.play("vault_push")
	me.body.speed += Vector3(0, 0.8, 1.2)

# What comes past the player and is worth having.
func catches() -> void:
	var s := adrift.catches(me.position + Vector3.UP * 0.9, 1.45)
	if not s:
		return
	adrift.lose(s)
	match s.what:
		"ammo":
			me.guns.map(me.loadout.fill)
			arena.play("bandolier")
			arena.hud.announce("FRESH LEAD")
		"money":
			arena.earn(Adrift.PAYS, true)
			arena.play("case_latch")
			arena.hud.announce("+$%d" % Adrift.PAYS)
		"medicine":
			me.health = mini(me.health + Arena.HEAL, me.max_health)
			arena.play("heal")
		"coffin":
			var rng := Arena.seeded(hash([dice, "coffin"]))
			var dealt: Array[String] = Arena.Perks.deal(me.perks, 1, rng)
			if dealt:
				me.add_perk(dealt[0])
				arena.play("blessing")
				arena.hud.announce("%s\n%s" % [Arena.Shop.PERKS[dealt[0]].name, Arena.Shop.PERKS[dealt[0]].what])

# --- The enemies in the air (faller.gd) ---

func keeps_all(delta: float) -> void:
	fallers = fallers.filter(func(f: Faller) -> bool: return is_instance_valid(f.e) and f.e.clutch == f)
	var real := 0
	var new := 0
	for e: Node in arena.get_tree().get_nodes_in_group("enemies"):
		if e.health <= 0 or e.is_queued_for_deletion():
			continue
		real += 1
		if not arena.is_ours(e) or e.clutch or e.frozen > 0 or e.held > 0 or e.kind not in HUMAN:
			continue
		if e.parts: # a blast has thrown the enemy about. Limp for a moment, and then the enemy looks for the player again
			limp_for[e] = limp_for.get(e, 0.0) + delta
			if limp_for[e] > 1.4:
				adopt(e, e.parts[0].global_position, e.parts[0].linear_velocity)
		elif e.volts == null and new < 2: # two each step: ten at once cost the step in which the floor breaks 20 milliseconds
			new += 1
			adopt(e, e.position + Vector3.UP * 0.7, Vector3.ZERO if t > 1 else Vector3(randfn(0, 1.4), randf_range(-1.5, 2.5), randfn(0, 1.4)))
	for g: Variant in arena.get_tree().get_nodes_in_group("bodies"): # what is dead goes up past the player and is gone
		if g.parts and g.parts[0].global_position.y > middle.y + 22:
			g.queue_free()
	if leads() and t > 3.0 and is_falling() and arena.to_spawn > 0 and real < REAL and Engine.get_physics_frames() % 40 == 0:
		comes_near(adrift.takes_one(me.position))

# One of the zombies further off is a real enemy from now on. at: seen from the middle.
func comes_near(at: Vector3) -> void:
	var e: CharacterBody3D = arena.make_enemy(["walker", "walker", "runner"].pick_random())
	e.position = middle + at
	arena.game.add_child(e)
	arena.alive += 1
	arena.to_spawn -= 1
	if arena.coop:
		arena.coop.born(e, arena.coop.next_prey(), arena.to_spawn)
	if arena.is_ours(e):
		adopt(e, e.position, Vector3.ZERO)

# The zombies further off are only a picture, but a shot or a blast tears the zombies apart all the same.
func shot_at(from: Vector3, to: Vector3) -> void:
	for at in adrift.torn(from, to, 0.55):
		tears(at, (to - from).normalized())
		arena.hud.hit_marker(false)
		arena.earn(arena.per_head(100))

func blast(at: Vector3, reach: float) -> void:
	if adrift:
		for one in adrift.torn(at, at, reach + 0.5, false):
			tears(one, (one - at).normalized())

func tears(at: Vector3, way: Vector3) -> void:
	if leads():
		arena.to_spawn = maxi(arena.to_spawn - 1, 0)
	arena.burst(at, Arena.BLOOD, 110, 0.1)
	for look: String in ["4b5340", "7d2018", "39404a"]: # skin, flesh and cloth
		var bits: Variant = arena.burst(at, Color(look), 16, 0.17)
		bits.fastest = 7.0
		bits.life = 1.6
	arena.spray(at, way + Vector3.UP, 2.4)
	arena.spray(at, Vector3.UP - way * 0.5, 1.6)
	arena.play("headshot", at, randf_range(0.7, 0.9))

# Something of the player that nobody holds yet: the nearer leg first.
func finds_place(f: Faller) -> String:
	var side := (me.basis.inverse() * (f.at - me.position)).x
	for what: String in (["right", "left", "coat"] if side > 0 else ["left", "right", "coat"]):
		var who: Faller = places.get(what)
		if who == null or not is_instance_valid(who.e) or who.e.clutch != who:
			places[what] = f
			return what
	return ""

func leaves(f: Faller) -> void:
	for what: String in places.keys():
		if places[what] == f:
			places.erase(what)

# An enemy has got hold of the player.
func taken(f: Faller) -> void:
	shoved += (f.at - me.position).normalized() * 2.0

func clinging() -> Array:
	return places.values().filter(func(f: Faller) -> bool: return is_instance_valid(f.e) and f.mood == "clings" and f.still())

func keeps_apart(f: Faller, delta: float) -> void:
	var other: Faller = fallers[(Engine.get_physics_frames() + f.e.tag) % fallers.size()] if fallers else null # one other each step is enough
	if other and other != f and other.mood != "clings":
		var off := f.at - other.at
		if off.length() < 1.3:
			f.fast += off.normalized() * 14 * delta * fallers.size() / 4.0
	var s := adrift.nearest(f.at - Vector3.UP * 0.4, 0.5)
	if s:
		var out := (f.at - adrift.top_of(s))
		f.fast += (out.normalized() if out.length() > 0.1 else Vector3.UP) * 16 * delta

func hits_wall(at: Vector3, room: float) -> bool:
	return absf(at.x - middle.x) > Gutted.HALF.x - room or absf(at.z - middle.z) > Gutted.HALF.y - room

# An enemy meets the wall. What is left goes up with the wall.
func bursts(f: Faller) -> void:
	var e := f.e
	var out := ((middle - f.at) * FLAT).normalized()
	arena.play("body_wall", f.at)
	arena.play("masonry", f.at)
	arena.burst(f.at - out * 0.3, Arena.BLOOD, 90, 0.08)
	arena.spray(f.at, out + Vector3.UP, 1.6)
	f.fast = out * 3.0 + Vector3.UP * 14.0
	for i: int in [3, 5, 2, 4]:
		if randf() < 0.55 and not e.pieces[i].has("gone"):
			e.pop(i)
	if e.health > 0:
		e.hurt(e.health * 9)

# V: the boot into the face of an enemy who holds the player.
func hit() -> bool:
	var all := clinging()
	if all.is_empty() or me.fall.helpless():
		return false
	var ahead: Vector3 = -me.camera.global_basis.z
	all.sort_custom(func(a: Faller, b: Faller) -> bool: return (a.at - me.camera.global_position).normalized().dot(ahead) > (b.at - me.camera.global_position).normalized().dot(ahead))
	if me.blow < 0.35:
		return true
	me.blow = 0.0
	me.limbs.kicked = 0.0
	me.limbs.only_boot = true
	me.rattle(0.7)
	arena.play("boot_face", all[0].e.position)
	all[0].kicked()
	return true

# F: to the nearest slab, coffin or crate.
func use() -> void:
	var s := adrift.nearest(me.position, PULLS)
	if s and not me.is_on_floor():
		var to: Vector3 = adrift.top_of(s) + Vector3.UP * 0.5 - me.position
		drift = to.normalized() * clampf(to.length() * 3.0, 3.0, 8.0)
		adrift.push(s, -to.normalized() * 1.5)
		arena.play("lip_grab")
	else:
		arena.play("deny")

func let_go() -> void: # holds.gd: something stronger has the player. `steers` takes the player back
	pass

func still() -> bool:
	return how == "falls"

func pace() -> float:
	return 0.9

func says() -> String:
	if clinging():
		return "V kicks the enemy off"
	if t > FALLS - 4.2:
		return "Get something under your boots" if not under() else "Hold on"
	return WINGS if t > 1.5 and t < 7 else ""

func more() -> Array:
	return ["F pulls you to a slab, SPACE pushes you off"] if t > 3 and t < 7 or t > FALLS - 4.2 and not under() else []

# What the player will land on: {kind: soft or body}, or nothing.
func under() -> String:
	if adrift.nearest(me.position, 2.4, true):
		return "soft"
	for f in fallers:
		if is_instance_valid(f.e) and ((f.at - me.position) * FLAT).length() < 1.1 and f.at.y < me.position.y + 0.9 and f.at.y > me.position.y - 2.4:
			return "body"
	return ""

# With no health left up there the player is only limp for a moment, and nobody bites the player meanwhile. What the enemies have begun the roof can finish. Returns whether the player is up there.
func saves(from: Vector3) -> bool:
	if how != "falls":
		return false
	me.health = me.max_health * 3 / 20
	knocked += 1
	me.fall.hit("down", (me.position - from).normalized())
	me.fall.t = 1.9
	me.fall.pace = 3.2
	for f in fallers: # room to breathe, or the next bite would come at once
		if f.still() and f.at.distance_to(me.position) < 5:
			f.thrown((f.at - me.position).normalized() * 6.0)
			f.after = 3.5
	arena.play("last_blow")
	return true

# --- Through the roof ---

func lands() -> void:
	var soft := under()
	var share: float = LANDS.hard if not soft else LANDS[soft]
	var hurts := int(me.max_health * share)
	if me.health > me.max_health / 2.0 and knocked == 0: # never death from more than half of all health
		hurts = mini(hurts, me.health - 1)
	how = ""
	t = 0.0
	var down := spot.y - me.position.y + 2.4 # so far under the hole in the roof
	site.root.show()
	site.finish()
	arena.bits.tell("upwards", arena.city.sky.basis.y)
	arena.city.show()
	air.queue_free()
	me.holds.end("airborne")
	me.dragged = Vector3.ZERO
	arena.hush(wind)
	var aside := Vector3.ZERO
	if arena.coop: # not on top of each other
		aside = Vector3(1.6, 0, 0).rotated(Vector3.UP, arena.coop.net.me * TAU / 4)
		if arena.map.get(arena.cell_of(spot + aside), " ") != ".":
			aside = Vector3.ZERO
	smashes_in()
	brings_enemies(down)
	me.position = spot + aside + Vector3.UP * 2.2 # right through the hole
	me.velocity = Vector3.DOWN * 10
	var ahead: Vector3 = me.last.most_room(spot, -me.basis.z) # never with a wall right before the eyes
	me.rotation.y = atan2(-ahead.x, -ahead.z)
	me.camera.rotation.x = -0.1
	me.shown.clear()
	me.shown_was.clear()
	me.edge.yours()
	me.edge.lands = false
	me.shake = 2.0
	arena.play("roof_burst", null, 1.0, -2.0 if soft else 0.0)
	arena.play("roof_settle", me.position + me.basis.x * randf_range(-4, 4))
	arena.Sfx.stunned(arena.get_tree(), 0.6 if soft else 0.9)
	if soft: # on one knee, on top of what broke the fall
		me.fall.how = ""
		me.fall.lands(1.0, Vector3.ZERO)
	else:
		me.fall.crashes_in(-me.basis.z)
		me.fall.pace = 1.7 # the player still sees the roof burst, and then the player's eyes shut
	adrift.queue_free()
	gutted.queue_free()
	adrift = null
	gutted = null
	fallers.clear()
	places.clear()
	begins_again()
	if me.down: # a friend who lay on the floor before the fall
		me.get_up(me.max_health / 3)
	elif hurts > 0 and not me.god:
		me.health = maxi(me.health - hurts, 0)
		arena.hud.hurt_flash(0.0)
		if me.health <= 0:
			me.health = 1
			me.done_for(me.position + me.basis.z)

# The fight goes on down there: the enemies who are left, and nobody else.
func begins_again() -> void:
	for system: Node3D in [arena.debt, arena.rest]:
		system.process_mode = PROCESS_MODE_INHERIT
	arena.rest.settle()
	arena.debt.begin()
	arena.timer = 2.5
	settles()
	if arena.coop and leads():
		arena.coop.net.tell("landed", [arena.wave])
	arena.mason.due = Arena.Mason.AHEAD
	site = null
	arena.hud.waiting.clear()
	arena.hud.announce("WHAT IS LEFT OF FLOOR %d\n%s" % [arena.wave, "Kill the last of the dead" if arena.alive > 0 else "Nobody else got here"], true)

# Nobody else comes, and the last enemy still is the last enemy. A friend who has come during the fall hears of the landing from the leader.
func settles() -> void:
	arena.to_spawn = 0
	arena.waking = 0
	arena.rush.mood = "end"
	arena.rush.t = 0.0

# The hole in the roof, the crater, and what came down before the player.
func smashes_in() -> void:
	if arena.shell:
		arena.only_here(arena.shell.open_roof.bind(spot + Vector3.UP * Arena.WALL_H, 4.2))
	for i in 5:
		arena.dig(spot + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 5) * 1.8, 5.0)
	for i in 14:
		var at := spot + Vector3.FORWARD.rotated(Vector3.UP, i * 2.4) * (0.8 + i * 0.35)
		if arena.is_roof(at):
			dust(at, 60, 7.0)
	for i in 3:
		var smoke: Variant = arena.burst(spot + Vector3(randfn(0, 1.5), 0.8 + i, randfn(0, 1.5)), Color("9a9080"), 40, 0.15)
		smoke.smoke = true
		smoke.rough = true
		smoke.slowest = 0.5
		smoke.fastest = 4.0
		smoke.life = 2.4
		smoke.gravity = -0.4
	var fire := Arena.lamp_of(Color("ff8a3c"), 13.0, 5.0)
	arena.level.add_child(fire)
	fire.global_position = spot + Vector3(0, 3.0, 0)

# Slabs, coffins and beams will lie around the crater. What is solid only stands where all eight cells around are free, so no way is ever shut.
func wreckage() -> void:
	var rng := Arena.seeded(dice)
	var raw := Arena.matte(Color("57524a"))
	var steel := Arena.matte(Color("5a3826"))
	var wood := Arena.matte(Color("6a4526"))
	var all := []
	for k in 60: # rubble, nowhere higher than a boot
		var far := 5.0 * sqrt(rng.randf())
		var at := spot + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * far
		if arena.map.get(arena.cell_of(at), " ") == ".":
			var size := Vector3(rng.randf_range(0.15, 0.7), rng.randf_range(0.06, 0.22), rng.randf_range(0.15, 0.7))
			all.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2)), at + Vector3.UP * (size.y / 2 + 0.01)), size, [raw, raw, wood, steel][k % 4]])
	var cells := []
	for c: Vector2i in arena.map:
		var here: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * spot.y
		var far := ((here - spot) * FLAT).length()
		if far > 2.9 and far < 8 and not arena.Floors.kept_clear(c, arena.wave) and range(9).all(func(k: int) -> bool: return arena.map.get(c + Vector2i(k % 3 - 1, k / 3 - 1), " ") == "." and not arena.grid.is_point_solid(c + Vector2i(k % 3 - 1, k / 3 - 1))):
			cells.append(c)
	cells.sort()
	var solids := []
	var placed: Array[Vector2i] = []
	while cells and placed.size() < 7:
		var c: Vector2i = cells.pop_at(rng.randi() % cells.size())
		if placed.any(func(p: Vector2i) -> bool: return (p - c).length_squared() < 9): # and room between two of the pieces
			continue
		placed.append(c)
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * spot.y
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if placed.size() % 3 == 2: # a coffin, on end
			var size := Vector3(0.84, 1.7, 0.6)
			var tilt := turn * Basis(Vector3.RIGHT, 0.24)
			solids.append([Transform3D(tilt, at + Vector3.UP * 0.82), size, wood])
			all.append([Transform3D(tilt, at + Vector3.UP * 0.82 + tilt.z * 0.31), Vector3(0.1, 1.2, 0.05), Arena.matte(Color("3a2414"))])
			all.append([Transform3D(tilt, at + Vector3.UP * 1.1 + tilt.z * 0.31), Vector3(0.45, 0.1, 0.05), Arena.matte(Color("3a2414"))])
		else: # a piece of the broken floor, stuck in this one
			var size := Vector3(rng.randf_range(1.5, 1.9), rng.randf_range(1.5, 2.3), 0.42)
			var tilt := turn * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35)) * Basis(Vector3.BACK, rng.randf_range(-0.3, 0.3))
			solids.append([Transform3D(tilt, at + Vector3.UP * size.y * 0.42), size, raw])
			for k in 3:
				all.append([Transform3D(tilt * Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4)), at + Vector3.UP * size.y * 0.42 + tilt * Vector3((k - 1) * 0.5, size.y / 2 + 0.25, 0)), Vector3(0.04, 0.7, 0.04), steel])
		arena.in_the_way(at)
	var on := Node3D.new()
	arena.level.add_child(on)
	on.global_transform = Transform3D.IDENTITY
	var body := StaticBody3D.new()
	body.collision_layer = Arena.WORLD
	for b: Array in solids:
		var shape := Arena.box_shape(b[1])
		shape.transform = b[0]
		body.add_child(shape)
	on.add_child(body)
	Arena.batch(on, all + solids)

# Everybody who lived comes through the roof with the player, and so does an iron coffin. down: how far that is.
func brings_enemies(down: float) -> void:
	var here: Array[Vector3] = []
	for c: Vector2i in arena.map:
		var at: Vector3 = arena.cell_center(c.x, c.y) + Vector3.UP * spot.y
		var far := ((at - spot) * FLAT).length()
		if far > 2.2 and far < 9 and arena.map[c] == "." and not arena.grid.is_point_solid(c):
			here.append(at)
	here.shuffle()
	here.sort_custom(func(a: Vector3, b: Vector3) -> bool: return snappedf(a.distance_to(spot), 2.5) < snappedf(b.distance_to(spot), 2.5))
	if here.is_empty():
		here.append(spot)
	for coffin: Node3D in arena.get_tree().get_nodes_in_group("drones"): # an iron coffin that stood on the broken floor
		if coffin is Arena.Player.Kit.Mech and coffin.mood == "open":
			coffin.position = here.pop_at(here.size() / 2) if here.size() > 1 else here[0]
	if leads():
		for kind in heavy:
			var e: CharacterBody3D = arena.make_enemy(kind)
			e.position = here[-1]
			arena.game.add_child(e)
			arena.alive += 1
			if arena.coop:
				arena.coop.born(e, arena.coop.next_prey(), 0)
	var i := 0
	for e: Node in arena.get_tree().get_nodes_in_group("enemies"):
		if e.is_queued_for_deletion() or e.health <= 0 or not arena.is_ours(e):
			continue
		if e.clutch and e.parts.is_empty():
			e.clutch.let_go(false)
		else:
			Ragdoll.recovers_fully(e)
		e.ground = spot.y
		e.position = here[i % here.size()] + Vector3.UP * 1.1
		i += 1
		if e.kind in HUMAN:
			if i > LEFT:
				arena.hurl(e, Vector3.DOWN, 6.0, e.health * 9)
			else:
				arena.hurl(e, (e.position - spot).normalized() * 0.5 + Vector3.DOWN * 0.3, 5.0, e.max_health * randi_range(1, 4) / 10)
	for e: Node in arena.get_tree().get_nodes_in_group("bodies"):
		if e.parts and e.parts[0].global_position.y > spot.y + 6: # the dead rain down after the player
			for b: Variant in e.parts:
				if is_instance_valid(b):
					b.position.y += down + 1.5
					b.reset_physics_interpolation()
					b.linear_velocity = Vector3(0, -8, 0)
	for g: Node in arena.get_tree().get_nodes_in_group("gibs"):
		if g is RigidBody3D and g.global_position.y > spot.y + 6:
			g.queue_free()

# The player is on another floor (settle_in in arena.gd).
func moves_in() -> void:
	if not breaking:
		stops()

# The console, a new game, a player who falls some other way: everything here ends at once, and the enemies stand on the floor again.
func stops() -> void:
	if how == "":
		return
	var fell := how == "falls"
	how = ""
	t = 0.0
	for thing: Variant in [gutted, adrift, air, embers]: # the black cracks stay in a floor that holds
		Arena.rid(thing)
	gutted = null
	adrift = null
	embers = null
	arena.hush(wind)
	wind = null
	places.clear()
	if fell:
		arena.bits.tell("upwards", arena.city.sky.basis.y)
		arena.city.show()
		me.holds.end("airborne")
		me.dragged = Vector3.ZERO
		for f in fallers:
			if is_instance_valid(f.e) and f.e.clutch == f:
				f.let_go(false)
		for system: Node3D in [arena.debt, arena.rest]:
			system.process_mode = PROCESS_MODE_INHERIT
		if is_instance_valid(site) and is_instance_valid(site.root):
			site.root.show()
	fallers.clear()
	site = null
