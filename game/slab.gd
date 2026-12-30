extends Node3D
# The next floor as a weapon (issue 84, idea 2). On some open floors the next floor hangs over the fight from the beginning: a slab with girders and lamps, on four chains
# that end in glowing padlocks. The player shoots three locks, the slab comes down, and whatever isn't in the light under the hole of the stairs is crushed.
# arena.slab is the slab over the player's floor, or null.
#   arrives   the slab comes down out of the dark on the chains, and stops HIGH over the player
#   hangs     the fight, for as long as the player leaves the locks alone
#   falls     the third lock is gone: SLIPS seconds of slipping and screaming, then the free fall, FALLS seconds in all
#   down      the slab lies on the crushed floor. The player stands in the hole, and climbs out as soon as every enemy in the hole is dead
#   lowers    nobody broke three locks, and all enemies are dead: the same slab comes down slowly as the next floor (floor_cleared in arena.gd)
# What hangs there is only what the player sees from below (slab_look.gd). The real next floor stays with the mason until the slab lands, so the fight pays nothing for that floor.
# The next floor belongs 6 metres over this floor, and a slab that crushes has to lie on this floor. So in the moment of the blow nothing on this floor moves, but the
# player, and everybody in the hole, stands LIFT metres higher, on a new ground (`pit`) over the old floor. The old floor is out of sight below, and the dust hides the city.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Mason := preload("res://game/mason.gd")
const Look := preload("res://game/slab_look.gd")
const HIGH := 20.0 # metres from the player's floor to the top of the slab
const FROM := 34.0 # and so much higher the slab comes from
const LIFT := Arena.FLOOR_H - Look.DEEP
const ARRIVES := 6.0 # seconds
const NEEDS := 3 # locks
const TOUGH := 420.0 # what a lock takes, in points of damage
const HITS := [0.05, 0.5] # share of a lock that a shot takes, at least and at most
const SAGS := 0.4 # metres down with each broken lock
const LEANS := 0.03 # and radians
const SLIPS := 2.2
const FALLS := 3.6
const DROPS := 5.5 # metres the slab slips before the free fall
const SLOW := {high = 5.0, pace = 0.2, most = 900, deep = 0.45, sinks = 0.3} # a player alone sees the last metres slowly: from which height, how slowly, and how many real milliseconds at the very most. How deep all sound sinks meanwhile (0.5 is an octave), and in how many real seconds
const GRACE := 0.9 # metres beside the light where the player still gets in, by a hair
const LOWERS := 3.2
const CLIMB := 7 # steps out of the hole
const RESTS := 1.6 # seconds after the blow before anything else happens
const UP := 44.0 # how long the chains are
const SHINES := 42.0
const BEAM := 30.0 # how high over the player's floor the lamp hangs that makes the light
const CONE := 30.0 # degrees. Much wider than the hole, so the light is nearly as bright at the ends of the hole as in the middle
const NOBODY := 1 << 19 # a render layer that nothing is on

var arena: Node3D
var number := 0
var mood := "arrives"
var t := 0.0
var clock := 0.0
var well := Rect2() # the hole, in metres: the light on the ground
var middle := Vector3.ZERO # of the slab, on the player's floor
var load := Node3D.new() # what hangs: the slab
var umbrella: Node3D # what the rain takes for the slab
var plate: Node3D # the concrete, which gives way to the real floor
var chains: Array[Dictionary] = [] # lock, chain, body, at: on the slab, way, left, state, t
var gone: Array[int] = [] # which locks, one after another
var tasks: Array[Callable] = [] # what is still to be built, one thing in each step
var boxes := [] # for that
var high := HIGH + FROM # of the top of the slab over the player's floor
var from_high := HIGH
var lean := Vector3.ZERO
var lean_speed := Vector3.ZERO
var sink := 0.0 # how far the slab has sagged with the broken locks
var here := Transform3D() # where the slab is, and was a step ago
var was := Transform3D()
var site: Mason.Site # the real next floor, once the slab comes down
var pit: Node3D
var doomed: Array = [] # enemies under the slab that are still to be counted
var survivors: Array = [] # and the enemies who stood in the light
var crushed := 0
var beam := SpotLight3D.new()
var shaft: MeshInstance3D # and what the light looks like in the air
var slowed := 0 # since when the time goes slowly, in milliseconds, or 0
var rushes := false # and the slow motion has lasted long enough
var growl: Tween # how the sound sinks
var dusts := 4.0
var said := false
var waits := false # the leader has cleared the floor already, and here the blow is only a moment old
var unsure: Array = [] # enemies of the friends that looked crushed from here
var spent := 0 # microseconds of the last step

func _init() -> void:
	name = "slab"
	own(beam)
	add_child(beam)

# --- A floor begins (given in arena.gd) ---

static func comes(to: Node3D) -> void:
	if Floors.slabbed(to.tower_seed, to.wave) and not to.player.last.settled.has(to.wave):
		hang_up(to)

static func hang_up(to: Node3D) -> void:
	var s = new()
	s.arena = to
	s.number = to.wave
	s.well = Arena.stairwell(to.wave)
	to.slab = s
	to.game.add_child(s)

func _ready() -> void:
	position.y = Arena.floor_y(number)
	load.visible = false
	add_child(load)
	tasks = [draws, lists_plate, lists_below, lists_rest, hangs_chains, lights]

func _exit_tree() -> void:
	if slowed:
		quickens()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and slowed: # or the menu would be as slow as the fall
		quickens()

var cells := {}
var plan := {}
var area := Rect2i()
func draws() -> void:
	if not Floors.is_drawn(arena.tower_seed, number + 1):
		tasks.push_front(draws)
		return
	plan = Floors.generate(arena.tower_seed, number + 1)
	cells = Look.covers(plan, Floors.generate(arena.tower_seed, number), Arena.stairs_of(number).cells)
	area = Look.reach(cells)
	middle = Vector3(area.get_center().x, 0, area.get_center().y) * Arena.CELL

func lists_plate() -> void:
	plate = Node3D.new()
	load.add_child(plate)
	Arena.batch(plate, Look.plate(cells, middle))

func lists_below() -> void:
	boxes = Look.below(cells, area, middle, hash([arena.tower_seed, number, "slab"]))

func lists_rest() -> void:
	boxes.append_array(Look.rim(well, middle))
	for way: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
		var at := Look.corner(cells, way)
		var out := Vector3(way.x, 0, way.y).normalized()
		var end := Vector3(at.x, 0, at.y) - middle + out * Look.OUT
		boxes.append_array(Look.bracket(end, out))
		chains.append({at = end, way = out, left = 1.0, state = "holds", t = 0.0, jig = 0.0})
	var spots := chains.map(func(c: Dictionary) -> Vector3: return c.at * 0.62)
	spots.append_array([Vector3(well.position.x - 4, 0, well.get_center().y) - middle, Vector3(well.end.x + 4, 0, well.get_center().y) - middle])
	for spot: Vector3 in spots: # lamps under the girders, halfway to each corner and beside the hole
		var at := spot.snappedf(0.5)
		if cells.has(Vector2i(((at + middle) / Arena.CELL).floor().x, ((at + middle) / Arena.CELL).floor().z)):
			boxes.append_array(Look.lamp(at))
			var lamp := OmniLight3D.new()
			lamp.position = at + Vector3.DOWN * (Look.DEEP + 0.9)
			lamp.light_color = Color("ffb35a")
			lamp.light_energy = 10.0
			lamp.omni_range = 17.0
			own(lamp)
			load.add_child(lamp)

func hangs_chains() -> void:
	Arena.batch(load, boxes)
	boxes = []
	for k in chains.size():
		var c := chains[k]
		c.chain = Look.chain(UP)
		add_child(c.chain)
		c.lock = Node3D.new()
		Arena.batch(c.lock, Look.lock())
		Arena.shadeless(c.lock)
		c.lock.scale = Vector3.ONE * Look.LOCKS
		var shine := OmniLight3D.new()
		shine.light_color = Look.HOT
		shine.light_energy = 2.5
		shine.omni_range = 7.0
		shine.position.y = -0.4
		own(shine)
		c.lock.add_child(shine)
		add_child(c.lock)
		c.body = StaticBody3D.new()
		c.body.collision_layer = Arena.WORLD
		c.body.set_meta("lock", k)
		for part: Array in [[Vector3(0, 0.1, 0), Vector3(2.3, 2.7, 2.3)], [Vector3(0, 6, 0), Vector3(0.8, 10, 0.8)]]:
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = part[1]
			shape.position = part[0]
			c.body.add_child(shape)
		add_child(c.body)
	var stops := StaticBody3D.new() # shots end at the slab
	stops.name = "stops"
	stops.collision_layer = Arena.WORLD
	for r: Rect2i in Arena.pieces(cells, ".o", 99):
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(r.size.x * Arena.CELL, 1.2, r.size.y * Arena.CELL)
		shape.position = Vector3(r.position.x + r.size.x / 2.0, 0, r.position.y + r.size.y / 2.0) * Arena.CELL - middle + Vector3.DOWN * 0.9
		stops.add_child(shape)
	load.add_child(stops)
	umbrella = arena.city.Rain.roof(cells.keys(), 13.0) # the rain looks no higher than that, and falls only through the hole and past the slab
	add_child(umbrella)

# The light that falls through the hole: a lamp high over the slab, with a picture before the lamp that has the shape of the hole.
func lights() -> void:
	beam.position = Vector3(well.get_center().x, BEAM, well.get_center().y)
	beam.basis = Basis(Vector3.RIGHT, -PI / 2)
	beam.light_color = Look.PALE
	beam.light_energy = 0.0
	beam.light_volumetric_fog_energy = 0.0 # fog knows nothing of the picture
	beam.light_specular = 0.2
	beam.spot_range = BEAM * 1.7
	beam.spot_attenuation = 0.35
	beam.spot_angle = CONE
	beam.light_projector = Look.picture(well.size / (2 * BEAM * tan(deg_to_rad(CONE))))
	beam.shadow_enabled = true # or the engine puts the picture in the wrong place: the light was a stripe down the middle of the screen
	beam.shadow_caster_mask = NOBODY # but nothing throws a shadow, so nothing has to be drawn again while the slab sways
	shaft = Look.shaft(well.size)
	shaft.position = Vector3(well.get_center().x, 0, well.get_center().y)
	add_child(shaft)

# A lamp that arena.gd leaves alone (shade): no shadows, and no fading far off.
func own(lamp: Light3D) -> void:
	lamp.light_cull_mask &= ~NOBODY
	lamp.shadow_enabled = false

# --- Every step ---

func _physics_process(delta: float) -> void:
	if arena.over:
		if slowed:
			quickens()
		return
	clock += delta
	var began := Time.get_ticks_usec()
	works(delta)
	spent = Time.get_ticks_usec() - began

func works(delta: float) -> void:
	if tasks:
		(tasks.pop_front() as Callable).call()
		if not tasks:
			here = place()
			was = here
			load.show()
			for k: Variant in arena.player.last.returns.get("slab", []): # the player fell from here, and is back: the broken locks stay broken
				if gone.size() < NEEDS - 1:
					gone.append(k)
					chains[k].merge({state = "gone", left = 0.0}, true)
					chains[k].body.collision_layer = 0
					chains[k].chain.hide()
					chains[k].lock.hide()
		return
	t += delta
	counts()
	if waits and lets_go():
		arena.floor_cleared()
	match mood:
		"arrives":
			high = HIGH + FROM * (1 - smoothstep(0, ARRIVES, t)) ** 1.6
			beam.light_energy = SHINES * smoothstep(ARRIVES * 0.5, ARRIVES, t)
			if t - delta < 0.1 and t >= 0.1:
				arena.play("groan_steel", over_you(16), 0.6)
			if t >= ARRIVES:
				mood = "hangs"
				t = 0.0
				arena.play("brake_seats", over_you(14), 0.7, 4)
				shakes(0.5)
				sheds(10)
				explains()
		"hangs":
			hangs(delta)
		"falls":
			falls(delta)
		"down":
			for e: Variant in unsure if t > RESTS else []: # the friend who had this enemy is down, and the enemy hunts this player now
				if is_instance_valid(e) and e.is_in_group("enemies") and arena.is_ours(e) and e not in doomed:
					doomed.append(e)
			if unsure and not doomed and t > RESTS + 1.5:
				finds_friends_enemies()
			if Engine.get_physics_frames() % 15 == 0:
				clears_below()
				if t > 15 and not arena.next and not arena.get_tree().get_node_count_in_group("enemies") and not arena.player.last.how and (not arena.coop or arena.coop.leads()): # whatever the floor still waits for lies under the slab
					arena.awe = 0.0
					arena.carriers.clear()
					arena.rest.settle()
					arena.floor_cleared()
			arena.memory.turned_down = [] # what the coffins in the hole have shown lies nowhere on the floor below
		"lowers":
			lowers()
	var to := Vector3.ZERO
	for k in gone:
		to += chains[k].way * LEANS
	if mood == "falls":
		to = to * (1 + t * 0.4) * (1 - smoothstep(SLIPS - 0.6, SLIPS + 0.7, t))
	elif mood in ["down", "lowers"]:
		to = Vector3.ZERO
	lean_speed += ((to - lean) * 26 - lean_speed * 2.4) * delta
	lean += lean_speed * delta
	if mood in ["down", "lowers"]:
		lean = lean.move_toward(Vector3.ZERO, delta * 0.2) if mood == "lowers" else Vector3.ZERO
	sink = lerpf(sink, gone.size() * SAGS, 1 - exp(-delta * 9))
	was = here
	here = place()
	for c in chains:
		moves_chain(c, delta)

# Where the slab is now, over the player's floor. Hanging there the slab sways a little.
func place() -> Transform3D:
	var tilt := lean
	var at := middle + Vector3.UP * (high - (sink if mood in ["arrives", "hangs"] else 0.0))
	if mood in ["arrives", "hangs"]:
		at += Vector3(sin(clock * 0.41), 0, cos(clock * 0.33)) * 0.16
		tilt += Vector3(sin(clock * 0.37), 0, cos(clock * 0.47)) * 0.004
	return Transform3D(Basis(Vector3.FORWARD, tilt.x) * Basis(Vector3.RIGHT, tilt.z), at)

func _process(_delta: float) -> void:
	if tasks or not is_instance_valid(load) or load.get_parent() != self:
		return
	if slowed and Time.get_ticks_msec() - slowed > SLOW.most:
		rushes = true # or the next step would slow the time down once more, and the sound would jump up and sink again right before the blow
		quickens()
	load.transform = was.interpolate_with(here, Engine.get_physics_interpolation_fraction())
	shaft.visible = beam.light_energy > 1 and mood != "down"
	umbrella.visible = high > 15 and high < HIGH + 12
	shaft.scale.y = maxf(load.position.y - Look.DEEP, 0.1)
	for c in chains:
		var at: Vector3 = load.transform * (c.at as Vector3)
		if c.state == "holds":
			c.chain.position = at + Vector3.DOWN * 1.1
			c.lock.position = at + Vector3.DOWN * Look.LOCK + Vector3(sin(clock * 47), 0, cos(clock * 53)) * 0.09 * c.jig
			c.lock.rotation = Vector3(sin(clock * 0.9 + c.at.x) * 0.06, clock * 0.05 + c.at.z, sin(clock * 31) * 0.2 * c.jig)

func moves_chain(c: Dictionary, delta: float) -> void:
	c.jig = maxf(c.jig - delta * 2.2, 0.0)
	c.t += delta
	if c.state == "holds":
		c.body.position = here * (c.at as Vector3) + Vector3.DOWN * Look.LOCK
	elif c.state == "flies": # the chain whips up into the dark
		c.chain.position += (Vector3.UP * (3 + c.t * 26) + c.way * 5 * sin(c.t * 7)) * delta
		c.chain.rotation = Vector3(sin(c.t * 6), 0, cos(c.t * 5)) * 0.22 * minf(c.t, 1)
		if c.t > 2.6:
			c.state = "gone"
			c.chain.hide()

func hangs(delta: float) -> void:
	dusts -= delta
	if dusts < 0: # the slab never lets anybody forget the slab
		dusts = randf_range(3.0, 7.0) / (1 + gone.size())
		sheds(3 + gone.size() * 3)
		if randf() < 0.4:
			arena.play("strain", over_you(15), randf_range(0.7, 0.9), 2)

func over_you(far: float) -> Vector3:
	return arena.player.position + Vector3.UP * far

func shakes(much: float) -> void:
	arena.player.shake = maxf(arena.player.shake, much)

# Dust and crumbs fall out of the slab, around the player.
func sheds(many: int) -> void:
	for i in many:
		var at: Vector3 = arena.player.position + Vector3(randf_range(-11, 11), 0, randf_range(-11, 11))
		at.y = position.y + here.origin.y - Look.DEEP
		var b = arena.burst(at, Color("8a8071"), 16, 0.07)
		b.direction = Vector3.DOWN
		b.spread = 40
		b.fastest = 3.0
		b.slowest = 0.5
		b.life = 2.2
		b.smallest = 0.3

func explains() -> void:
	if said or arena.hud.learnt("slab") > 1:
		return
	said = true
	arena.hud.announce("THE NEXT FLOOR HANGS ON CHAINS\nShoot three locks, and run to the light")

# --- The locks ---

# A shot that the player aimed has hit something.
func shot(what: Object, at: Vector3, damage: float) -> void:
	if is_instance_valid(what) and what.has_meta("lock"):
		strain(what.get_meta("lock"), clampf(damage / TOUGH, HITS[0], HITS[1]), at)

# An explosion.
func shock(at: Vector3, reach: float, share: float) -> void:
	for k in chains.size():
		if not tasks and chains[k].state == "holds" and chains[k].body.global_position.distance_to(at) < reach + 0.8:
			strain(k, share * HITS[1], chains[k].body.global_position)

func strain(k: int, share: float, at: Vector3) -> void:
	var c := chains[k]
	var sparks = arena.burst(at, Color("ffc060"), 30, 0.05)
	sparks.shine = 3.0
	sparks.fastest = 9.0
	c.jig = 1.0
	arena.play("ding", at, 0.7 + c.left * 0.4, 5)
	if c.state != "holds" or mood != "hangs":
		return
	c.left -= share
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("lock", [number, k, float(share)])
	if c.left < 0.4:
		arena.play("link_tight", at, 0.8, 4)
	if c.left <= 0 and (not arena.coop or arena.coop.leads()):
		breaks(k)

# The lock is gone: that corner drops a hand's breadth, and with the last lock but one the slab comes loose.
func breaks(k: int) -> void:
	var c := chains[k]
	if c.state != "holds" or mood != "hangs":
		return
	if arena.coop and arena.coop.leads(): # also when a friend shot the lock
		arena.coop.net.tell("lock_goes", [number, k])
	c.state = "flies"
	c.t = 0.0
	c.left = 0.0
	c.body.collision_layer = 0
	gone.append(k)
	arena.hud.learn.call("slab")
	var at: Vector3 = c.lock.global_position
	var drop: Tween = c.lock.create_tween().set_parallel() # the lock drops like a stone
	drop.tween_property(c.lock, "position:y", 0.3, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_property(c.lock, "rotation", Vector3(5, 3, 8), 1.7)
	drop.chain().tween_callback(func() -> void:
		c.lock.hide()
		arena.play("masonry", c.lock.global_position, 0.8))
	for n in 3:
		var sparks = arena.burst(at + Vector3.UP * n, Color("ffd070"), 44, 0.06)
		sparks.shine = 4.0
		sparks.fastest = 15.0
	arena.play("shackle_burst", at, 0.8, 6)
	arena.play("corner_gives", over_you(9), 0.8, 4)
	arena.play("groan_steel", over_you(12), 0.8, 4)
	lean_speed += c.way * 0.12
	shakes(1.4)
	sheds(16)
	var me: CharacterBody3D = arena.player
	me.neck.speed += Vector3(1.2, 0, randf_range(-2, 2))
	if gone.size() >= NEEDS:
		comes_loose()
	else:
		var left := NEEDS - gone.size()
		arena.hud.announce("%s\nThen the floor comes down" % ("ONE MORE LOCK" if left == 1 else "TWO MORE LOCKS"), true)
		stares(1.1)

# For the console and the tests: the slab hangs there at once, with so many locks gone.
func cheat(many: int) -> String:
	while tasks:
		_physics_process(0.0)
	if mood == "arrives":
		t = maxf(t, ARRIVES - 0.02)
		_physics_process(0.02)
	for k in clampi(many, 0, NEEDS):
		if mood == "hangs" and gone.size() < NEEDS:
			breaks((gone[-1] + 1) % 4 if gone else 0)
	return "The slab hangs over the player" if mood == "hangs" else "The slab comes down: run to the light" if mood == "falls" else "The slab is down already"

# Every enemy stops and looks up.
func stares(secs: float) -> void:
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if arena.is_ours(e) and e.harks <= 0.05:
			e.hark(secs)

# --- The slab comes down ---

func is_falling() -> bool:
	return mood == "falls"

# Whether the slab has crushed this floor.
func is_down() -> bool:
	return mood == "down"

# One big moment at a time (stage.gd).
func is_on() -> bool:
	return mood == "falls" or mood == "down" and not arena.next

# Whether the floor may be cleared: not while the slab is on the way.
func lets_go() -> bool:
	var free := mood != "falls" and not (mood == "down" and (t < RESTS or doomed))
	waits = not free and arena.coop != null and not arena.coop.leads()
	return free

func comes_loose() -> void:
	mood = "falls"
	t = 0.0
	from_high = high - sink
	sink = 0.0
	site = arena.mason.above(Floors.picked.get(number + 1, {}))
	site.root.position.y = Arena.floor_y(number + 1) + 400 # out of everybody's way until the blow
	site.root.hide()
	site.rests = false
	site.place(2.4)
	Arena.shadeless(load) # or all lamps of the floor would draw all shadows anew in every frame of the fall
	arena.hud.announce("RUN TO THE LIGHT\nEverything else gets crushed", true)
	arena.play("groan_steel", over_you(8), 0.5, 8)
	arena.play("topple", over_you(10), 0.6, 5)
	stares(FALLS + 0.5)

func height(at: float) -> float:
	var low := from_high - DROPS
	if at < SLIPS: # the last chain runs through the drum, and catches again and again
		var u := at / SLIPS
		return from_high - DROPS * (0.35 * smoothstep(0.0, 0.12, u) + 0.65 * u * u) - 0.35 * absf(sin(at * 9)) * (1 - u)
	var u := (at - SLIPS) / (FALLS - SLIPS)
	return maxf(low - (low - Look.DEEP) * u * u, Look.DEEP)

func falls(delta: float) -> void:
	arena.timer = maxf(arena.timer, 1.0) # nobody else comes
	high = height(t)
	stares(0.4)
	shakes(0.5 + t * 0.35)
	if int(t * 5) != int((t - delta) * 5):
		sheds(6)
	for at: float in [0.7, 1.4]:
		if t - delta < at and t >= at:
			arena.play("drum_slips", over_you(9), 0.7, 5)
	if t - delta < SLIPS and t >= SLIPS:
		for c in chains:
			if c.state == "holds":
				c.state = "flies"
				c.t = 0.0
				c.lock.hide()
		arena.play("front_tear", over_you(7), 0.55, 8)
		arena.play("shackle_burst", over_you(9), 0.6, 6)
	if high < SLOW.high and not slowed and not rushes and not arena.coop and t < FALLS:
		slows()
	if high < SLOW.high:
		arena.album.sees("slab", 130, "THE NEXT FLOOR COMES DOWN")
	flattens()
	if t >= FALLS:
		blow()

# All sound sinks into a growl together with the world, but only by a good octave: as slow as the world, a sound would be more than two octaves deeper, and a laptop would play nothing at all.
func slows() -> void:
	slowed = Time.get_ticks_msec()
	Engine.time_scale = SLOW.pace
	growl = create_tween().set_ignore_time_scale()
	growl.tween_property(AudioServer, "playback_speed_scale", SLOW.deep, SLOW.sinks)

# The only way back, for the time and for the sound, whatever happens in between.
func quickens() -> void:
	if growl:
		growl.kill()
	slowed = 0
	Engine.time_scale = 1.0
	AudioServer.playback_speed_scale = 1.0

func safe_place() -> Vector3:
	return Vector3(well.get_center().x, position.y + 1.2, well.get_center().y)

# The lock nearest to where the player looks, or null.
func next_lock() -> Variant:
	var best: Variant = null
	var most := -INF
	for c in chains if mood == "hangs" and not tasks else []:
		var way: float = arena.player.camera.global_position.direction_to(c.body.global_position).dot(-arena.player.camera.global_basis.z)
		if c.state == "holds" and way > most:
			most = way
			best = c.body.global_position
	return best

# Whether that place is under the hole.
func in_light(at: Vector3, beside := 0.0) -> bool:
	return well.grow(beside).has_point(Vector2(at.x, at.z))

# The girders are on the heads: every enemy under the girders is pressed down.
func flattens() -> void:
	var low := high - Look.DEEP
	if low > 2.1:
		return
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if not in_light(e.position) and not e.parts and (e.scale == Vector3.ONE or e.process_mode == PROCESS_MODE_DISABLED) and absf(e.position.y - position.y) < 2.5:
			e.process_mode = PROCESS_MODE_DISABLED # nobody walks away from under there, and a flat body is nothing for the physics
			e.scale = Vector3(1.25, clampf(low / 2.1, 0.15, 1.0), 1.25)
			if randf() < 0.3:
				arena.only_here(arena.burst.bind(e.position + Vector3.UP * maxf(low * 0.8, 0.2), Color("8a0a0a"), 14, 0.07))

# --- The blow ---

func blow() -> void:
	quickens()
	mood = "down"
	t = 0.0
	high = Arena.FLOOR_H # over the old floor, for everybody who stands in the hole now
	lean = Vector3.ZERO
	lean_speed = Vector3.ZERO
	var under := []
	var with_you := []
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if in_light(e.position, -0.35) and absf(e.position.y - position.y) < 3:
			with_you.append(e)
		else:
			under.append(e)
	var me: CharacterBody3D = arena.player
	if me.edge.how and me.edge.how != "falls" and not in_light(me.position): # the slab hits the hand that holds the edge
		me.edge.lets_go()
	var falls_past: bool = me.edge.how == "falls" or me.last.how == "falls" # past the windows, where no slab comes
	var saved := in_light(me.position) and not falls_past # the player's body waits on the roof during the fall, and nothing may move the body
	if not saved and not falls_past and (in_light(me.position, GRACE) or me.god): # by a hair
		var inside := well.grow(-0.55)
		me.position = Vector3(clampf(me.position.x, inside.position.x, inside.end.x), me.position.y, clampf(me.position.z, inside.position.y, inside.end.y))
		saved = true
	lands()
	for e: Node3D in with_you:
		e.position.y += LIFT
		e.ground += LIFT
	var lie_there := arena.get_tree().get_nodes_in_group("gibs") # and everything dead in the light
	for e: Node3D in arena.get_tree().get_nodes_in_group("bodies"):
		lie_there.append_array(e.parts if e.parts else [e])
	for thing: Node3D in lie_there:
		if in_light(thing.position) and absf(thing.position.y - position.y) < 3:
			thing.position.y += LIFT
			thing.reset_physics_interpolation()
	for e: Node3D in arena.get_tree().get_nodes_in_group("allies"): # the player's friendly zombies are crushed like everybody, or stand in the light
		if in_light(e.position):
			e.position.y += LIFT
			e.ground += LIFT
		elif arena.is_ours(e) and e.feud:
			e.feud.falls()
	if saved:
		rises(me.position)
	for e: Node3D in under: # out of sight at once, and counted one after another
		if e.position.distance_to(me.position - Vector3.UP * LIFT) < 9:
			spurts(e.position)
		e.hide()
		e.process_mode = PROCESS_MODE_DISABLED
		doomed.append(e)
	arena.to_spawn = 0
	arena.waking = 0
	arena.rare.clear()
	survivors = with_you
	arena.rush.elsewhere()
	arena.rest.settle()
	arena.carriers.clear()
	arena.horde.ends()
	for rope: RefCounted in arena.ropes.all: # what a rope is tied to lies under the slab
		rope.snaps()
	for e: Node in arena.get_tree().get_nodes_in_group("bowing"):
		e.queue_free()
	for thing: Node in arena.get_tree().get_nodes_in_group("drones"): # the iron coffin that waited for the player is scrap now
		if thing is Arena.Player.Kit.Mech and not thing.worn() and not in_light(thing.position):
			thing.queue_free()
	arena.timer = RESTS
	bangs()
	for what: Array in [["jets", []], ["dust", []], ["pokes_out", [mini(under.size(), 11)]]]: # one after another, because all at once are too much for one step
		arena.later.append([get_instance_id(), what[0], what[1]])
	if not saved and not falls_past:
		crushes_you()

# The player stands on the new ground over the old floor. What the player sees on the way there is nothing: the view goes along.
func rises(at: Vector3) -> void:
	var me: CharacterBody3D = arena.player
	me.position = Vector3(at.x, position.y + LIFT + 0.03, at.z)
	me.velocity = Vector3.ZERO
	me.shown.clear()
	me.shown_was.clear()

# The slab is the next floor from now on, and the old floor is out of sight below.
func lands() -> void:
	if not site.solid:
		site.finish(false)
	site.root.position.y = Arena.floor_y(number + 1)
	site.root.show()
	site.rests = true
	here = Transform3D(Basis(), middle + Vector3.UP * Arena.FLOOR_H)
	was = here
	load.transform = here
	plate.hide()
	load.get_node("stops").process_mode = PROCESS_MODE_DISABLED
	for lamp: Node in load.get_children():
		if lamp is OmniLight3D:
			lamp.hide()
	arena.level.hide()
	var machine: Node = arena.press_stand()
	if machine: # with the player's gun in the machine, the player has the gun back
		machine.close_down()
	for s: Node in arena.get_tree().get_nodes_in_group("shops") + arena.get_tree().get_nodes_in_group("pickups"):
		if arena.level.is_ancestor_of(s):
			s.remove_from_group("shops")
			s.remove_from_group("pickups")
	pit = Node3D.new()
	add_child(pit)
	var c := well.get_center()
	var mat: Material = Mason.site_of(arena.level).ground if Mason.site_of(arena.level) else arena.builder.ground_of(number)
	Arena.box(pit, Vector3(c.x, LIFT - 0.25, c.y), Vector3(well.size.x + 2, 0.5, well.size.y + 2), mat)
	for way: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: # nobody crawls under the girders
		var out := c + way * (well.size / 2 + Vector2.ONE * 0.5)
		Arena.box(pit, Vector3(out.x, LIFT + Look.DEEP / 2 - 0.3, out.y), Vector3(1.0 if way.x else well.size.x + 2, Look.DEEP - 0.6, 1.0 if way.y else well.size.y + 2), null)
	for at: Vector2i in arena.map: # if the player ever comes back to this floor, the crates are broken
		if arena.map[at] == "c":
			arena.map[at] = "."
	arena.city.raise_to(position.y + LIFT, Arena.ground_plan(arena.tower_seed, number + 1, 99))

# Nobody stays under the slab. The player may come back with the hook, and stands on the slab then. An enemy that dug down in the hole comes up in the hole again, and whatever else
# climbs onto the old floor is crushed.
func clears_below() -> void:
	var me: CharacterBody3D = arena.player
	if not me.edge.how and not me.last.how and not in_light(me.position) and me.position.y < position.y + LIFT - 0.5 and me.position.y > position.y - 3:
		var best := safe_place() if arena.next else Vector3.INF # the floor is cleared already: into the hole, where the coffins are
		for at: Vector2i in plan if not arena.next else {}:
			var spot: Vector3 = arena.cell_center(at.x, at.y) + Vector3.UP * (Arena.floor_y(number + 1) + 0.05)
			if plan[at] == "." and spot.distance_to(me.position) < best.distance_to(me.position):
				best = spot
		rises(best)
		if not arena.next:
			me.position.y = best.y
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e in doomed or e.goes_down or e.process_mode == PROCESS_MODE_DISABLED or not arena.is_ours(e):
			continue
		if e.position.y > position.y + LIFT - 1 and (e.parts or in_light(e.position, 0.6) or e.position.y > position.y + Arena.FLOOR_H - 0.7): # in the hole, or on top. Anywhere else would be inside the slab
			continue
		if e in survivors:
			e.unearth()
			e.ground = position.y + LIFT
			e.position = Vector3(well.get_center().x + randf_range(-1, 1), e.ground + 0.05, well.get_center().y + randf_range(-4, 4))
		elif e.position.y > position.y - 1.5:
			e.hide()
			e.process_mode = PROCESS_MODE_DISABLED
			doomed.append(e)

# What everybody sees and hears of the blow.
func bangs() -> void:
	var me: CharacterBody3D = arena.player
	arena.hud.banner_stays = minf(arena.hud.banner_stays, arena.hud.banner_time) # the blow knocks the letters down
	me.shake = maxf(me.shake, 3.0)
	me.body.speed += Vector3.DOWN * 3.5
	me.neck.speed += Vector3(-4, 0, randf_range(-4, 4))
	arena.play("wreck", null, 0.5, 9)
	arena.play("masonry", me.position, 0.5, 6)
	arena.play("rumble", null, 0.5, 6)
	arena.play("flatten", me.position, 0.6, 8)

# Dust and blood out of the crack all around the hole.
func jets() -> void:
	var ground := position.y + LIFT
	for i in 26:
		var along := randf() * 4
		var side := int(along)
		var way: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][side]
		var at := well.get_center() + way * well.size / 2 + Vector2(absf(way.y), absf(way.x)) * well.size * (along - side - 0.5)
		var out := Vector3(-way.x, 0.25, -way.y)
		for red in 2:
			var b = arena.burst(Vector3(at.x, ground + 0.12, at.y), Color("8a8071") if not red else Color("7a0808"), 24 if not red else 30, 0.13 if not red else 0.07)
			b.direction = out
			b.spread = 38
			b.slowest = 1.0
			b.fastest = 7.0 if not red else 9.0
			b.damping = 3.0 if not red else 0.5
			b.life = 1.6
			b.smallest = 0.3
		if i % 3 == 0:
			spurts(Vector3(at.x, ground, at.y) - Vector3(out.x, 0, out.z) * 0.1 - Vector3.UP * LIFT)

# A wall of dust all around the hole, and over the edges of the tower.
func dust() -> void:
	var ground := position.y + LIFT
	for i in 30:
		var a := i * TAU / 30
		var b = arena.burst(Vector3(well.get_center().x + cos(a) * (well.size.x / 2 + 0.7), ground + randf_range(0.2, 2.2), well.get_center().y + sin(a) * (well.size.y / 2 + 0.7)), Color("8a8071").darkened(randf() * 0.4), 34, 0.11)
		b.direction = Vector3(cos(a), 0.7, sin(a))
		b.spread = 50
		b.slowest = 0.5
		b.fastest = 8.0
		b.damping = 2.5
		b.gravity = -0.7
		b.smallest = 0.2
		b.life = 3.6
	var hole: Rect2i = Arena.stairs_of(number).cells
	var brink := []
	for at: Vector2i in cells:
		for way: Vector2i in Floors.WAYS:
			if not cells.has(at + way) and not hole.has_point(at + way):
				brink.append([at, way])
	brink.shuffle()
	for i in mini(brink.size(), 42): # as high as a house, or the player in the hole sees nothing
		var way: Vector2i = brink[i][1]
		var at := (Vector2(brink[i][0]) + Vector2.ONE * 0.5 + Vector2(way) * 0.6) * Arena.CELL
		var red := i % 3 == 0
		var b = arena.burst(Vector3(at.x, ground + 0.5, at.y), Color("7a0808") if red else Color("8a8071").darkened(randf() * 0.4), 34, 0.16 if red else 0.36)
		b.direction = Vector3(way.x * 0.45, 1.0, way.y * 0.45)
		b.spread = 34
		b.fastest = 17
		b.slowest = 5
		b.damping = 1.5
		b.gravity = -9 if red else -4
		b.smallest = 0.3
		b.life = 3.0

# The hands of the crushed stick out from under the girders, and jerk for a while. One hand in each step.
func pokes_out(many: int) -> void:
	if many > 1:
		arena.later.append([get_instance_id(), "pokes_out", [many - 1]])
	if many <= 0:
		return
	var side := randi() % 4
	var way: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN][side]
	var at := well.get_center() + way * well.size / 2 + Vector2(absf(way.y), absf(way.x)) * well.size * randf_range(-0.42, 0.42)
	var into := Vector3(-way.x, randf_range(-0.05, 0.25), -way.y).rotated(Vector3.UP, randf_range(-0.6, 0.6)).normalized()
	var claw := MeshInstance3D.new()
	var look: int = randi() % arena.Bodies.LOOKS
	claw.mesh = arena.Bodies.model("walker", look, "hand%d" % (many % 2)).mesh
	claw.material_override = Arena.flesh
	pit.add_child(claw)
	claw.basis = arena.rush.faces(into, 0.0) * Basis(Vector3.UP, randf() * TAU)
	arena.rush.shoulders(claw, look, many % 2, -into)
	claw.scale = Vector3.ONE * 1.3
	claw.position = Vector3(at.x, LIFT + randf_range(0.12, 0.3), at.y) + into * randf_range(0.15, 0.4)
	var jerks := claw.create_tween()
	for k in 7:
		jerks.tween_property(claw, "rotation", claw.rotation + Vector3(randfn(0, 0.25), randfn(0, 0.25), randfn(0, 0.25)), randf_range(0.05, 0.12)).set_delay(randf_range(0.1, 0.8) + k * 0.12)

# An enemy is crushed there: blood shoots out of the crack into the hole.
func spurts(at: Vector3) -> void:
	var to := Vector3(clampf(at.x, well.position.x, well.end.x), position.y + LIFT + 0.15, clampf(at.z, well.position.y, well.end.y))
	var way := Vector3(well.get_center().x - to.x, 0.6, well.get_center().y - to.z).normalized()
	arena.only_here(arena.spray.bind(to, way, randf_range(1.4, 2.6)))

# Nobody saw the light in time.
func crushes_you() -> void:
	var me: CharacterBody3D = arena.player
	arena.Epitaph.hit_by = arena.Epitaph.CRUSHED
	if me.edge.how:
		me.edge.ends()
	me.health = 0
	arena.spray(me.position + Vector3.UP, Vector3.UP, 3.0)
	if arena.coop and arena.coop.net.others(): # the friends find what is left on top, beside the hole
		var s := Arena.stairs_of(number)
		var out := Vector2(well.get_center().x, well.position.y - 1.4 if s.up < 0 else well.end.y + 1.4)
		rises(Vector3(out.x, 0, out.y))
		me.position.y = Arena.floor_y(number + 1) + 0.05
		me.down = true
		arena.Epitaph.falls(arena)
		me.lose_sodas()
		me.fall.knock_down(Vector3(0, 0, -s.up))
		arena.play("down")
		return
	me.camera.position.y = 0.25 - me.EYES
	me.camera.rotation.z = 1.2
	me.fall.lids = 0.0 # there is nothing to see down there
	arena.game_over()

# The dead under the slab are counted and paid, a few in each step.
func counts() -> void:
	for i in mini(2, doomed.size()) if Engine.get_physics_frames() % 4 == 0 else 0:
		var e: Variant = doomed.pop_front()
		if not is_instance_valid(e) or not e.is_in_group("enemies"):
			continue
		if not arena.is_ours(e): # the friend whose enemy this is says so, but everybody is paid
			arena.pay(e, e.points)
			e.points = 0
			crushed += 1
			unsure.append(e)
			continue
		crushed += int(e not in unsure)
		e.health = 0
		e.remove_from_group("enemies")
		arena.enemy_died(e)
		arena.mason.rubble.append(e)

# An enemy that a friend saw in the light, and this player didn't, is still there.
func finds_friends_enemies() -> void:
	for e: Variant in unsure:
		if is_instance_valid(e) and e.is_in_group("enemies") and e.health > 0:
			e.scale = Vector3.ONE
			e.process_mode = PROCESS_MODE_INHERIT
			e.show()
		elif is_instance_valid(e) and not e.is_queued_for_deletion():
			arena.mason.clear_body(e)
	unsure.clear()

# --- With friends (coop.gd) ---

const MOODS := ["arrives", "hangs", "falls", "down"]

# For a friend who comes in the middle.
func about() -> Array:
	return [MOODS.find(mood), float(t), chains.map(func(c: Dictionary) -> float: return float(c.left)), gone.duplicate()]

# The player joins friends: the slab hangs, falls or lies here as for the friends. v: about(), or nothing if no slab is there.
static func joins(to: Node3D, v: Array) -> void:
	if not to.Coop.fits(v, [TYPE_INT, TYPE_FLOAT, TYPE_ARRAY, TYPE_ARRAY]) or v[0] not in range(MOODS.size()) or not Floors.slabbed(to.tower_seed, to.wave):
		if to.slab:
			to.slab.ends()
		return
	if not to.slab:
		hang_up(to)
	var s: Node3D = to.slab
	if MOODS[v[0]] == "arrives":
		while s.tasks:
			s.works(0.0)
		s.t = clampf(v[1], 0, ARRIVES)
		return
	s.cheat(0)
	for k in 4:
		if k < v[2].size() and v[2][k] is float:
			s.chains[k].left = clampf(v[2][k], 0.01, 1)
	to.quiet = true
	for k: Variant in v[3].slice(0, NEEDS):
		if k is int and k in range(4):
			s.breaks(k)
	if MOODS[v[0]] == "falls":
		s.t = clampf(v[1], 0, FALLS - 0.1)
	elif MOODS[v[0]] == "down":
		to.player.position = s.safe_place()
		s.blow()
	to.quiet = false

func hear(what: String, v: Array) -> void:
	arena.quiet = true
	if what == "lock" and arena.Coop.fits(v, [TYPE_INT, TYPE_INT, TYPE_FLOAT]) and v[1] in range(chains.size()):
		strain(v[1], clampf(v[2], 0, 1), chains[v[1]].body.global_position)
	elif what == "lock_goes" and arena.Coop.fits(v, [TYPE_INT, TYPE_INT]) and v[1] in range(4):
		if tasks or mood == "arrives":
			cheat(0)
		breaks(v[1])
	arena.quiet = false

# --- And up (floor_cleared, enter_next and settle_in in arena.gd) ---

# The next floor for the player: the slab that lies there, or the slab that still hangs there and comes down slowly. False if there is nothing left to come.
func brings_next() -> bool:
	if mood == "down":
		arena.next = site.root
		return true
	if mood not in ["arrives", "hangs"] or tasks: # the floor was over before the slab was built: the next floor comes as always, and no slab hangs over that floor
		ends()
		return false
	from_high = high - sink
	high = from_high
	sink = 0.0
	mood = "lowers"
	t = 0.0
	site = arena.mason.above(Floors.picked.get(number + 1, {}))
	site.root.position.y = position.y + high
	site.root.hide()
	site.rests = false
	site.place(0.7)
	arena.next = site.root
	arena.play("winch_horn", over_you(12), 0.7)
	arena.play("groan_steel", over_you(10), 0.6)
	return true

func lowers() -> void:
	if not is_instance_valid(site) or arena.next != site.root:
		return
	if not site.solid:
		t = 0.0
		return
	if plate.visible: # from here on the player sees the real floor
		plate.hide()
		load.get_node("stops").process_mode = PROCESS_MODE_DISABLED
		site.root.show()
	high = lerpf(from_high, Arena.FLOOR_H, smoothstep(0, LOWERS, t))
	beam.light_energy = SHINES * (1 - smoothstep(0, LOWERS, t))
	site.root.position.y = position.y + high
	if t >= LOWERS:
		site.rests = true
		shakes(0.8)
		arena.play("settle", over_you(6), 0.7, 4)
		sheds(14)
		lets_go_of_next()

# The chains leave the floor that lies there, or that flies off because the player takes the other one (choose_way in arena.gd). The girders go with the floor.
func lets_go_of_next() -> void:
	if mood != "lowers":
		return
	mood = "rests"
	load.reparent(site.root)
	load.add_to_group("under_floor")
	arena.slab = null
	beam.hide()
	for c in chains:
		c.lock.hide()
		c.body.collision_layer = 0
		if c.state == "holds":
			c.state = "flies"
			c.t = 0.0
	create_tween().tween_callback(queue_free).set_delay(3.0)

# The way out of the hole: the last steps of the stairs, up to the ground of the next floor.
func builds_steps() -> void:
	var up: int = Arena.stairs_of(number).up
	var foot := well.position.y if up > 0 else well.end.y
	var head := well.end.y if up > 0 else well.position.y
	var run := well.size.y / Arena.STEPS
	var build := pit.create_tween() # the steps go with the hole
	arena.steps.clear()
	for i in Arena.STEPS:
		var rise := i - (Arena.STEPS - CLIMB) + 0.5
		var top := LIFT + maxf(rise, 0.0) * Look.DEEP / CLIMB - (0.01 if rise < 0 else 0.0)
		var step := Arena.mesh_box(Vector3(well.size.x, Arena.STEP_H, run), arena.stone, Vector3(well.get_center().x, top - Arena.STEP_H / 2, foot + up * (i + 0.5) * run))
		step.add_child(Arena.mesh_box(Vector3(well.size.x + 0.006, 0.05, 0.06), arena.amber, Vector3(0, Arena.STEP_H / 2, -up * run / 2)))
		step.visible = false
		pit.add_child(step)
		arena.steps.append(step)
		if rise > 0:
			build.tween_callback(step.show).set_delay(0.09)
			build.tween_callback(arena.play.bind("stone_step", step.global_position, lerpf(0.81, 1.23, float(i) / Arena.STEPS), -1))
	build.tween_callback(func() -> void:
		var points := PackedVector3Array()
		for x: float in [well.position.x, well.end.x]:
			for y: float in [0, -Arena.STEP_H]:
				points.append_array([Vector3(x, LIFT + y, head - up * CLIMB * run), Vector3(x, Arena.FLOOR_H + y, head)])
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = ConvexPolygonShape3D.new()
		shape.shape.points = points
		body.add_child(shape)
		body.set_meta("steps", arena.steps.duplicate())
		pit.add_child(body)
		var me: CharacterBody3D = arena.player
		var on := LIFT + clampf(1 - absf(head - me.position.z) / (CLIMB * run), 0, 1) * Look.DEEP
		if in_light(me.position) and me.position.y - position.y < on:
			me.position.y = position.y + on + 0.1)

# Where a coffin stands in the hole, against the long wall. off: which of the coffins, from the middle.
func niche(off: float) -> Array:
	var up: int = Arena.stairs_of(number).up
	var middle_of := (well.position.y if up > 0 else well.end.y) + up * 4.0
	return [Vector3(well.position.x + 0.55, LIFT, middle_of + off * 1.75), PI / 2]

func tells() -> String:
	return "%d CRUSHED\nTake a coffin, and climb out" % crushed if crushed else "NOBODY WAS UNDER THE SLAB\nTake a coffin, and climb out"

# The stairs have closed behind the player: the hole goes, and the girders under the new floor break off and fall past the tower.
static func sheds_frame(from: Node3D) -> void:
	for n: Node3D in from.get_tree().get_nodes_in_group("under_floor"):
		n.remove_from_group("under_floor")
		var frame: Node3D = n
		if n.get("pit"):
			n.pit.queue_free()
			frame = n.load
		from.play("groan_steel", from.player.position + Vector3.DOWN * 4, 0.7)
		var drop := n.create_tween().set_parallel()
		drop.tween_property(frame, "position:y", frame.position.y - 90, 3.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		drop.tween_property(frame, "rotation", Vector3(0.12, 0, -0.09), 3.4).set_ease(Tween.EASE_IN)
		drop.chain().tween_callback(n.queue_free)

# The player is on another floor (settle_in). If the player climbed out of the hole, the hole stays until the stairs have closed (sealed in arena.gd).
func ends() -> void:
	arena.slab = null
	quickens()
	finds_friends_enemies()
	if mood == "down" and arena.sealing and arena.sealing.is_valid():
		add_to_group("under_floor")
		set_physics_process(false)
		set_process(false)
		create_tween().tween_property(beam, "light_energy", 0.0, 0.7) # or the light would lie on the stone over the hole
		return
	if is_instance_valid(site) and site.root not in [arena.level, arena.next] and mood in ["falls", "down"]:
		arena.mason.clear_away(site.root)
	queue_free()
