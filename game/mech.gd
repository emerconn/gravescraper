extends Node3D
# The iron coffin: a walking machine the player climbs into. The player throws a flare, the coffin comes down out of the sky, and stands there open. The player backs
# into the coffin, the lid shuts over the player's face, the inside is dark, bolts turn, and then the slit opens and the player is a head taller than any zombie.
# Inside, nothing reaches the player: enemies hammer on the hull instead. The coffin's arms are a cannon and a fist, each step of the coffin shakes the roof, and
# when the fuel or the hull is gone the coffin throws the player out and goes up as a bomb. The player can leave the coffin standing somewhere and get in again.
# While the player is in the coffin, `drive` moves the player instead of player.gd, and `show_at` draws the coffin for every frame in between. The machine is
# in the world, so friends see all of the machine (mate.gd), and what's around the player's eyes hangs on the camera. What the coffin is made of: mech_look.gd

const Arena := preload("res://game/arena.gd")
const Nails := preload("res://game/nails.gd")
const Fire := preload("res://game/fire.gd")
const Armory := preload("res://game/armory.gd")
const Look := preload("res://game/mech_look.gd")
const Dart := preload("res://game/dart.gd")
const Vise := preload("res://game/vise.gd")
const Pane := preload("res://game/pane.gd")
const Overboard := preload("res://game/overboard.gd")
const LASTS := 40.0 # seconds of fuel, which only burns while there's an enemy to fight
const HULL := 700.0
const TOUGHER := 20.0 # and as much more on each floor
const WAITS := 0.9 # seconds after the flare until the coffin is on the way
const COMES := 0.95 # and until the coffin is there
const DROPS_FROM := 75.0
const AHEAD := 4.5 # metres before the player, where the coffin would like to land
const TALL := 2.7
const WIDE := 0.8 # radius
const HIP := 1.02
const EYES := Vector3(0, 1.1, -0.08) # from the coffin's hip
const KNEELS := 0.42 # lower than that while the coffin is open
const THIGH := 0.66
const SHIN := 0.62
const ANKLE := 0.24
const LID := 2.0 # how far the lid opens
const BOARD := {turned = 0.62, shuts = 0.98, bolts = [1.06, 1.2, 1.34, 1.48], starts = 1.62, opens = 1.88, ready = 2.3}
const LEAVE := {opens = 0.14, steps = 0.62}
const GIRTH := 0.68 # enemies stop in front of the coffin, where the player sees the enemies
const SPEED := 3.7
const THICK := 1.5 # times the hull with the THICK PLATE of the dead tree
const BOILS := {many = 3, near = 3.3, reach = 4.6, power = 15.0, hurts = 70, again = 6.0} # BOILING OVER: how many enemies, how near, and seconds until the boiler is hot again
const RAM := {speed = 13.5, time = 0.4, again = 1.3, cost = 0.8, hurts = 90, back = 6.0, costs = 15} # back: how fast a boss throws the coffin back, and costs what the throw does to the hull
const JETS := {up = 6.4, holds = 0.36, cost = 1.0, ahead = 7.5}
const PANE_KEEPS := 0.95 # metres before the player's eyes, and nearer than that comes no body
const STEP := 0.37 # seconds a foot is in the air
const PLANTED := 0.06 # and both feet are down
const SHOT := 40
const RATE := 0.07
const SPREAD := 0.018
const HEATS := 0.015 # for each shot
const JAMS := 2.0 # seconds, once the cannon is too hot
const PUNCH := {hits = 0.15, over = 0.5, reach = 3.3, hurts = 170, throws = 200}
const SLAM := {reach = 4.6, crush = 1.9, hurts = 90}
const HURT_DELAY := 0.07
const LOW := 0.25 # share of the hull, or of the fuel, below which the coffin complains
const CRITICAL := 1.3 # seconds between the last alarm and the bang, in which the player can still walk the coffin into a crowd
const FUSE := 0.75 # and after the coffin has thrown the player out
const BOMB := {reach = 8.5, hurts = 420}
const LAMP := 0.35
const SUIT := 64 # the layer the coffin is on while the coffin stands there empty. Only the player bumps into the coffin
const SEEN_BY_OTHERS := 12 # the light in the slit would be right before the player's own eyes, so the player's camera leaves this layer out
const PARTS := ["hull", "lid", "eye", "thigh0", "thigh1", "shin0", "shin1", "foot0", "foot1", "upper0", "upper1", "gun", "barrels", "ram", "fist", "jaw_up", "jaw_low"]

var arena: Node3D
var me: CharacterBody3D
var velocity := Vector3.ZERO # of the flare
var slid := Vector3.ZERO # how fast the coffin scrapes down a floor that leans, with no player inside
var mood := "called" # comes, open, boards, worn, critical, leaves, bomb, and falls or fall (with and without the player, overboard.gd)
var t := 0.0 # seconds in that
var left := LASTS
var since := 0.0
var hull := HULL
var whole := HULL
var boiler := 0.0 # seconds until the coffin can blow steam again
var flare: RigidBody3D
var mark: Node3D
var goal := Vector3.ZERO
var facing := 0.0
var look := {} # name: the coffin's parts, in the world
var body := StaticBody3D.new() # so the player doesn't walk through the coffin
var solid := CollisionShape3D.new()
var place_was := Vector3.ZERO
var from := Transform3D() # where you were when you began to get in or out
var from_yaw := 0.0
var from_pitch := 0.0
var out_at := Vector3.ZERO
var happened := {}
# How the coffin stands
var sink := KNEELS
var sink_was := KNEELS
var lean := Arena.Player.Spring.new(90, 10) # the coffin's trunk, against the way the coffin goes
var lean_was := Vector3.ZERO
var lid := 0.0
var feet: Array[Dictionary] = []
var stepping := -1
var next_foot := 0
var rests := 0.0
# The coffin's arms: springs, as the player's eyes see the arms
var lag := Arena.Player.Spring.new(30, 6.2) # tons of steel: the arms come well after the player's eyes, swing past, and settle. What the coffin shoots and throws goes where the arms point
var lag_was := Vector3.ZERO
var gun_push := Arena.Player.Spring.new(420, 26)
var ram_push := Arena.Player.Spring.new(260, 20)
var cab := Arena.Player.Spring.new(150, 12) # and what's around you: moved
var cab_turn := Arena.Player.Spring.new(130, 11) # and turned
var held := [Transform3D(), Transform3D()] # right and left arm, in front of the shoulders
var held_was := [Transform3D(), Transform3D()]
var cab_now := Transform3D()
var cab_was := Transform3D()
var close := 0.0 # a wall ahead pushes the arms back
var through := 0 # walls that this dash has broken
var spin := 0.0
var spun := 0.0
var heat := 0.0
var jammed := 0.0
var wait := 0.0
var flash := 0.0
var fist := 9.0 # seconds since the fist began to punch
var reach := 0.0 # how far the fist is out, 0-1
var jaws := 0.4 # how far open
var landed := false
var gripped: Node3D
var vise := Vise.new(self) # what the claw does to the gripped enemy
var brings := 0.0 # 0-1: the claw holds an enemy up before the player's eyes
var ramming := 0.0
var ram_way := Vector3.ZERO
var rammed := 9.0
var ran_over := []
var barrel_motor: AudioStreamPlayer3D
var grind: AudioStreamPlayer3D
var contact_sound := 0.0
var swayed := -9.0 # when a brute last had to step back from the coffin
var climbers := [] # enemies that jump up at the front of the coffin at this moment
var burning := 0.0 # seconds left of the jets
var in_air := 0.0
var fell := 0.0
var last_hit := 0.0
var beeps := 0.0
var dark := 0.0 # seconds without light
var cracked := 0
# Around your eyes
var cabin: Node3D
var gloom: Arena.Paint # the whole cabin, as bright as there's light
var lamp: OmniLight3D
var headlamp := OmniLight3D.new()
var muzzle := OmniLight3D.new()
var blaze: MultiMeshInstance3D # what comes out of the cannon
var needles: Array[Node3D] = []
var shown_fuel := 0.0
var shown_hull := 0.0
var bulbs: Array[MeshInstance3D] = []
var shutters: Array[Node3D] = []
var levers: Array[Node3D] = []
var charm: Node3D
var swings := Vector2.ZERO
var swing_speed := Vector2.ZERO
var flame: Node3D
var pane: Pane # the glass, and everything on the glass
var over := Overboard.new(self) # the edge of the tower, and the way down

func _ready() -> void:
	add_to_group("drones")
	name = "mech"
	me = arena.player
	over.me = me
	over.arena = arena
	whole = (HULL + TOUGHER * arena.wave) * (THICK if Nails.has("plate") else 1.0)
	hull = whole
	var stick := Node3D.new()
	stick.transform = transform
	arena.game.add_child(stick)
	stick.add_child(me.Kit.Gunship.flare_model())
	flare = arena.toss(stick.get_child(0), velocity, "flare_can")
	me.Kit.Gunship.Flare.lit(flare, arena, "orange")
	if arena.coop:
		arena.coop.net.tell("falls", ["flare", 1, velocity])
	stick.queue_free()
	basis = Basis.IDENTITY
	for name: String in PARTS:
		var m := Look.part(name.rstrip("01"))
		m.top_level = true
		m.hide()
		add_child(m)
		look[name] = m
		if Nails.has("plate") and name.rstrip("01") in ["hull", "upper", "gun", "ram", "thigh", "shin"]:
			bolts_on(m, name.rstrip("01"))
	look.eye.layers = 1 << SEEN_BY_OTHERS
	body.collision_layer = 0
	body.collision_mask = 0
	solid.shape = BoxShape3D.new()
	solid.shape.size = Vector3(1.2, 2.3, 1.0)
	solid.position.y = 1.15
	body.add_child(solid)
	add_child(body)
	muzzle.light_color = Color("ffb050")
	muzzle.light_energy = 0
	muzzle.omni_range = 6
	muzzle.top_level = true
	muzzle.add_to_group("bare")
	add_child(muzzle)
	headlamp.light_color = Color("ffe6bc")
	headlamp.light_energy = 0
	headlamp.omni_range = 9
	headlamp.top_level = true
	add_child(headlamp)
	blaze = Fire.at_end(self, "minigun", Vector3.ZERO, 1.3)
	blaze.top_level = true
	for i in 2:
		feet.append({at = Vector3.ZERO, was = Vector3.ZERO, from = Vector3.ZERO, t = 1.0, yaw = 0.0, down = true})

func turn_to(what: String) -> void:
	if worn() and what not in ["worn", "critical"]:
		arena.hush(get_node_or_null("motor_flywheel"))
		arena.hush(barrel_motor)
		barrel_motor = null
		pane.hush()
		arena.hush(grind)
		grind = null
	mood = what
	t = 0.0
	happened.clear()

func once(when: float) -> bool:
	if t < when or when in happened:
		return false
	happened[when] = true
	return true

func worn() -> bool:
	return mood in ["worn", "critical"]

func ground() -> float:
	return arena.floor_y(maxi(arena.wave, 1))

func share() -> float:
	return clampf(hull / whole, 0, 1)

# What the display says the player can do with the coffin, or nothing.
func prompt() -> String:
	return "[F] Climb into the iron coffin" if mood == "open" and can_board() else ""

func can_board() -> bool:
	return me.holds.can_you(me.Holds.USE) and not me.down and not arena.over and arena.shop == null \
		and absf(me.position.y - position.y) < 1.5 and is_before_you()

# Close enough to climb in, and the player is looking at the coffin.
func is_before_you() -> bool:
	var to := (position - me.position) * Vector3(1, 0, 1)
	return to.length() < 2.0 and to.normalized().dot(-me.basis.z) > 0.75

# --- Down from the sky ---

func _physics_process(delta: float) -> void:
	since += delta
	if mood == "open" and arena.wave and position.y < arena.floor_y(arena.wave) - 1 and not (arena.rig and arena.rig.holds(position)): # the player went up without the coffin
		queue_free()
		return
	if me.suit == self: # `drive` does the rest
		return
	t += delta
	place_was = position
	match mood:
		"called":
			if once(0.4): # now, when nothing else is going on
				build_cabin()
			if t > WAITS:
				comes_down(lands_at(flare.position if is_instance_valid(flare) else me.position - me.basis.z * AHEAD))
		"comes": come()
		"open": stand_open(delta)
		"bomb": tick(delta)
		"fall": over.tumbles(delta)

func _process(_delta: float) -> void:
	if me.suit != self and mood != "called":
		var between := Engine.get_physics_interpolation_fraction()
		if mood == "fall":
			over.shows_coffin(between)
			return
		pose(place_was.lerp(position, between), between, Transform3D(Basis(Vector3.UP, facing) * Basis(Vector3.RIGHT, -0.85), place_was.lerp(position, between) + Vector3.UP * (HIP - lerpf(sink_was, sink, between)) + Basis(Vector3.UP, facing) * EYES))

# A place for the coffin: open floor near there that the player can walk to, with room around the coffin, and not where a zombie might climb out of a grave.
func lands_at(near: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = CylinderShape3D.new()
	room.shape.radius = WIDE
	room.shape.height = TALL - 0.4
	room.collision_mask = Arena.WORLD
	var best: Vector3 = me.position
	var least := INF
	for spot: Array in arena.ways.within(me.position, 11.0):
		var at: Vector3 = spot[1]
		var cell: Vector2i = arena.cell_of(at)
		if arena.map.get(cell, " ") != "." or arena.Floors.near_stairs(cell) or (at - me.position).length() < 2.4:
			continue
		var far := (at - near).length() + (50.0 if arena.rig and arena.rig.covers(at + Vector3.UP * 0.5) else 0.0) # the coffin can't come down through a walkway
		if far >= least:
			continue
		room.transform.origin = at + Vector3.UP * (0.3 + TALL / 2)
		if space.intersect_shape(room, 1).is_empty():
			best = at
			least = far
	var ground: Dictionary = arena.ray(best + Vector3.UP, best + Vector3.DOWN * 4, Arena.SOLID)
	return ground.position if ground else best

# From here on the coffin is falling, straight down onto that spot, whatever is in between.
func comes_down(at: Vector3) -> void:
	goal = at
	var to: Vector3 = me.position - at
	facing = atan2(-to.x, -to.z) if Vector2(to.x, to.z).length() > 0.1 else me.rotation.y # the coffin's front to the player
	position = at + Vector3.UP * DROPS_FROM
	place_was = position
	sink = 0.0
	sink_was = 0.0
	if Dart.made.is_empty():
		Dart.make()
	mark = Node3D.new()
	var ring := MeshInstance3D.new()
	ring.mesh = Dart.made.mark
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.add_child(ring)
	arena.game.add_child(mark)
	mark.position = at + Vector3.UP * 0.05
	mark.scale = Vector3.ONE * 0.55
	stand_feet(position)
	for name: String in look:
		look[name].visible = name != "eye"
	turn_to("comes")
	arena.play_for_all("drop_suit", at)

func stand_feet(at: Vector3) -> void:
	for i in 2:
		feet[i].at = at + home(i)
		feet[i].was = feet[i].at
		feet[i].yaw = facing
		feet[i].t = 1.0
		feet[i].down = true
	stepping = -1

func home(i: int) -> Vector3:
	return Basis(Vector3.UP, facing) * Vector3(0.36 - i * 0.72, 0, 0.06)

func come() -> void:
	if arena.shell and absf(position.y - arena.shell.top()) < 3: # through the ceiling
		arena.shell.open_roof(goal, 1.7)
	var u := t / COMES
	position = goal + Vector3.UP * DROPS_FROM * maxf(1 - u * lerpf(0.6, 1.0, u), 0)
	stand_feet(position)
	mark.rotation.y += 0.09
	var fire = arena.burst(position + Vector3.UP * 0.2, Color("ff8a30"), 5, 0.4)
	fire.shine = 2.5
	fire.direction = Vector3.UP
	fire.fastest = 6
	fire.life = 0.5
	var smoke = arena.burst(position + Vector3.UP * 2.6, Color("35312e"), 3, 0.6)
	smoke.life = 1.4
	smoke.fastest = 1.5
	if u < 1:
		return
	position = goal
	place_was = goal
	stand_feet(goal)
	mark.queue_free()
	mark = null
	turn_to("open")
	sink = KNEELS * 1.25 # the coffin's knees take the landing
	strike(goal, 1.35, 6.2, 2.1)
	arena.explode(goal + Vector3.UP * 0.3, 2.5)
	arena.play_for_all("iron_land", goal)
	var to: Vector3 = me.position - goal
	var near := clampf(1.4 - to.length() / 14, 0, 1)
	me.body.speed += Vector3(0, -1.6, 0) * near
	me.neck.speed += Vector3(1.6, 0, randf_range(-1, 1)) * near
	if to.length() < 5 and me.suit == null:
		me.velocity += (to * Vector3(1, 0, 1)).normalized() * 6 * near

# A shockwave along the roof: every enemy right there is crushed, and the rest is thrown over.
func strike(at: Vector3, power: float, wide: float, crush: float) -> void:
	dent(at, wide)
	me.rattle(clampf(1.7 - at.distance_to(me.position) / 12, 0, 1.5) * power / 1.2)
	var tough := sqrt(arena.Enemy.toughness(arena.wave))
	for e: Node3D in arena.near(at, wide):
		if e.rising > 0.8 or e == gripped:
			continue
		var out: Vector3 = (e.position - at) * Vector3(1, 0, 1)
		var far := out.length()
		if far < crush:
			arena.later.append([get_instance_id(), "squash", [e, int(260 * tough)]])
		else:
			e.hurt(int(SLAM.hurts * tough * (1.2 - far / wide)))
			arena.later.append([e.get_instance_id(), "launch", [out, 15.0 * power * (1.15 - far / wide)]])
	for e: Node3D in arena.near(at, wide, "bodies"):
		for b: RigidBody3D in e.parts:
			b.apply_central_impulse(((b.position - at).normalized() * 4 + Vector3.UP * 4) * b.mass)
	for g: RigidBody3D in get_tree().get_nodes_in_group("gibs"):
		if g.position.distance_to(at) < wide:
			g.apply_central_impulse(((g.position - at).normalized() * 5 + Vector3.UP * 4) * g.mass)
	var here: Vector2i = arena.cell_of(at)
	for x in range(-1, 2):
		for y in range(-1, 2):
			var cell := here + Vector2i(x, y)
			if arena.map.get(cell) == "c" and (arena.cell_center(cell.x, cell.y) - Vector3(at.x, 0, at.z)).length() < 1.9:
				arena.smash(cell, Vector3(x, 0, y).normalized())

# Where the coffin hits the roof: a wave of dust that runs out along the roof, chips, and cracks that all go through the middle.
func dent(at: Vector3, wide: float) -> void:
	var big := clampf(at.distance_to(me.camera.global_position) / 6, 0.35, 1.0)
	for i in 14:
		var dust = arena.burst(at + Vector3.UP * 0.12, Color("5a5249").darkened(randf() * 0.4), 14, 0.26 * big)
		dust.life = 1.0
		dust.direction = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 14) + Vector3.UP * 0.15
		dust.spread = 12
		dust.slowest = wide * 0.8
		dust.fastest = wide * 2.6
		dust.damping = 14
		dust.gravity = 0.4
		dust.smallest = 0.3
		dust.shrinks = true
		dust.shine = 0
	var chips = arena.burst(at + Vector3.UP * 0.1, Color("2a2723"), 46, 0.13)
	chips.direction = Vector3.UP
	chips.spread = 65
	chips.slowest = 3
	chips.fastest = 11
	chips.life = 1.1
	chips.smallest = 0.3
	for i in 6:
		arena.mark(at + Vector3(randfn(0, 0.4), 0.01, randfn(0, 0.4)), Vector3.UP, randf_range(1.2, 3.2) * wide / 6, Color("1a1815"), 0.03)

# An enemy under a foot, or under the whole coffin. What's left is flat.
func squash(e: Variant, hurts: int) -> void:
	if not is_instance_valid(e) or e.is_queued_for_deletion():
		return
	var at: Vector3 = e.position
	var alive: bool = e.health > 0
	if e.boss or e.kind == "brute":
		hurts = hurts / 2
	if alive:
		e.kick = Vector3.DOWN * 2 + Vector3(randfn(0, 1), 0, randfn(0, 1))
		e.hurt(hurts)
		e.kick = Vector3.ZERO
	if e.health > 0:
		e.stagger(e.position - me.position, 12)
		return
	arena.spray(at + Vector3.UP * 0.15, (Vector3(randfn(0, 1), 0.4, randfn(0, 1))).normalized(), 2.6)
	arena.play("flatten", at)
	for i in 3:
		arena.mark(at + Vector3(randfn(0, 0.4), 0.02, randfn(0, 0.4)), Vector3.UP, randf_range(0.7, 1.4))
	if e.has_method("blow_apart") and e.pieces and not e.burst:
		arena.later.append([e.get_instance_id(), "blow_apart", [0.8]])

# The coffin stands there and waits for the player, for as long as the player takes.
func stand_open(delta: float) -> void:
	sink_was = sink
	sink = lerpf(sink, KNEELS, 1 - exp(-delta * 7))
	lean_was = lean.at
	lean.step(Vector3.ZERO, delta)
	if once(0.38):
		arena.play_for_all("hydraulic", position + Vector3.UP * 1.6)
		arena.play("open_piston", position + Vector3.UP * 1.5)
		steam(26)
		lean.speed.x += 1.5
	if t > 0.38:
		lid = lerpf(lid, LID, 1 - exp(-delta * 9))
	scrapes(delta)
	var off := Vector2(me.position.x - position.x, me.position.z - position.z).length()
	if arena.next and arena.stairwell(arena.wave).grow(1).has_point(Vector2(position.x, position.z)): # never in your way up
		body.collision_layer = 0
	elif off > 1.05: # not while the player stands in the coffin
		body.collision_layer = SUIT
	elif off < 0.8: # an explosion or a leaning floor has pushed the player into the coffin: in a corner the player couldn't move any more
		body.collision_layer = 0
	body.rotation.y = facing
	if randf() < delta * 5:
		var wisp = arena.burst(position + Vector3.UP * 2.3 + Basis(Vector3.UP, facing) * Vector3(randfn(0, 0.2), 0, 0.6), Color("4a4642"), 2, 0.12)
		wisp.direction = Vector3.UP
		wisp.life = 1.4
		wisp.gravity = 0.8

# Four tons with no player inside, on a floor that leans: down the coffin goes, as far as the edge.
func scrapes(delta: float) -> void:
	var down: Vector3 = arena.lean.pull * smoothstep(11, 18, arena.lean.far)
	slid = (slid + down * 0.8 * delta).limit_length(7.0) if down else slid.move_toward(Vector3.ZERO, 14 * delta)
	if slid.length() < 0.05 or slid.length() > 0.4 and over.shoved(slid):
		return
	var from_here := position + Vector3.UP * 0.7
	var hit: Dictionary = arena.ray(from_here, from_here + slid.normalized() * (WIDE + slid.length() * delta), Arena.WORLD | Arena.FENCE)
	if hit:
		if slid.length() > 2.5:
			arena.play("steel_bump", position, clampf(1.18 - slid.length() * 0.04, 0.85, 1.1))
			lean.speed += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * slid.length() * 0.4
		var out: Vector3 = (hit.normal * Vector3(1, 0, 1)).normalized()
		slid = slid.slide(out) * 0.6 if out else Vector3.ZERO
		return
	position += slid * delta
	for f in feet:
		f.was = f.at
		f.at += slid * delta
	if Engine.get_physics_frames() % 4 == 0:
		var grit = arena.burst(position + Vector3.UP * 0.05, Color("ffb050"), 6, 0.04)
		grit.shine = 2.5
		grit.direction = Vector3.UP * 0.6 - slid.normalized()
	if Engine.get_physics_frames() % 24 == 0:
		arena.play("hull_slide", position, 0.86 + 0.05 * slid.length())

# Slabs of iron with four rivets each, on both sides of a part (THICK PLATE). The player sees the slabs on the arms from inside.
static func bolts_on(m: MeshInstance3D, part: String) -> void:
	var box := m.get_aabb()
	if part in ["upper", "gun", "ram"]: # a lid of iron on each shoulder and each arm
		var big := Vector3(box.size.x * 1.15, 0.06, box.size.z * 0.5)
		var top := Arena.mesh_box(big, Arena.matte(Color("5f676b")), box.get_center() + Vector3(0, box.size.y / 2 + 0.03, 0))
		for k in 4:
			top.add_child(Arena.mesh_box(Vector3(0.06, 0.03, 0.06), Arena.matte(Color("d3d8d8")), Vector3(big.x * (0.38 if k < 2 else -0.38), 0.045, big.z * (0.38 if k % 2 else -0.38))))
		m.add_child(top)
	var high := Vector3(0.05, box.size.y * 0.62, box.size.z * 0.62)
	for side: float in [-1.0, 1.0]:
		var slab := Arena.mesh_box(high, Arena.matte(Color("8d9598" if side < 0 else "6f6058")), box.get_center() + Vector3(side * (box.size.x / 2 + 0.02), 0, 0))
		slab.rotation.x = side * 0.04
		for k in 4:
			slab.add_child(Arena.mesh_box(Vector3(0.03, 0.05, 0.05), Arena.matte(Color("c8ced2")), Vector3(side * 0.035, high.y * (0.38 if k < 2 else -0.38), high.z * (0.38 if k % 2 else -0.38))))
		slab.name = "slab"
		m.add_child(slab, true)

func steam(many: int) -> void:
	var turn := Basis(Vector3.UP, facing)
	for side: float in [-1, 1]:
		var s = arena.burst(position + turn * Vector3(side * 0.5, 1.3, -0.45), Color("8e928c"), many, 0.09)
		s.direction = turn * Vector3(side * 1.4, 0.4, -1)
		s.spread = 35
		s.slowest = 1.5
		s.fastest = 6
		s.damping = 5
		s.gravity = 0.8
		s.life = 0.9
		s.shine = 0

# --- In and out ---

# The player turns round and steps back into the coffin.
func board() -> void:
	from = Transform3D(Basis(), me.position)
	from_yaw = me.rotation.y
	from_pitch = me.camera.rotation.x
	me.holds.take("suit")
	me.suit = self
	arena.hud.did("suit")
	me.reloading = 0
	me.draw = 0
	me.held_for = 0
	me.aim = 0
	me.dash = 0
	me.ledge.over = 0.0
	me.sprinting = false
	me.dodging = 0
	me.dodged = 9.0 # or what asks for that would never hit you again
	me.caught = []
	me.velocity = Vector3.ZERO
	me.camera.fov = me.USUAL # whatever the player has set: the glass and the gauges are made for that view. At 110 the glass was a small hole, and at 60 the gauges were cut off
	me.camera.rotation.z = 0
	me.gun.hide()
	me.near.takes_off() # the sleeves lie behind the levers and the display in there
	me.flash_mesh.hide()
	me.limbs.on = ""
	me.limbs.foe = null
	me.limbs.landed = false
	me.limbs.out = 0.0
	me.limbs.palm.hide()
	me.fall.raised = 0
	me.fall.hold_up(0)
	me.kick.at = Vector3.ZERO
	body.collision_layer = 0
	if not cabin:
		build_cabin()
	me.camera.add_child(cabin)
	cabin.hide()
	turn_to("boards")
	arena.play("foothold", null, 1.12, -3)

func wear() -> void:
	me.girth = GIRTH
	(me.get_child(0) as CollisionShape3D).shape.radius = WIDE
	(me.get_child(0) as CollisionShape3D).shape.height = TALL - 0.1
	(me.get_child(0) as CollisionShape3D).position.y = TALL / 2

func boarding() -> void:
	me.safe = 1.0
	me.velocity = Vector3.ZERO
	var into := smoothstep(0, BOARD.turned, t)
	me.position = from.origin.lerp(position, into)
	me.head.position = Vector3(0, lerpf(me.EYES, HIP - KNEELS + EYES.y, into) + sin(into * PI) * 0.06, EYES.z * into) + me.body.at * arena.hud.movement.value
	me.head.rotation = me.neck.at * arena.hud.movement.value
	sink = KNEELS
	if t < BOARD.shuts:
		lid = LID * (1 - pow(clampf(inverse_lerp(0.5, BOARD.shuts, t), 0, 1), 2.2))
	if once(0.3):
		arena.play("foothold", null, 1.04)
		me.body.speed.y -= 0.6
	if once(BOARD.turned):
		arena.play("foothold", null, 0.87, 2)
		me.body.speed += Vector3(0, -0.9, 0.5)
	if once(BOARD.shuts): # right before the player's nose, and the inside is dark
		lid = 0
		show_inside(true)
		light_up(0.0)
		me.rattle(0.9)
		me.neck.speed.x += 1.6
		cab.speed.z += 0.8
		arena.play("hatch_shut")
	if once(1.13): # and in the dark you only hear yourself
		arena.play("confined")
	for i in 4:
		if once(BOARD.bolts[i]):
			arena.play("bolt_lock", me.camera.global_transform * Vector3(0.55 if i % 2 == 0 else -0.55, 0.19 if i < 2 else -0.22, -0.4), 0.81 + 0.075 * i)
			cab.speed += Vector3([0.3, -0.3, 0.3, -0.3][i], [0.2, 0.2, -0.2, -0.2][i], 0)
			var corner := Vector3([0.5, -0.5, 0.45, -0.45][i], [0.2, 0.2, -0.22, -0.22][i], -0.4)
			var sparks = arena.burst(me.camera.global_transform * corner, Color("ffd070"), 9, 0.008)
			sparks.fastest = 1.2
			sparks.life = 0.35
	if t > BOARD.starts:
		if once(BOARD.starts):
			arena.play("crank")
			me.rattle(0.6)
			look.eye.show()
			levers.map(func(l: Node3D) -> void: l.show())
			Arena.rid_all(me.grabbing) # whatever the hands still held, there are two levers
			Armory.fists(me, Vector3.ZERO)
		light_up(clampf((t - BOARD.starts) / 0.4, 0, 1) if fmod(t, 0.09) > 0.035 or t > BOARD.opens else 0.15)
	if once(BOARD.opens):
		arena.play("shutters")
	open_shutters(clampf(inverse_lerp(BOARD.opens, BOARD.opens + 0.3, t), 0, 1))
	if t > BOARD.opens + 0.06: # and up
		sink = KNEELS * (1 - smoothstep(BOARD.opens + 0.06, BOARD.ready, t))
		me.head.position.y += KNEELS - sink
	if once(BOARD.opens + 0.1):
		me.body.speed.y += 0.5
		steam(14)
	if t >= BOARD.ready:
		wear()
		sink = 0
		arena.play_for_all("online", position + Vector3.UP)
		me.safe = 0.3
		turn_to("worn")

# F, whenever the player wants. The coffin kneels down and waits.
func leave() -> void:
	if over.how:
		return
	let_go(false)
	out_at = way_out()
	from = Transform3D(Basis(), me.position)
	from_yaw = me.rotation.y
	from_pitch = me.camera.rotation.x
	facing = me.rotation.y
	me.velocity = Vector3.ZERO
	show_inside(false)
	turn_to("leaves")
	arena.play("release_seal")
	steam(20)

# Where there's room for the player next to the coffin: before the coffin, or else beside or behind the coffin.
func way_out() -> Vector3:
	var space := get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = CapsuleShape3D.new()
	room.shape.radius = 0.4
	room.shape.height = 1.7
	room.collision_mask = Arena.SOLID | Arena.FENCE
	for turn: float in [0.0, 0.6, -0.6, 1.4, -1.4, 2.2, -2.2, PI]:
		var at: Vector3 = me.position + (-me.basis.z).rotated(Vector3.UP, turn) * 1.45
		room.transform.origin = at + Vector3.UP * 1.0
		if arena.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.8, Arena.SOLID) and space.intersect_shape(room, 1).is_empty():
			return at
	return me.position

func leaving() -> void:
	me.safe = 0.5
	me.velocity = Vector3.ZERO
	sink = KNEELS * smoothstep(0, 0.3, t)
	lid = LID * smoothstep(0, 0.3, t)
	var out := smoothstep(LEAVE.opens, LEAVE.steps, t)
	me.position = from.origin.lerp(out_at, out)
	me.head.position = Vector3(0, lerpf(HIP - sink + EYES.y, me.EYES, out), EYES.z * (1 - out)) + me.body.at * arena.hud.movement.value
	me.head.rotation = me.neck.at * arena.hud.movement.value
	if t >= LEAVE.steps + 0.05:
		arena.play("foothold", null, 0.81)
		me.body.speed.y -= 1.2
		get_off()
		lid = LID
		turn_to("open")
		happened[0.38] = true # the lid is open already

# You're on your own feet again.
func get_off() -> void:
	over.lets_off()
	for e: Variant in climbers:
		if is_instance_valid(e) and e.body:
			e.body.position = Vector3.ZERO
	climbers.clear()
	me.suit = null
	me.girth = 0.0
	show_inside(false)
	me.camera.remove_child(cabin)
	Arena.rid_all(me.grabbing)
	var shape: CollisionShape3D = me.get_child(0)
	shape.shape.radius = 0.4
	shape.shape.height = 1.8
	shape.position.y = 0.9
	me.limbs.show()
	for n: Node3D in [me.limbs.hips] + me.limbs.legs[0] + me.limbs.legs[1] + me.limbs.shade.values():
		n.show()
	me.sprinting = false
	me.dodged = 9.0
	me.bare = 99.0
	me.in_air = 0.0
	me.stamina = maxf(me.stamina, 0.6)
	me.shown_was = []
	me.turned = Vector2.ZERO
	me.loadout.equip(me.slot)
	headlamp.light_energy = 0
	muzzle.light_energy = 0
	blaze.hide()
	look.eye.hide()
	light_up(0.0)
	for name: String in look:
		look[name].visible = name != "eye"
		look[name].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

# From inside the player doesn't see the coffin's box, only the shadow of the box, but the player sees the coffin's arms and legs.
func show_inside(on: bool) -> void:
	cabin.visible = on
	arena.bits.tell("glass", 0.85 if on else 0.0) # what flies about out there stays out there
	for name: String in ["hull", "lid", "upper0", "upper1"]:
		look[name].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for slab: Node3D in look[name].get_children(): # from inside the player sees no hull
			slab.visible = not on
	if not on:
		look.eye.hide()

# --- At the levers ---

# Instead of what player.gd does in a step.
func drive(delta: float) -> void:
	boiler -= delta
	t += delta
	if over.falls():
		over.drive(delta)
		return
	place_was = position
	sink_was = sink
	lean_was = lean.at
	held_was = held.duplicate()
	cab_was = cab_now
	me.safe = maxf(me.safe - delta, 0)
	me.fall.step(delta)
	me.smith.step(delta)
	var before := me.velocity
	match mood:
		"boards": boarding()
		"leaves": leaving()
		_: pilot(delta)
	if me.suit != self or over.falls():
		return
	if mood != "boards":
		position = me.position if mood != "leaves" else from.origin
	if worn():
		var rev: float = minf(me.velocity.length() / SPEED, 1.6)
		arena.sounds.engine(self, "flywheel", 0.88 + rev * 0.19 + heat * 0.1, rev * 2.0)
		if is_instance_valid(grind):
			contact_sound -= delta
			if contact_sound <= 0:
				arena.hush(grind)
				grind = null
		walk(delta)
		move_head(delta, before)
	else:
		me.body.step(Vector3.ZERO, delta)
		me.neck.step(Vector3.ZERO, delta)
	move_arms(delta)
	move_cabin(delta)
	shows()

func shows() -> void:
	me.shown_was = me.shown
	me.shown = [me.position, me.head.position, me.head.rotation, me.gun.transform]
	me.shake = move_toward(me.shake, 0, 3.5 / 60)
	var much: float = me.shake * me.shake * 0.05 * arena.hud.movement.value * me.Settings.now.shaking
	me.camera.h_offset = randf_range(-1, 1) * much
	me.camera.v_offset = randf_range(-1, 1) * much

func pilot(delta: float) -> void:
	last_hit += delta
	rammed += delta
	var deaf: bool = arena.over
	var move := Input.get_vector("left", "right", "forward", "back") if not deaf else Vector2.ZERO
	var fighting: bool = arena.alive > 0 and not arena.over and (not arena.is_cleared() or heat > 0) # the stairs are open, and the player shoots at the enemies who wait up there
	if fighting and mood == "worn":
		left -= delta
	if not deaf:
		if Input.is_action_just_pressed("use") and mood == "worn" and me.is_on_floor() and not over.how:
			leave()
			return
		if Input.is_action_just_pressed("dodge"):
			ram(move)
		if Input.is_action_just_pressed("reload") and mood == "worn":
			go_critical()
	cannon(delta, not deaf and Input.is_action_pressed("shoot"))
	punch(delta, not deaf and (Input.is_action_just_pressed("aim") or Input.is_action_just_pressed("melee")), not deaf and (Input.is_action_pressed("aim") or Input.is_action_pressed("melee")))
	var want: Vector3 = me.basis * Vector3(move.x * 0.85, 0, move.y * (0.75 if move.y > 0 else 1.0)) * SPEED
	var flat := Vector3(me.velocity.x, 0, me.velocity.z)
	var up: float = me.velocity.y
	if me.is_on_floor():
		var firm: float = arena.lean.boots() # where the floor leans the coffin scrapes down the floor, slowly
		flat = flat.move_toward(want, (10.0 if want else 15.0) * lerpf(0.25, 1.0, firm) * delta) + arena.lean.pull * (1 - firm) * 0.7 * delta
		burning = 0
		if not deaf and Input.is_action_pressed("jump") and ramming <= 0:
			up = JETS.up
			burning = JETS.holds
			left -= JETS.cost * float(fighting)
			arena.play_for_all("jets", me.position)
			arena.play("jet_roar")
			me.body.speed.y -= 1.2
			cab.speed.y -= 1.0
			lean.speed.x += 1.5
	else:
		flat = flat.move_toward(want * JETS.ahead / SPEED, 13 * delta)
		burning -= delta
		if burning > 0 and Input.is_action_pressed("jump"):
			up += (18.0 - 3.0) * delta
		else:
			burning = 0
		if burning > 0 or up > 0:
			jet()
	if ramming > 0:
		flat = run_down(delta)
	flat = over.watch(flat, delta)
	if over.falls() or me.suit != self:
		return
	fell = minf(fell, up)
	me.velocity = Vector3(flat.x, up - 18 * delta, flat.z)
	me.sprinting = ramming > 0 # so friends had better step aside
	if arena.coop:
		me.velocity = arena.coop.elbow(me.velocity)
	me.velocity = me.bulk.in_coffin(self, me.velocity, delta)
	shoves(flat)
	stays_out()
	break_through(flat)
	me.move_and_slide()
	if me.is_on_floor():
		if in_air > 0.15:
			land()
		in_air = 0
		fell = 0
	else:
		in_air += delta
	climb_up(delta)
	complain(delta)

func jet() -> void:
	var turn := Basis(Vector3.UP, me.rotation.y)
	for side: float in [-1, 1]:
		var fire = arena.burst(me.position + turn * Vector3(side * 0.24, 0.85, 0.65), Color("ff9a40"), 3, 0.22)
		fire.shine = 3
		fire.direction = Vector3.DOWN
		fire.spread = 14
		fire.slowest = 5
		fire.fastest = 10
		fire.life = 0.25
		fire.shrinks = true
	if Engine.get_physics_frames() % 3 == 0:
		var smoke = arena.burst(me.position + Vector3.UP * 0.2, Color("4a4540"), 4, 0.35)
		smoke.life = 1.0
		smoke.fastest = 4
		smoke.damping = 3

# The coffin's whole weight comes down at once.
func land() -> void:
	var hard := clampf(-fell / 8.0, 0.2, 1.4)
	for f in feet:
		f.t = 1.0
	stepping = -1
	me.body.speed.y -= 2.6 * hard
	me.neck.speed.x -= 1.0 * hard
	cab.speed.y -= 1.8 * hard
	lag.speed.x -= 3 * hard
	lean.speed.x -= 1.6 * hard
	me.velocity *= 0.4
	if hard < 0.5:
		arena.play("foot_piston", null, 0.9)
		return
	strike(me.position, 0.9 * hard, SLAM.reach, SLAM.crush)
	for i in 5: # so the player sees the dust from in there as well
		var dust = arena.burst(me.position + me.basis * Vector3((i - 2) * 1.1, 0.2, -2.6 - 0.3 * (i % 2)), Color("6a6156").darkened(randf() * 0.35), 9, 0.2)
		dust.direction = Vector3.UP * 1.2 - me.basis.z * 0.5
		dust.spread = 32
		dust.slowest = 2
		dust.fastest = 6.5 * hard
		dust.damping = 6
		dust.gravity = -1.0
		dust.life = 0.9
		dust.shrinks = true
		dust.shine = 0
	arena.play("iron_land")
	if arena.coop:
		arena.coop.net.tell("heard", ["iron_land", me.position, 0.93, 1.0])

# C: jets at the coffin's back. Enemies of the player's size fly, a brute is bowled over, and a boss throws the coffin back.
func ram(move: Vector2) -> void:
	if rammed < RAM.again or not me.is_on_floor():
		return
	if move == Vector2.ZERO:
		move = Vector2(0, -1)
	ram_way = me.basis * Vector3(move.x, 0, move.y).normalized()
	ramming = RAM.time
	through = 0
	rammed = 0
	ran_over.clear()
	left -= RAM.cost
	cab.speed.z += 1.8
	cab_turn.speed.x += 1.0
	lean.speed.x += 3.0
	me.body.speed.z += 0.7
	me.rattle(0.7)
	arena.play_for_all("booster", me.position)
	arena.play("thrust")

func run_down(delta: float) -> Vector3:
	ramming -= delta
	jet()
	var tough := sqrt(arena.Enemy.toughness(arena.wave))
	for e: Node3D in arena.near(me.position + ram_way * 1.1, 2.6):
		if e in ran_over or e.rising > 0.8 or e == gripped or not in_reach(e):
			continue
		ran_over.append(e)
		var middle: Vector3 = e.middle() if not e.giant else e.nearest_to(me.position) + Vector3.UP
		if not e.slams:
			arena.spray(middle, (ram_way + Vector3.UP * 0.3).normalized(), 1.6)
			arena.play("bulldoze", middle)
		me.rattle(0.8)
		cab.speed.z += 0.5
		if e.giant:
			e.bash(me.position)
		e.hurt(int(RAM.hurts * tough) * (3 if e.boss else 1))
		if e.boss or e.giant: # a boss is more than four tons
			e.stagger(ram_way, 14)
			clang(e, -ram_way, RAM.speed)
			hull -= RAM.costs
			ramming = 0
			return ram_way * -RAM.back
		if e.slams:
			bowls_over(e)
			ramming = 0
			return ram_way * 1.6
		arena.later.push_front([e.get_instance_id(), "launch", [ram_way + (e.position - me.position).normalized() * 0.5, 21.0]])
	bursts()
	if over.how or over.dashes(ram_way):
		return Vector3.ZERO
	if me.is_on_wall() and me.get_wall_normal().dot(ram_way) < -0.6: # that was a wall that stays, beside the stairs
		ramming = 0
		me.rattle(1.2)
		cab.speed.z -= 2.0
		me.neck.speed.x -= 1.4
		arena.play_for_all("iron_wall", me.position + ram_way)
		arena.play("gravel", me.position + ram_way)
		return Vector3.ZERO
	return ram_way * lerpf(SPEED, RAM.speed, smoothstep(0, 0.3, ramming / RAM.time))

# One dash goes through a wall or a doorway (the user), and the coffin always comes out on the other side. The walls that carry the stairs and the stands stay. The edge
# of the tower: `dashes` in overboard.gd. Friends hear of the hole from `falls`.
func bursts() -> void:
	var broke := false
	for side: float in [-0.75, 0.0, 0.75]:
		var at: Vector3 = me.position + ram_way * (WIDE + 0.5) + ram_way.cross(Vector3.UP) * side * WIDE
		var cell: Vector2i = arena.holes.cell_at(at)
		if arena.holes.kind(cell) in ["#", "D"] and arena.holes.may_fall(cell) and absf(me.position.y - ground()) < 1.0:
			arena.holes.falls(cell, ram_way + Vector3.UP * 0.15)
			broke = true
	if not broke:
		return
	if through < 2:
		ramming = maxf(ramming, 0.2)
	through += 1
	me.rattle(1.3)
	cab.speed.z -= 1.4
	me.neck.speed.x -= 0.8
	arena.play_for_all("hull_breach", me.position + ram_way)

# Whether the front of the coffin reaches the enemy.
func in_reach(e: Node3D) -> bool:
	if e.giant:
		return true
	var off: Vector3 = (e.position - me.position) * Vector3(1, 0, 1)
	return off.dot(ram_way) > -0.2 and off.length() < WIDE + 0.35 + (me.bulk.HEAVY * e.size if me.bulk.is_heavy(e) else me.bulk.ENEMY)

# Steel on an enemy as heavy as the coffin: the coffin stops dead, and everything in there goes on. out: away from the enemy.
func clang(e: Node3D, out: Vector3, fast: float) -> void:
	var hard := clampf(fast / 4.0, 0.6, 2.2)
	var at: Vector3 = me.position - out * (WIDE + 0.1) + Vector3.UP * 1.45
	arena.play_for_all("hull_stop", at, 1.12 - hard * 0.1)
	arena.play("cab_shake", null, 1.1 - hard * 0.09, linear_to_db(hard) * 0.5)
	jars(out, hard)
	for k in 2:
		var sparks = arena.burst(at + Vector3(randfn(0, 0.2), randfn(0, 0.3), randfn(0, 0.2)), Color("ffc060"), int(16 * hard), 0.03)
		sparks.direction = out + Vector3.UP * 0.7
		sparks.spread = 60
		sparks.fastest = 5 + 3 * hard
		sparks.shine = 3
	var dust = arena.burst(me.position - out * 0.8 + Vector3.UP * 0.1, Color("5a5249"), int(14 * hard), 0.16)
	dust.direction = Vector3.UP * 0.5
	dust.spread = 80
	dust.fastest = 4
	dust.damping = 5
	dust.shine = 0
	if not e.boss and not e.giant and e.kind == "brute" and since - swayed > 2.4 and not e.parts: # or the brute would never get to hit back
		swayed = since
		e.stagger(-out, 12)
	elif e.pieces and not e.giant:
		e.trunk.speed += Vector3(4, randf_range(-3, 3), 0)

# How the clang feels at the levers: the cabin, the arms and the player's head go on the way the coffin was going.
func jars(out: Vector3, hard: float) -> void:
	var by: Vector3 = me.basis.inverse() * out
	me.rattle(0.55 * hard)
	cab.speed -= by * 1.5 * hard
	cab_turn.speed += Vector3(-by.z, 0, by.x) * 1.8 * hard
	lag.speed += Vector3(-by.z * 2.4, by.x * 1.5, randf_range(-1, 1)) * hard
	lean.speed += Vector3(-by.z, 0, by.x) * 1.4 * hard
	me.body.speed -= by * 0.9 * hard
	me.neck.speed += Vector3(-by.z * 0.9, 0, by.x * 0.7) * hard

# The coffin leans on a brute that stands firm.
func grinds(_e: Node3D, out: Vector3) -> void:
	me.rattle(0.22)
	cab.speed += Vector3(randfn(0, 0.2), randfn(0, 0.2), 0)
	contact_sound = 0.08
	if not is_instance_valid(grind):
		grind = arena.sounds.play_on("hull_grind", me.position - out + Vector3.UP, 1.0, 0.0, self)
	if is_instance_valid(grind):
		grind.global_position = me.position - out + Vector3.UP
	if Engine.get_physics_frames() % 6 == 0:
		var grit = arena.burst(me.position - out * 0.9 + Vector3.UP * randf_range(0.8, 1.9), Color("ffb050"), 4, 0.02)
		grit.shine = 2.5
		grit.direction = out + Vector3.UP
		grit.fastest = 3

# An enemy of the player's size, walked into. An enemy right in front goes down, and the coffin's next step lands on that enemy. An enemy to the side is only shoved.
func tramples(e: Node3D, way: Vector3, fast: float) -> void:
	var side: Vector3 = me.bulk.side_of(e, way)
	var off := absf((e.position - me.position).dot(way.cross(Vector3.UP)))
	var under: bool = off < 0.5 or e.crawling or e.reeling > 0
	jars(-way, 0.32 if under else 0.2)
	arena.play("hull_body" if under else "hull_glance", e.position)
	if under:
		arena.spray(e.middle(), (way + Vector3.UP * 0.3).normalized(), 0.9)
		e.hurt(int(12 * sqrt(arena.Enemy.toughness(arena.wave))))
		if not e.parts:
			me.bulk.floors(e, (way + side * 0.25).normalized(), 2.0 + fast * 0.6)
	else:
		e.stagger(side + way * 0.4, 9)

# Three hundred kilos of brute, bowled over. The whole weight hits the glass, and the coffin stands still.
func bowls_over(e: Node3D) -> void:
	clang(e, -ram_way, RAM.speed * 0.75)
	arena.play("hull_bowl", e.position)
	splash(14)
	for side: float in [-1, 1]: # past the glass on both sides, so the player sees the brute fall
		arena.spray(e.middle() + Vector3.UP * 0.3, (ram_way.cross(Vector3.UP) * side + Vector3.UP * 0.5 - ram_way * 0.4).normalized(), 1.6)
	if e.pieces and e.rising <= 0:
		e.wound(0, Vector3(randf_range(-0.1, 0.1), 0.05, -0.1), 90)
	if not e.parts:
		e.bowled(ram_way)

# Bodies on the floor don't stop the coffin, but bodies don't go through the coffin's legs either: the coffin pushes the bodies along until a foot comes down on a body.
func shoves(flat: Vector3) -> void:
	if flat.length() < 0.8 or not me.is_on_floor():
		return
	var way := flat.normalized()
	for group: String in ["enemies", "bodies"]:
		for e: Node3D in arena.near(me.position + way * 0.6, 1.9, group):
			if e == gripped or not e.parts or e.held > 0:
				continue
			for b: RigidBody3D in e.parts:
				var off: Vector3 = (b.position - me.position) * Vector3(1, 0, 1)
				if off.length() < 1.05 and off.dot(way) > 0.2 and b.position.y < me.position.y + 1.4 and b.linear_velocity.dot(way) < flat.length() * 1.15:
					b.apply_central_impulse((way * 1.1 + off.normalized() * 0.5 + Vector3.UP * 0.12) * b.mass)

# Crates don't stop the coffin.
func break_through(flat: Vector3) -> void:
	if flat.length() < 0.8:
		return
	var way := flat.normalized()
	for side: float in [-0.55, 0.0, 0.55]:
		var at: Vector3 = me.position + way * 1.2 + way.cross(Vector3.UP) * side
		var cell := Arena.cell_at(at)
		if arena.map.get(cell) == "c" and absf(me.position.y - ground()) < 1.0:
			arena.smash(cell, way)
			me.velocity *= 0.75
			me.rattle(0.5)
			cab.speed.z += 0.6
			me.body.speed.z += 0.25

# --- The coffin's feet ---

# One after the other. Each foot stays where the foot is put, and lands where the foot will be needed.
func walk(delta: float) -> void:
	facing = me.rotation.y
	var flat := Vector3(me.velocity.x, 0, me.velocity.z)
	for f in feet:
		f.was = f.at
	if in_air > 0.05 or (feet[0].at - me.position).length() > 3: # the feet hang
		for i in 2:
			feet[i].at = (feet[i].at + me.velocity * delta).lerp(me.position + home(i) + Vector3.UP * (0.02 if in_air > 0.05 else 0.0) - flat * 0.04 + Basis(Vector3.UP, facing) * Vector3(0, 0, 0.1), 1 - exp(-delta * 14))
			feet[i].yaw = facing
			feet[i].t = 1.0
			if (feet[i].at - me.position).length() > 3:
				feet[i].at = me.position + home(i)
				feet[i].was = feet[i].at
		return
	var moving := flat.length() > 0.5
	if stepping < 0:
		rests -= delta
		if rests > 0:
			return
		var worst := -1
		var most := 0.16 if moving else 0.24
		for i in 2:
			var off: float = ((feet[i].at - me.position - home(i)) * Vector3(1, 0, 1)).length() + absf(angle_difference(feet[i].yaw, facing)) * 0.45
			if off > most:
				most = off
				worst = i
		if worst < 0:
			return
		stepping = next_foot if moving else worst
		feet[stepping].from = feet[stepping].at
		feet[stepping].t = 0.0
	var f := feet[stepping]
	f.t = minf(f.t + delta / (STEP if ramming <= 0 else 0.12), 1)
	var to: Vector3 = me.position + home(stepping) + flat * (STEP + PLANTED) * 0.62 + flat * STEP * (1 - f.t)
	var ground: Dictionary = arena.ray(Vector3(to.x, me.position.y + 0.9, to.z), Vector3(to.x, me.position.y - 0.9, to.z), Arena.SOLID)
	to.y = ground.position.y if ground else me.position.y
	var u := smoothstep(0, 1, f.t)
	f.at = f.from.lerp(to, u) + Vector3.UP * sin(pow(f.t, 1.4) * PI) * (0.3 if moving else 0.16)
	f.yaw = lerp_angle(f.yaw, facing, 1 - exp(-delta * 14))
	if f.t >= 1:
		f.at = to
		stomp(to, 1.0 if moving else 0.6)
		next_foot = 1 - stepping
		stepping = -1
		rests = PLANTED

func stomp(at: Vector3, hard: float) -> void:
	var side := 1.0 if stepping == 0 else -1.0
	arena.play("foot_piston", null, randf_range(0.86, 1.01), linear_to_db(hard) + 1)
	if arena.coop:
		arena.coop.net.tell("heard", ["foot_piston", at, 0.91, 0.0])
	me.rattle(0.32 * hard)
	me.body.speed += Vector3(side * 0.12, -0.75 * hard, 0)
	me.neck.speed += Vector3(-0.1, 0, -side * 0.09) * hard
	cab.speed += Vector3(side * 0.1, -0.7 * hard, 0)
	cab_turn.speed += Vector3(0.1, 0, side * 0.3) * hard
	lag.speed += Vector3(-0.7, side * 0.3, side * 0.5) * hard
	lean.speed += Vector3(0.2, 0, -side * 0.5) * hard
	for k in 2:
		var dust = arena.burst(at + Vector3.UP * 0.05, Color("5a5249").darkened(randf() * 0.3), 7, 0.13)
		dust.direction = Vector3(side * (k * 2 - 1), 0.25, 0)
		dust.spread = 60
		dust.slowest = 1.5
		dust.fastest = 5 * hard
		dust.damping = 9
		dust.life = 0.6
		dust.shine = 0
		dust.shrinks = true
	for x: float in [-0.22, 0.22]: # and the coffin coughs
		var smoke = arena.burst(me.position + me.basis * Vector3(x, TALL, 0.62), Color("26221f"), 2, 0.14)
		smoke.direction = Vector3.UP
		smoke.spread = 15
		smoke.fastest = 1.6
		smoke.gravity = 0.9
		smoke.life = 1.3
		smoke.shine = 0
	var tough := sqrt(arena.Enemy.toughness(arena.wave))
	for e: Node3D in arena.near(at, 2.0):
		if e.rising > 0.8 or e == gripped:
			continue
		var out: Vector3 = (e.position - at) * Vector3(1, 0, 1)
		var far := out.length()
		if far < 1.0 and (e.crawling or e.kind == "leech" or e.parts and not e.boss):
			arena.later.append([get_instance_id(), "squash", [e, int(260 * tough)]])
			me.body.speed.y += 0.3
		elif far < 1.5 and randf() < 0.45 * hard:
			e.stagger(out, 6)
	arena.rest.crushed(at, 0.9)
	for e: Node3D in arena.near(at, 1.6, "bodies"): # and the dead burst
		for b: RigidBody3D in e.parts:
			var off := (b.position - at) * Vector3(1, 0, 1)
			if off.length() < 0.75 and not b.freeze:
				b.apply_central_impulse((off.normalized() * 3 + Vector3.UP * 2) * b.mass)
				if not e.burst and e.rising <= 0 and e.pieces:
					arena.later.append([get_instance_id(), "squash", [e, 1]])

func move_head(delta: float, before: Vector3) -> void:
	var by := (me.basis.inverse() * (me.velocity - before) * Vector3(1, 0, 1)).limit_length(2)
	me.body.speed -= by * 0.12
	cab.speed -= by * 0.3
	lean.speed += Vector3(by.z * 0.5, 0, -by.x * 0.5)
	me.breath += delta * 1.6
	me.neck.step(Vector3.ZERO, delta)
	me.body.step(Vector3.ZERO, delta)
	var much: float = arena.hud.movement.value
	me.swayed = me.body.at
	me.head.position = Vector3(0, HIP + EYES.y - sink, EYES.z) + (me.body.at + Vector3(0, sin(me.breath) * 0.004, 0) + over.leans_out()) * much
	me.head.rotation = (me.neck.at + over.leans(me.basis)) * much
	me.velocity_was = me.velocity
	me.pace = clampf(me.velocity.length() / SPEED, 0, 1)

# --- The coffin's right arm ---

func cannon(delta: float, trigger: bool) -> void:
	jammed -= delta
	wait -= delta
	flash -= delta
	trigger = trigger and jammed <= 0
	spin = move_toward(spin, float(trigger), delta * (4.5 if trigger else 1.1))
	spun += spin * delta * 34
	barrel_motor = arena.sounds.barrels(look.gun, barrel_motor if is_instance_valid(barrel_motor) else null, spin, trigger) # louder sounds may have taken the motor's place
	if trigger and spin > 0.8 and wait <= 0:
		fire()
	elif not trigger:
		heat = maxf(heat - delta * (0.3 if jammed <= 0 else 0.5), 0)
	if jammed > 0 and Engine.get_physics_frames() % 4 == 0:
		var vent = arena.burst(look.gun.global_position + me.camera.global_basis * Vector3(0, 0.2, -0.3), Color("c8cac4"), 5, 0.1)
		vent.direction = Vector3.UP
		vent.fastest = 3
		vent.life = 0.7
		vent.shine = 0

func fire() -> void:
	wait = RATE
	flash = 0.035
	heat += HEATS
	var cam: Transform3D = me.camera.global_transform
	var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * SPREAD
	var dir := (aim_way() + cam.basis.x * off.x + cam.basis.y * off.y).normalized()
	var hurts := int(SHOT * sqrt(arena.Enemy.toughness(arena.wave)))
	var skip: Array[RID] = []
	if is_instance_valid(gripped):
		skip = rids_of(gripped)
	var shot: Dictionary = me.shots.trace(dir, 1, cam.origin, 90.0, skip)
	var s := {damage = hurts}
	me.shots.maul(shot.dead, s, dir)
	var head := false
	for hit: Dictionary in shot.hits:
		head = head or hit.head
		me.shots.deal(hit, s, dir, hurts)
		if hit.position.distance_to(cam.origin) < 2.6:
			splash(2)
	if shot.hits:
		arena.hud.hit_marker(head)
	var tip: Vector3 = look.barrels.global_transform * Vector3(0, 0, -0.85)
	arena.tracer(tip, shot.end, Color("ffc060"), 0.045, 0.05)
	blaze.go()
	Fire.smokes(arena, "minigun", 0, Color.WHITE, tip, dir)
	if shot.wall:
		arena.hits_wall(shot, hurts, dir, true, 2.0)
		arena.burst(shot.end, Color("ffc060"), 7)
		var chips = arena.burst(shot.end, Color("4a453e"), 5, 0.07)
		chips.direction = shot.normal
		chips.fastest = 5
		if randf() < 0.3:
			arena.play("heavy_round", shot.end)
	arena.brass.out("minigun", look.gun.global_transform * Vector3(0, 0.22, -0.4), cam.basis.x, me.velocity)
	gun_push.speed += Vector3(randf_range(-0.4, 0.4), randf_range(0.1, 0.5), 3.6)
	me.neck.speed += Vector3(0.09, randf_range(-0.07, 0.07), randf_range(-0.05, 0.05))
	cab.speed += Vector3(randf_range(-0.12, 0.12), randf_range(-0.12, 0.12), 0.18)
	me.rattle(0.3)
	arena.play("gatling", null, 0.94 + heat * 0.1)
	if arena.coop and Engine.get_physics_frames() % 2 == 0:
		arena.coop.net.tell("heard", ["gatling", me.position, 0.95, 0.0])
	if heat >= 1: # the cannon glows, and has to cool down
		jammed = JAMS
		heat = 1.0
		arena.play("vent_gun")
		gun_push.speed.y -= 1.5

# Where the coffin's arms point, which is only where the player looks once the arms have caught up. between: from the last step to this step.
func aim_way(between := 1.0) -> Vector3:
	return me.camera.global_basis * (behind(between) * Vector3.FORWARD)

# How far the arms are behind the player's eyes, also behind what the player has turned since the last step.
func behind(between: float) -> Basis:
	return Basis.from_euler(left_behind(lag_was.lerp(lag.at, between)))

func left_behind(at: Vector3) -> Vector3:
	var by := Vector3(me.turned.y, me.turned.x, me.turned.x * 0.35)
	for i in 3:
		at[i] += by[i] * clampf(1 - at[i] * signf(by[i]) / [0.4, 0.55, 0.3][i], 0, 1)
	return at

func rids_of(e: Node3D) -> Array[RID]:
	var all: Array[RID] = [e.get_rid()]
	for b: RigidBody3D in e.parts:
		all.append(b.get_rid())
	return all

# --- The coffin's left arm ---

# Right click: the fist shoots out. An enemy the fist gets hold of hangs before the player's eyes for as long as the player keeps the fist closed: let go and the fist
# throws the enemy where the player looks, keep on and the fist crushes the enemy.
func punch(delta: float, now: bool, holds: bool) -> void:
	fist += delta
	if now and fist > PUNCH.over and not gripped:
		fist = 0.0
		landed = false
		ram_push.speed += Vector3(0, 0.6, 2.4) # back, first
		lag.speed.y += 1.5
		arena.play("cock_fist")
	var to := 0.0
	if gripped:
		to = 0.0
	elif fist < 0.07:
		to = -0.12
	elif fist < 0.26:
		to = 1.0
	reach = move_toward(reach, to, delta * (13.0 if to > reach else 4.5))
	jaws = lerpf(jaws, vise.open() if gripped else 1.0 if fist < PUNCH.hits else 0.0 if fist < 0.4 else 0.4, 1 - exp(-delta * 22))
	if fist >= PUNCH.hits and not landed:
		landed = true
		hits_home(holds)
	brings = move_toward(brings, float(gripped != null), delta * 4)
	if gripped:
		hold(delta, holds)

func claw() -> Vector3:
	return look.fist.global_transform * Vector3(0, 0, -0.42)

func hits_home(holds: bool) -> void:
	var eye: Vector3 = me.camera.global_position
	var ahead := aim_way()
	var flat := (ahead * Vector3(1, 0, 1)).normalized()
	var tough := sqrt(arena.Enemy.toughness(arena.wave))
	me.body.speed.z -= 0.6
	cab.speed.z -= 0.9
	me.rattle(0.4)
	arena.play("piston")
	var found: Array = []
	for e: Node3D in arena.near(me.position, PUNCH.reach + 0.8):
		var to: Vector3 = e.position + Vector3.UP * (0.4 if e.crawling or not e.pieces else 1.1) * e.size - eye
		var way := (e.position - me.position) * Vector3(1, 0, 1)
		if e.rising < 0.8 and way.length() < PUNCH.reach + e.size - 1 and (to.normalized().dot(ahead) > 0.72 or way.length() < 1.2 and way.dot(flat) > 0) and not arena.ray(eye, eye + to * 0.9, Arena.WORLD):
			found.append([to.normalized().dot(ahead), e])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var tip := eye + ahead * 2.4
	var cell: Vector2i = arena.cell_of(tip)
	if arena.map.get(cell) == "c" and tip.y < ground() + 1.6:
		arena.smash(cell, flat)
	arena.shakes(eye + ahead * 1.8, 1.5, 0.35) # the fist can tear at a chain too
	if not found:
		var wall: Dictionary = arena.ray(eye + Vector3.DOWN * 0.5, eye + Vector3.DOWN * 0.5 + ahead * 2.6, Arena.WORLD)
		if wall:
			arena.stains.crater(wall.position, wall.normal, ahead, true)
			arena.holes.shot(wall.position + ahead * 0.1, 0.8, ahead)
			arena.play("iron_wall", wall.position, 1.07)
			me.rattle(0.8)
		return
	arena.hud.hit_marker(false)
	me.rattle(0.8)
	var first: Node3D = found[0][1]
	if holds and not first.boss and first.frozen <= 0 and not (first.kind == "brute" and (first.parts or first.crawling)): # the fist can't lift a brute that lies on the floor
		take_hold(first)
		found.pop_front()
	arena.sounds.iron_punch(first, found)
	for k in mini(found.size(), 5):
		var e: Node3D = found[k][1]
		arena.spray(e.position + Vector3.UP * 1.1, (ahead + Vector3.UP * 0.4).normalized(), 2.2)
		if e.giant:
			e.bash(me.position)
		elif e.pieces and e.rising <= 0 and k == 0:
			e.wound(0, Vector3(randf_range(-0.1, 0.1), 0.05, -0.08), 90)
		e.hurt(int(PUNCH.hurts * tough) * (4 if e.boss else 1))
		if e.boss:
			e.stagger(flat, 20)
		else:
			arena.later.push_front([e.get_instance_id(), "launch", [flat + (e.position - me.position).normalized() * 0.4, 24.0]])

func take_hold(e: Node3D) -> void:
	if e.kind == "brute":
		if arena.coop and not e.lives_here():
			arena.coop.take(e)
	else:
		e.grab(claw())
		if e.held <= 0:
			return
		e.set("orbit", Vector3.ZERO)
		e.set("orbit_speed", 0.0)
	gripped = e
	vise.takes(e)
	arena.play("claw_lock")
	arena.play("vise_gasp", e.position, e.throat)

func hold(delta: float, holds: bool) -> void:
	if not vise.is_there():
		gripped = null
		vise.lets_go()
		return
	vise.step(delta)
	if not vise.is_there(): # the squeeze was too much for the enemy
		gripped = null
		vise.lets_go()
	elif vise.is_done():
		crush()
	elif not holds and vise.t > 0.12:
		let_go(true)

func crush() -> void:
	var e := gripped
	var piece: int = vise.by
	var at := claw()
	gripped = null
	fist = 0.3
	arena.play("vise_burst" if piece < 0 else "vise_tear", at)
	arena.play("vise_spray")
	me.rattle(1.1)
	cab.speed.z += 1.6
	cab_turn.speed += Vector3(1.2, 0, randf_range(-1.5, 1.5))
	me.neck.speed.x += 1.2
	lag.speed.x += 2.0
	splash(26)
	runs_down(5)
	for k in 4:
		arena.spray(at, (me.camera.global_basis * Vector3(randfn(0, 0.8), randf_range(0, 1), 0.7)).normalized(), 2.6)
	vise.lets_go()
	if piece >= 0:
		tears_off(e, piece)
		return
	e.held = 0
	e.kick = -me.basis.z * 2 + Vector3.UP * 2
	e.hurt(e.health + e.max_health * 2)
	if is_instance_valid(e) and e.health > 0: # only the stone broke (gargoyle.gd)
		e.hurt(e.health + e.max_health * 2)
	if e.pieces and e.health <= 0 and not e.burst:
		arena.later.append([e.get_instance_id(), "blow_apart", [0.95]])

# What the claw had of a brute. Without a head the brute is dead, and without an arm the brute is on the floor.
func tears_off(e: Node3D, piece: int) -> void:
	var way: Vector3 = -me.basis.z
	if piece == 1:
		e.kick = way * 3
		e.pop(1)
		e.hurt(e.health + e.max_health)
		return
	if not e.pieces[piece].has("gone"):
		e.sever(piece, -way * 2 + Vector3.UP * 3)
		e.lose(piece)
	e.hurt(int(e.max_health * 0.5))
	if is_instance_valid(e) and e.health > 0 and not e.parts:
		e.bowled(way)

# hurls: where the player looks. Otherwise the enemy only falls out.
func let_go(hurls: bool) -> void:
	var e := gripped
	var heavy: bool = vise.by >= 0
	gripped = null
	vise.lets_go()
	if not is_instance_valid(e) or e.health <= 0:
		return
	if heavy: # the heavy enemy stays there
		if hurls:
			e.stagger(-me.basis.z, 14)
			cab.speed.z -= 0.8
		return
	if not hurls:
		e.held = 0.1
		return
	fist = 0.08 # out the enemy goes, with the fist behind
	landed = true
	me.body.speed.z -= 0.8
	cab.speed.z -= 1.2
	me.neck.speed.x -= 0.5
	var was: Array = me.caught
	me.caught = [e]
	me.shots.fling({damage = int(PUNCH.throws * sqrt(arena.Enemy.toughness(arena.wave)))})
	me.caught = was
	arena.play("sling")

# --- What the coffin takes ---

# In your place. from: where the blow comes from.
func hit(damage: int, at: Vector3) -> void:
	if not worn() or last_hit < (HURT_DELAY if damage > 12 else 0.35): # acid and fire try to hurt at every step
		return
	last_hit = 0
	hull -= damage
	var side: Vector3 = me.to_local(at)
	side.y = 0
	side = side.normalized()
	arena.hud.hurt_flash(atan2(side.x, -side.z))
	var hard := clampf(damage / 25.0, 0.5, 2.0)
	me.rattle(0.55 * hard)
	me.body.speed -= side * 0.45 * hard
	me.neck.speed += Vector3(-side.z * 0.5, 0, side.x * 0.6) * hard
	cab.speed -= side * 1.1 * hard
	cab_turn.speed += Vector3(-side.z, 0, side.x) * 1.4 * hard
	lean.speed += Vector3(-side.z, 0, side.x) * 0.8 * hard
	if damage > 30: # a boss, or worse
		me.velocity -= me.basis * side * 5
		over.shoved(-(me.basis * side), arena.near(at, 3.0).any(func(e: Node3D) -> bool: return e.boss or e.giant))
	var spot: Vector3 = me.position + me.basis * side * 0.85 + Vector3.UP * (randf_range(1.2, 2.3) if side.z > -0.5 else randf_range(1.0, 1.6))
	var sparks = arena.burst(spot, Color("ffc060"), 16, 0.028)
	sparks.direction = me.basis * side
	sparks.fastest = 6
	arena.play("hull_hit", null, 0.91, -6 if side.z < -0.3 else 0)
	if side.z < -0.3 and at.distance_to(me.position) < 3 and damage > 5: # the enemy's hands leave something on the glass
		var hand := spot_of(at + Vector3.UP * 1.9)
		smear(hand)
		arena.play("pane_hand", me.camera.global_transform * Vector3(hand.x, hand.y, -0.5))
	var stage := 4 - int(ceilf(share() * 4.6 - 0.35)) # the first at three quarters or so
	var spot_on := Vector2(clampf(side.x * 0.45 + randfn(0, 0.12), -0.52, 0.52), randf_range(-0.2, 0.24)) # on the side the blow came from
	if spot_on.length() < 0.16: # never right in the middle
		spot_on = Vector2(signf(side.x) * 0.24, spot_on.y)
	while cracked < clampi(stage, 0, 4):
		crack(spot_on)
		spot_on *= Vector2(-0.8, -0.7)
	if damage > 12:
		pane.scared = maxf(pane.scared, 2.5 * hard)
		if side.z < 0.2 and randf() < 0.5:
			pane.crack(spot_on, 0.08 * hard)
	if hull <= 0 and mood == "worn":
		go_critical()
	elif Nails.has("steam") and boiler <= 0 and arena.near(me.position, BOILS.near).size() >= BOILS.many:
		boils()

# Hot steam out of every seam, all round, and every enemy who hangs on the coffin flies.
func boils() -> void:
	boiler = BOILS.again
	arena.play_for_all("ejector", me.position + Vector3.UP * 1.5)
	arena.play("escape_air")
	me.rattle(1.1)
	cab.speed.y += 1.6
	for k in 24: # in small drops, or steam looks like stones before the glass
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 24)
		var s = arena.burst(me.position + way * 1.25 + Vector3.UP * [0.4, 1.1, 1.8, 2.4][k % 4], Color(["eef2ee", "c8cec8"][k % 2]), 34, 0.1)
		s.direction = way + Vector3.UP * 0.12
		s.spread = 24
		s.slowest = 3
		s.fastest = 17
		s.damping = 9
		s.gravity = 1.6
		s.life = 1.2
		s.shine = 0.3
		s.shrinks = true
	var hurts := int(BOILS.hurts * sqrt(arena.Enemy.toughness(arena.wave)))
	for e: Node3D in arena.near(me.position, BOILS.reach):
		if e.rising > 0:
			continue
		var out: Vector3 = ((e.position - me.position) * Vector3(1, 0, 1)).normalized()
		if e.boss or e.slams:
			e.stagger(out, BOILS.power)
			e.hurt(hurts)
		else:
			arena.hurl(e, out, BOILS.power, hurts)

# Where something out there is on the glass, as the player sees the glass.
func spot_of(at: Vector3) -> Vector2:
	var seen: Vector3 = me.camera.global_transform.affine_inverse() * at
	var far := maxf(-seen.z, 0.5)
	return Vector2(clampf(seen.x / far * 0.467, -0.42, 0.42), clampf(seen.y / far * 0.467, -0.18, 0.2))

# Acid that hits the coffin's front.
func burnt(at: Vector3) -> void:
	if worn() and (me.global_transform.affine_inverse() * at).z < 0:
		pane.blot(spot_of(at), 0.05, Pane.SLIME)
		pane.splash(8, Pane.SLIME, spot_of(at))
		arena.play("pane_bite")

# Enemies are a head shorter than the coffin. So an enemy that hits the coffin from ahead jumps up at the glass for the blow, and the player sees a face and two hands there.
func climb_up(delta: float) -> void:
	for e: Node3D in arena.near(me.position, 2.8):
		var off: Vector3 = (e.position - me.position) * Vector3(1, 0, 1)
		if e not in climbers and e.pieces and e.lives_here() and e.strike < e.wind_up and not e.crawling and not e.parts and not me.bulk.is_heavy(e) and off.normalized().dot(-me.basis.z) > 0.55:
			climbers.append(e)
	for i in range(climbers.size() - 1, -1, -1):
		var e: Variant = climbers[i]
		if not is_instance_valid(e) or e.parts or e.health <= 0 or not e.body:
			if is_instance_valid(e) and e.body:
				e.body.position = Vector3.ZERO
			climbers.remove_at(i)
			continue
		var u := clampf(e.strike / (e.wind_up + e.STRIKE * 0.8), 0, 1)
		var jumps := Vector3(0, 0.6, -0.45) * sin(pow(u, 0.75) * PI) if worn() and u < 1 else Vector3.ZERO
		e.body.position = e.body.position.lerp(jumps, 1 - exp(-delta * 20))
		if jumps == Vector3.ZERO and e.body.position.length() < 0.02:
			e.body.position = Vector3.ZERO
			climbers.remove_at(i)

func crack(at := Vector2(randf_range(0.2, 0.5) * (-1.0 if randf() < 0.5 else 1.0), randf_range(-0.2, 0.24))) -> void:
	pane.crack(at, 0.45 + 0.18 * cracked)
	cracked += 1
	arena.play("pane_split", me.camera.global_transform * Vector3(at.x, at.y, -0.5), 1.41 - 0.16 * cracked)
	cab_turn.speed.z += randf_range(-2, 2)
	for k in 2:
		var chips = arena.burst(me.camera.global_transform * Vector3(randf_range(-0.3, 0.3), randf_range(-0.1, 0.2), -0.42), Color("dcebea"), 9, 0.007)
		chips.fastest = 0.9
		chips.direction = me.camera.global_basis.z
		chips.life = 0.6

# A parasite that jumps at your face finds a window there.
func splat(e: Node3D) -> void:
	var where: Vector3 = me.camera.global_transform.affine_inverse() * (e.position + Vector3.UP * 0.2)
	var there := Vector2(clampf(where.x, -0.3, 0.3), clampf(where.y, -0.15, 0.15))
	pane.blot(there, 0.045, Pane.SLIME)
	pane.splash(18, Pane.SLIME, there)
	splash(6)
	pane.crack(there, 0.12)
	arena.play("pane_bug")
	arena.spray(e.position, -me.camera.global_basis.z, 1.0)
	hit(18, e.position)
	e.velocity = -me.basis.z * 4 + Vector3.UP * 3
	e.hurt(int(e.max_health * 0.5))

# The wave of a KABOOM. from: which way the wave comes from.
func rocked(way: Vector3) -> void:
	me.shake = 2.0
	if over.falls():
		return
	dark = 0.9
	var side: Vector3 = me.basis.inverse() * way
	me.body.speed -= side * 1.6
	me.neck.speed += Vector3(-side.z * 1.8, 0, side.x * 1.8)
	cab.speed -= side * 3.0
	cab_turn.speed += Vector3(-side.z, 0, side.x) * 4
	me.velocity -= way * 9
	arena.play("rocked")
	if worn():
		hull = maxf(hull - whole * 0.35, 1)
		for k in 2:
			if cracked < 4:
				crack()
		over.shoved(-way, true, true)

func swept(way: Vector3) -> void: # the coffin weighs four tons. If the player is inside, `rocked` does the work
	if mood == "open":
		lean.speed += Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		over.shoved(way, true, true)

func complain(delta: float) -> void:
	if mood == "worn" and left <= 0:
		go_critical()
	if mood == "critical" and t >= CRITICAL:
		eject()
		return
	var worst := minf(share() / LOW, left / LASTS / 0.14)
	if mood == "critical":
		worst = 0
		if Engine.get_physics_frames() % 5 == 0:
			var fire = arena.burst(me.position + me.basis * Vector3(randfn(0, 0.5), randf_range(0.6, 2.4), randf_range(0.3, 0.9)), Color("ff8a30"), 8, 0.12)
			fire.shine = 2
		me.rattle(0.35 + t * 0.4)
	elif share() < 0.5 and Engine.get_physics_frames() % 9 == 0:
		var smoke = arena.burst(me.position + me.basis * Vector3(randfn(0, 0.3), 2.3, 0.6), Color("2c2826"), 3, 0.25)
		smoke.direction = Vector3.UP
		smoke.life = 1.4
		smoke.gravity = 1.0
	if worst >= 1:
		return
	beeps -= delta
	if beeps <= 0:
		beeps = 0.16 if mood == "critical" else lerpf(0.4, 0.9, worst)
		arena.play("alarm", null, 1.34 if mood == "critical" else 0.91, 0 if mood == "critical" else -4)

# R, or no fuel, or no hull: there's no way back from this.
func go_critical() -> void:
	turn_to("critical")
	beeps = 0
	arena.hud.announce("THE COFFIN IS GOING UP", true)
	arena.play("meltdown")
	steam(24)

# Out through the lid, high over all enemies, and then the coffin goes off.
func eject() -> void:
	let_go(true)
	var over: Dictionary = arena.ray(me.position + Vector3.UP * 2, me.position + Vector3.UP * 4.4, Arena.SOLID)
	turn_to("bomb")
	get_off()
	look.lid.hide()
	arena.gib_body(copy_of("lid"), look.lid.global_transform, look.lid.get_aabb(), -Basis(Vector3.UP, facing).z * 14 + Vector3.UP * 7, Arena.coat)
	me.position.y += 1.1 if not over else 0.2
	me.velocity = me.basis.z * 7 + Vector3.UP * (8.5 if not over else 3.0)
	me.safe = 2.2
	me.dodged = 0.0
	me.in_air = 0.2
	me.shake = 1.4
	me.neck.speed += Vector3(-2.2, 0, 0.8)
	me.body.speed.y -= 1.4
	arena.play_for_all("ejector", position + Vector3.UP * 2)
	arena.play("escape_air")

func copy_of(name: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = look[name].mesh
	return m

func tick(delta: float) -> void:
	sink_was = sink
	lean_was = lean.at
	sink = lerpf(sink, KNEELS * 0.8, 1 - exp(-delta * 4))
	lean.step(Vector3(0.25, 0, 0.12), delta)
	if Engine.get_physics_frames() % 2 == 0:
		var fire = arena.burst(position + Vector3(randfn(0, 0.3), randf_range(0.8, 2.4), randfn(0, 0.3)), Color("ffb040"), 7, 0.2)
		fire.shine = 3
		fire.direction = Vector3.UP
		fire.fastest = 7
	if t >= FUSE:
		go_off()

func go_off() -> void:
	var at := position + Vector3.UP
	for name: String in look:
		if name in ["eye", "lid"] or not look[name].mesh:
			continue
		var m: MeshInstance3D = look[name]
		var out := (m.global_transform * m.get_aabb().get_center() - at).normalized()
		arena.gib_body(copy_of(name), m.global_transform, m.get_aabb(), (out + Vector3(randfn(0, 0.4), randf_range(0.5, 1.2), randfn(0, 0.4))) * randf_range(7, 14), Arena.coat)
	dent(position, 7)
	arena.blast(at, BOMB.reach, int(BOMB.hurts * arena.Enemy.toughness(arena.wave)), true, "core_burst")
	for e: Node3D in arena.near(position, BOMB.reach * 0.65): # and here nobody loses only a leg
		if e.rising < 0.8:
			arena.later.append([e.get_instance_id(), "hurt", [int(BOMB.hurts * arena.Enemy.toughness(arena.wave))]])
	arena.explode(at + Vector3.UP * 1.5, 4.5, "plate_rain")
	me.rattle(clampf(2.2 - at.distance_to(me.position) / 12, 0, 1.9))
	for k in 3: # the wreck burns on for a while
		var ember = arena.burst(at, Color(["ff6a18", "ffb040", "2c2826"][k]), 40, [0.3, 0.1, 0.5][k])
		ember.direction = Vector3.UP
		ember.spread = 70
		ember.slowest = 3
		ember.fastest = [14, 20, 7][k]
		ember.life = [1.0, 1.8, 2.6][k]
		ember.shine = [2.5, 4.0, 0.0][k]
	queue_free()

func _exit_tree() -> void:
	Arena.rid(mark)
	if is_instance_valid(cabin) and not cabin.get_parent():
		cabin.free()

# --- How the coffin looks ---

func move_arms(delta: float) -> void:
	lag.at = left_behind(lag.at)
	lag_was = lag.at
	cab_turn.at += Vector3(me.turned.y, me.turned.x, 0) * 0.2
	me.turned = Vector2.ZERO
	lag.step(Vector3.ZERO, delta, 1.0 + 0.5 * float(flash > 0)) # the coffin digs in to fire
	gun_push.step(Vector3.ZERO, delta)
	ram_push.step(Vector3.ZERO, delta)
	lean.step(over.leans(me.basis), delta)
	var eye: Vector3 = me.position + Vector3.UP * (HIP + EYES.y - 0.5)
	var ahead: Vector3 = -me.camera.global_basis.z
	var wall: Dictionary = arena.ray(eye, eye + ahead * 1.75, Arena.WORLD) if worn() else {}
	close = lerpf(close, clampf(1 - eye.distance_to(wall.position) / 1.75, 0, 0.6) if wall else 0.0, 1 - exp(-delta * 12))
	var breath := Vector3(0, sin(me.breath * 1.3) * 0.006, 0)
	held[0] = Transform3D(Basis.from_euler(Vector3(close * 0.5, 0, 0)), Vector3(0, -0.14, -0.26 + close * 0.9) + gun_push.at * 0.5 + breath)
	var up := smoothstep(0, 1, brings)
	held[1] = Transform3D(Basis.from_euler(Vector3(close * 0.5, 0, 0)), Vector3(0, -0.14, -0.26 + close * 0.9) + ram_push.at * 0.6 + breath)
	if up > 0: # the claw comes up in front of the glass with the enemy that hangs inside
		var sees: Transform3D = me.camera.global_transform.orthonormalized()
		var shoulder := Transform3D(sees.basis, sees.origin + Basis(Vector3.UP, me.rotation.y) * Vector3(-0.64, -0.36, 0.02))
		held[1] = held[1].interpolate_with((shoulder.affine_inverse() * sees * vise.grip).translated(ram_push.at * 0.6), up)

func move_cabin(delta: float) -> void:
	if worn(): # the coffin's engine never runs quite smoothly
		var rough: float = 0.02 + 0.03 * me.pace + 0.05 * float(burning > 0 or ramming > 0) + 0.06 * float(mood == "critical")
		cab.speed += Vector3(randfn(0, rough), randfn(0, rough) + sin(since * 31) * 0.02, 0)
	cab.step(Vector3.ZERO, delta)
	cab_turn.step(Vector3.ZERO, delta)
	var much: float = arena.hud.movement.value
	cab_now = Transform3D(Basis.from_euler(cab_turn.at.limit_length(0.2) * 0.5 * much), cab.at.limit_length(0.12) * 0.42 * much)
	# What hangs from the roof of the cabin has a separate weight.
	var push := Vector2(cab.speed.x, cab.speed.z) * 0.5
	swing_speed += (-swings * 70 - swing_speed * 1.6 + push * 60) * delta
	swings = (swings + swing_speed * delta).limit_length(1.0)
	dark -= delta
	if cabin.visible:
		pane.step(delta)

# A hand slid down there.
func smear(where := Vector2(randf_range(-0.36, 0.36), randf_range(-0.05, 0.16))) -> void:
	pane.smear(where)

# Whatever flies at the player's face ends on the glass, and nothing comes in: the way blood goes from there.
func past_glass(at: Vector3, dir: Vector3, power: float) -> Vector3:
	var to: Vector3 = me.camera.global_position - at
	if to.length() > 3.2:
		return dir
	var into := dir.normalized().dot(to.normalized())
	if into < -0.35:
		return dir
	if into > 0.1:
		splash(clampi(int(power * 4 * into), 1, 8))
	var past := dir.normalized() - to.normalized() * (into + 0.45)
	return past.normalized() if past.length() > 0.05 else Vector3.UP

# Nor does a lump of a body, or an arm of an enemy that goes down before the coffin: lumps and arms are pushed along ahead of the pane.
func stays_out() -> void:
	var cam: Transform3D = me.camera.global_transform.orthonormalized()
	var ahead := -cam.basis.z
	var loose: Array = get_tree().get_nodes_in_group("gibs")
	for group: String in ["enemies", "bodies"]:
		for e: Node3D in arena.near(me.position, 3.2, group):
			if e != gripped:
				loose += e.parts
	for b: RigidBody3D in loose:
		if b.position.distance_squared_to(cam.origin) > 1.9 or b.freeze:
			continue
		var at := cam.affine_inverse() * b.position
		if at.z > 0.4 or at.z < -PANE_KEEPS or absf(at.x) > 0.9 or absf(at.y) > 0.8:
			continue
		var fast := b.linear_velocity.dot(ahead)
		var least: float = me.velocity.dot(ahead) + 1.5
		if fast < least:
			b.linear_velocity += ahead * (least - fast)
		b.position += ahead * minf(at.z + PANE_KEEPS, 0.15)
		if fast - least < -4:
			arena.play("pane_lump", b.position, randf_range(0.84, 1.15))
			splash(2)

# Blood that runs down the glass, from above.
func runs_down(many: int) -> void:
	for k in many:
		pane.run(Pane.cell(Vector2(clampf(randfn(0, 0.22), -0.55, 0.55), randf_range(0.05, 0.28))), randf_range(25, 80))

func splash(many: int) -> void:
	pane.splash(many)

func light_up(much: float) -> void:
	gloom.albedo_color = Color(1, 1, 1) * lerpf(0.035, 1.0, much)
	gloom.albedo_color.a = 1
	lamp.light_energy = LAMP * much
	flame.visible = much > 0.3
	for n in needles:
		n.visible = much > 0.1

func open_shutters(much: float) -> void:
	var u := smoothstep(0, 1, much)
	for i in 2:
		var side: float = 1.0 - i * 2
		shutters[i].position = Vector3(0, side * (0.166 + 0.4 * u), -0.5)
		shutters[i].visible = u < 1

func build_cabin() -> void:
	cabin = Node3D.new()
	lamp = OmniLight3D.new()
	gloom = Arena.coat.duplicate()
	var put := func(name: String, at: Vector3, on: Node3D = cabin) -> MeshInstance3D:
		var m := Look.part(name)
		m.position = at
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.material_override:
			m.material_override = gloom
		on.add_child(m)
		return m
	put.call("frame", Vector3(0, 0, -0.45))
	put.call("rim", Vector3(0, 0, -0.446))
	put.call("dash", Vector3(0, -0.352, -0.39)).rotation.x = 0.16
	for i in 2:
		var side := i * 2 - 1.0
		var gauge: MeshInstance3D = put.call("gauge", Vector3(side * 0.095, -0.248, -0.415))
		gauge.rotation = Vector3(-0.42, -side * 0.12, 0)
		var needle: MeshInstance3D = put.call("needle", Vector3(0, 0, 0.008), gauge)
		needles.append(needle)
		var says := Label3D.new()
		says.text = ["FUEL", "HULL"][i]
		says.font_size = 40
		says.outline_size = 10
		says.modulate = Color("1a120a")
		says.outline_modulate = Color(0, 0, 0, 0)
		says.pixel_size = 0.00036
		says.position = Vector3(0, -0.03, 0.006)
		gauge.add_child(says)
		var lever: MeshInstance3D = put.call("lever", Vector3(-side * 0.3, -0.272, -0.39))
		lever.hide()
		levers.append(lever) # right, then left
		var plate: MeshInstance3D = put.call("shutter", Vector3.ZERO)
		if i:
			plate.rotation.z = PI
		shutters.append(plate)
	for i in 5:
		var bulb := Arena.mesh_box(Vector3(0.014, 0.012, 0.012), Arena.matte(Color("1c1210")), Vector3(-0.044 + i * 0.022, -0.272, -0.33))
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cabin.add_child(bulb)
		bulbs.append(bulb)
	charm = Node3D.new()
	charm.position = Vector3(-0.25, 0.262, -0.42)
	cabin.add_child(charm)
	put.call("links", Vector3.ZERO, charm)
	put.call("charm", Vector3(0, -0.11, 0), charm)
	put.call("candle", Vector3(0, -0.288, -0.41))
	flame = put.call("flame", Vector3(0, -0.236, -0.41))
	lamp.light_color = Color("ffae5a")
	lamp.omni_range = 1.1
	lamp.position = Vector3(0, -0.06, -0.2)
	cabin.add_child(lamp)
	pane = Pane.new(self)
	cabin.add_child(pane)
	open_shutters(0.0)
	light_up(0.0)

# For every frame in between, from player.gd. base: where you are at this moment.
func show_at(base: Vector3, between: float) -> void:
	if mood in ["boards", "leaves"]: # you turn as you step in
		var now := t + between / 60.0 - 1 / 60.0
		if mood == "boards":
			var into := smoothstep(0, BOARD.turned, now)
			me.rotation.y = lerp_angle(from_yaw, facing, into)
			me.camera.rotation.x = lerpf(from_pitch, 0, into)
		else:
			me.rotation.y = from_yaw
			me.camera.rotation.x = lerpf(from_pitch, 0, smoothstep(0, LEAVE.steps, now))
	if over.falls():
		over.poses(between)
	var eyes: Transform3D = me.camera.global_transform.orthonormalized()
	var stands := position if mood != "worn" and mood != "critical" else base
	if over.falls():
		over.shows_coffin(between)
	else:
		pose(stands, between, eyes if worn() else Transform3D(Basis(Vector3.UP, facing) * Basis(Vector3.RIGHT, -0.85), stands + Vector3.UP * (HIP - sink) + Basis(Vector3.UP, facing) * EYES))
	cabin.transform = cab_was.interpolate_with(cab_now, between)
	show_gauges()
	# The player's own hands, on the coffin's levers. The player's arms hang from the player's shoulders as always (limbs.gd).
	me.limbs.show()
	for n: Node3D in [me.limbs.hips] + me.limbs.legs[0] + me.limbs.legs[1] + me.limbs.shade.values():
		n.hide()
	me.limbs.shade.head.global_transform = eyes # where friends see your name
	for i in me.grabbing.size():
		var side: float = 1.0 - i * 2
		var lever := levers[i]
		var here: Vector3 = me.basis.inverse() * me.velocity
		lever.rotation = Vector3(clampf(here.z * 0.05 + (0.12 * flash / 0.035 if i == 0 and flash > 0 else 0.0) - (reach * 0.35 if i else 0.0), -0.4, 0.3), 0, clampf(-here.x * 0.04, -0.2, 0.2))
		var h: Node3D = me.grabbing[i]
		h.transform = cabin.transform * lever.transform * Transform3D(Basis.from_euler(Vector3(0.25, side * 0.3, side * 0.15)).scaled(Vector3.ONE * 0.85), Vector3(0, 0.01, 0))
		if mood == "leaves": # there's no lever in the hands any more
			h.position.y -= 0.6 * smoothstep(0.0, 0.3, t)
		h.position += me.limbs.short_of(side, h.transform * h.get_child(0).get_meta("wrist"))
	me.limbs.show_arms()
	if over.falls():
		over.shows_cabin(get_process_delta_time())
	headlamp.light_energy = 0.0 if not worn() or dark > 0 else 2.4
	if worn():
		var from_here: Vector3 = eyes.origin
		var way := -eyes.basis.z
		var meets: Dictionary = arena.ray(from_here, from_here + way * 7, Arena.WORLD)
		headlamp.position = headlamp.position.lerp(from_here + way * (maxf(from_here.distance_to(meets.position) - 1.2, 1.0) if meets else 6.0), 0.35)
		look.eye.visible = dark <= 0

func show_gauges() -> void:
	var delta := get_process_delta_time()
	var on: float = 1.0 if worn() else clampf((t - BOARD.starts) / 0.6, 0, 1) if mood == "boards" else 0.0
	shown_fuel = lerpf(shown_fuel, clampf(left / LASTS, 0, 1) * on, 1 - exp(-delta * 6))
	shown_hull = lerpf(shown_hull, share() * on, 1 - exp(-delta * 9))
	for i in 2:
		needles[i].rotation.z = deg_to_rad(lerpf(118, -118, [shown_fuel, shown_hull][i]) + randfn(0, 0.8) * (1 + me.shake * 6))
	for i in 5:
		var on_now: bool = heat * 5 > i + 0.3 and (jammed <= 0 or fmod(since, 0.2) < 0.1)
		bulbs[i].material_override = Arena.glow(Color(["6dff7a", "c8ff5a", "ffd23a", "ff8a2a", "ff2a1c"][i]), 3) if on_now else Arena.matte(Color("1c1210"))
	charm.rotation = Vector3(swings.y, 0, swings.x)
	flame.scale = Vector3(1, randf_range(0.8, 1.25), 1)
	if worn():
		var alarm: bool = mood == "critical" or minf(share() / LOW, left / LASTS / 0.14) < 1
		var red := alarm and fmod(since, 0.5 if mood == "worn" else 0.24) < (0.25 if mood == "worn" else 0.12)
		lamp.light_color = Color("ff1a10") if red else Color("ffae5a")
		light_up(0.08 if dark > 0 and randf() < 0.8 else 1.0)
		lamp.light_energy = 1.4 if red else LAMP * randf_range(0.93, 1.0) * (0.3 if dark > 0 else 1.0)
	pane.show_pane(delta, gloom.albedo_color.r, Vector2(needles[0].rotation.z, needles[1].rotation.z), lamp.light_color * (lamp.light_energy / LAMP))

# Puts every part where the part belongs, for the coffin standing there. eyes: what the coffin's arms follow.
func pose(base: Vector3, between: float, eyes: Transform3D) -> void:
	var turn := Basis(Vector3.UP, facing)
	var low := lerpf(sink_was, sink, between)
	var hip := base + Vector3.UP * (HIP - low)
	var trunk := turn * Basis.from_euler(lean_was.lerp(lean.at, between).limit_length(0.35))
	look.hull.global_transform = Transform3D(trunk, hip)
	look.eye.global_transform = look.hull.global_transform
	look.lid.global_transform = look.hull.global_transform * Transform3D(Basis(Vector3.UP, lid), Vector3(-0.58, 0.73, -0.42))
	for i in 2:
		var f := feet[i]
		var side: float = 1.0 - i * 2
		var sole: Vector3 = f.was.lerp(f.at, between) if me.suit == self and worn() else base + home(i)
		var tip := sin(f.t * PI) * -0.35 if f.t < 1 else -0.3 * float(in_air > 0.1)
		var boot := Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, tip)
		look["foot%d" % i].global_transform = Transform3D(boot, sole)
		var top := hip + trunk * Vector3(side * 0.34, -0.08, 0.03)
		var to := sole + Vector3.UP * ANKLE - top
		var far := clampf(to.length(), 0.12, THIGH + SHIN - 0.004)
		to = to.normalized()
		var bend := turn.z + turn.x * side * 0.12 # the coffin's knees go backwards
		bend = (bend - to * bend.dot(to)).normalized()
		var c := clampf((THIGH * THIGH + far * far - SHIN * SHIN) / (2 * THIGH * far), -1, 1)
		var first := to * c + bend * sqrt(1 - c * c)
		var second := (to * far - first * THIGH).normalized()
		var x := bend.cross(to).normalized()
		look["thigh%d" % i].global_transform = Transform3D(Basis(x, -first, x.cross(-first)), top)
		look["shin%d" % i].global_transform = Transform3D(Basis(x, -second, x.cross(-second)), top + first * THIGH)
	var yaw := Basis(Vector3.UP, atan2(eyes.basis.z.x, eyes.basis.z.z))
	var trails := behind(between) if me.suit == self and worn() else Basis()
	for i in 2:
		var side: float = 1.0 - i * 2
		var arm: Transform3D = Transform3D(eyes.basis * trails, eyes.origin + yaw * Vector3(side * 0.64, -0.36, 0.02)) * held_was[i].interpolate_with(held[i], between)
		var from_here: Vector3 = look.hull.global_transform * Vector3(side * 0.64, 1.05, 0.02)
		var way: Vector3 = (arm.origin - from_here).normalized() if arm.origin.distance_to(from_here) > 0.02 else trunk * Vector3.DOWN
		look["upper%d" % i].global_transform = Transform3D(Basis.looking_at(-way, Vector3.UP if absf(way.y) < 0.95 else trunk.z), from_here)
		if i == 0:
			look.gun.global_transform = arm
			look.barrels.global_transform = arm * Transform3D(Basis(Vector3.BACK, spun), Vector3(0, 0, -0.62))
			if blaze.visible:
				blaze.global_transform = arm * Transform3D(Basis(Vector3.BACK, blaze.rotation.z).scaled(blaze.scale), Vector3(0, 0, -1.55))
			if flash > 0:
				muzzle.global_position = arm * Vector3(0, 0.1, -1.7)
			muzzle.light_energy = 5.0 if flash > 0 else 0.0
		else:
			look.ram.global_transform = arm
			var hand: Transform3D = arm * Transform3D(Basis(), Vector3(0, 0, -0.52 - 1.15 * reach))
			look.fist.global_transform = hand
			look.jaw_up.global_transform = hand * Transform3D(Basis(Vector3.RIGHT, jaws * 0.9), Vector3(0, 0.15, -0.22))
			look.jaw_low.global_transform = hand * Transform3D(Basis(Vector3.RIGHT, jaws * -0.9), Vector3(0, -0.15, -0.22))
