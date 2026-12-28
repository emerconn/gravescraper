extends CharacterBody3D
# Zombies. Walkers and runners come for the player; spitters keep a distance and spit slow acid that the player can dodge.
# Anyone who crawls only crawls: no spitting.
# Grabbed, thrown and dead zombies go limp: the body parts become a ragdoll until the zombie gets back up.
# Shots take chunks out of zombies (gore.gd). A zombie that loses a leg crawls.
# Hosts carry a parasite (leech.gd), which gets out when the host dies. Blow the host up or shatter the host and the parasite dies too.
# Brutes (brute.gd) are huge and slow. Shots to the body hardly bother a brute, and a brute that is badly hurt or short of an arm is furious.
# Summoners and necromancers are in rites.gd.
# Bosses are big and shrug off anything that would throw or freeze a zombie. boss.gd has what all bosses share.

const Arena := preload("res://game/arena.gd")
const Orb := preload("res://game/orb.gd")
const Gore := preload("res://game/gore.gd")
const Bodies := preload("res://game/bodies.gd")
const Innards := preload("res://game/innards.gd")
const Boss := preload("res://game/boss.gd")
const GetUp := preload("res://game/getup.gd")
const Brink := preload("res://game/brink.gd")
const Burrow := preload("res://game/burrow.gd")
const Headlong := preload("res://game/headlong.gd")
const Scars := preload("res://game/scars.gd")
# Pieces: chest, head, then left thigh, left upper arm, right thigh, right upper arm, then the hips, then what hangs
# from the thighs and arms in the same order: shin with foot, forearm with hand. Slicing adds halves at the end.
const HIPS := 6
const LOWER := 5 # from a thigh to the shin, or an arm to the hand
const ON := [-1, 0, HIPS, 0, HIPS, 0, 0, 2, 3, 4, 5, 0, 0, 11, 12] # what each piece hangs from. The last four are the second pair of arms (hurler.gd)
const THIGH := 0.32 # how long each bone is
const SHIN := 0.32
const ARM := 0.31
const HAND := 0.38
const KINDS := {
	walker = {health = 80, speed = 1.9, points = 100},
	runner = {health = 40, speed = 4.0, points = 120},
	spitter = {health = 60, speed = 1.7, points = 150},
	host = {health = 110, speed = 1.5, points = 130},
	brute = {health = 420, speed = 1.35, points = 400},
	summoner = {health = 130, speed = 1.7, points = 350},
	necromancer = {health = 150, speed = 1.6, points = 400},
	floater = {health = 70, speed = 0.9, points = 250}, # floater.gd
	gargoyle = {health = 150, speed = 2.2, points = 500}, # gargoyle.gd
	boss = {health = 0, speed = 1.7, points = 1500}, # Boss.health says how strong bosses are
	hurler = {health = 0, speed = 1.7, points = 2500},
}
const GIANTS := {climber = {points = 3000}, wheel = {points = 3000}, heap = {points = 300}} # nothing in this file moves the giants: climber.gd, wheel.gd, heap.gd
const EVICTION := {pays = 150, heals = 15} # EVICTION BONUS, for each one you throw off the roof
const FLIERS := {crow = {health = 5, speed = 7.5, points = 40}} # crow.gd
const HEAD_Y := 1.25
const MELEE_RANGE := 1.9
const SLIDES := 15.0 # metres a second, once the zombie is ice and the player has hit the ice
const SLIDES_FOR := 1.6 # seconds
const KEEPS_OFF := 6.0 # from you, while the KABOOM has you on your back
const PRESSES := 0.82 # how close one gets that you hold off
const SHOOT_RANGE := 16.0
const RISE := 2.6 # seconds to climb out of the grave
const BLENDS := 0.36 # seconds from hanging on the wall to hanging over the edge
const DEPTH := 2.0
const BOSSES := Boss.KINDS
const BRUTE := {size = 1.32, wind_up = 0.72, tough = 0.55, rage = 0.4, fast = 2.5} # tough: share of a body shot the brute feels. rage: share of health left when the brute gets furious
const FREEZE_TIME := 5.0
const HELD_TIME := 4.0
const LOSE := [0.35, 0.45, 0.65, 0.6, 0.65, 0.6, 0.4, 0.6, 0.5, 0.6, 0.5, 0.6, 0.6, 0.5, 0.5] # a part is lost below this share of the part's own health; same order as pieces
const TOSS_TIME := 0.5 # a throw keeps pushing this long, so the zombie gets over the edge
const FLUNG := 38.0 # how fast the gravity gun throws zombies, in m/s
const BODY_TIME := 16.0 # how long the dead lie around
const FALL := 6.0 # this far below the floor counts as thrown off the roof
const OVERKILL := 1.2 # this many times the zombie's full health in a quarter second blows the zombie apart
const SPIT := 6.5 # how fast acid flies: slow enough to see coming and step aside
const CAST := {gone = 0.8, over = 1.35} # seconds a spitter needs: when the acid leaves the mouth or hand, and when the spitter is done
const THROWS := 0.3 # how often the spitter throws a piece of the spitter's own body instead
const WIND_UP := 0.38 # seconds a zombie draws back before the zombie strikes
const STRIKE := 0.57 # and seconds for the rest of the blow
const DEATHS := {knees = 0.75, back = 0.55, spin = 0.45, headless = 1.3, torch = 1.7} # how long each death lasts before the zombie drops
const TOPPLE := 1.25 # seconds from losing a leg to crawling
const CLOSE := 11.0 # nearer to the player than this the zombie's feet stay where the feet are put. Further off nobody sees the feet, and the zombie gets away with less
const TRIP := 0.7 # seconds a zombie takes to regain balance
const HABITS := 6 # ways to hold the arms (arms_out)
const PULL := 0.54 # share of a crawler's stroke that the hand is on the ground
const CLING := 0.25 # a body shot that would kill has this chance to take the legs instead
const LOST := 20.0 # seconds without seeing the player or getting any nearer before the zombie tries another grave
const WEDGED := {frees = 2.5, digs = 8.0} # seconds alive and limp: then nothing solid holds the zombie any more, and then the zombie goes under

static var slammed := -99 # the physics frame the last one was dragged into a wall

var arena: Node3D
# When several play together (coop.gd)
var tag := randi() # which zombie this is, on every player's machine
var whose := -1 # the player this zombie hunts, whose machine moves the zombie; -1 if the player is alone
var turns := 0 # how often another player's machine took the zombie over
var unheard := 0.0 # seconds since the owner said anything about the zombie
var told := 0 # the health the others know about
var told_gone := 0 # and the lost pieces
var torn := false # the zombie has lost a piece since
var sore := 0.0 # seconds the zombie stays on the player because the player hurt the zombie
var touched := 0.0 # seconds left in which the player's machine says where the zombie's body goes, because the player threw the zombie about
var follows := false # a friend killed the zombie, so the zombie falls the way the zombie falls on the friend's machine, until the player touches the body
var hit_from: Variant = null # where the friend stands who hits the zombie, while the hit shows here
var flags := 0
var track := [] # the zombie's last poses, if another machine moves the zombie
var standing: Tween # getting to the zombie's feet
var died := 0 # the physics frame in which the zombie died
var burst := false # blown apart already
var blown := false # by an explosion, which leaves nothing that could crawl (rest.gd)
var kind := "walker"
var health := 0
var max_health := 0
var size := 1.0
var damage := 12
var points := 100
var brood: Node3D # what moves about inside a host
var rags: Node3D # what hangs from the zombie's clothes, or the zombie's hair (flutter.gd)
var charge := 3.0 # seconds until a boss does something special
var slow := 0.0 # seconds left of being slow, and below of being pinned
var pinned := 0.0
var hurled_at := -99 # the step in which arena.hurl was asked to throw the zombie
var rouse: RefCounted # getup.gd, while the zombie gets off the floor
var clutch: RefCounted # throat.gd, while a player has the zombie by the throat
var feud: RefCounted # feud.gd, while the zombie fights another zombie: a friendly zombie always, an enemy that has met a friendly zombie
var bowls := 0.0 # seconds in which the zombie knocks over any zombie in the way of the flight
var stake: RefCounted # stake.gd, while a bolt holds the zombie to a wall
var brings := false # the zombie has something on for the player,
var gear: RefCounted # and the gear is here (gear.gd). Zombies that come back after losing the gear only look like carriers
var bowed := 0.0 # how far the gear bends the zombie
var volts: RefCounted # shock.gd, while there's current in the zombie
var burrow: RefCounted # burrow.gd, while the zombie comes through a hole in a wall
var stooped := [] # the hull as the hull was, while the zombie is on both hands for a hole
var upset: RefCounted # the zombie's weight does what the weight wants: brink.gd at an edge, headlong.gd after a blow that met nobody
var unpaid := false # the zombie went over the edge and the player had nothing to do with the fall
var spared := 0 # health that a hit has to leave the zombie
var frozen := 0.0
var reddens: Tween # for a moment, when the zombie is hit
var sliding := Vector3.ZERO # across the floor, as a block of ice
var slipping := {} # down a floor that leans, on the zombie's feet (lean.gd). Empty while the zombie stands
var fours := false # the zombie has slid all the way down, and comes back up on hands and feet
var lip := Arena.PARAPET_H # how high the edge is that the zombie climbs over
var rope := {} # the zombie is on the way down one of the crane's chains (crane.gd). Empty for all other zombies
var snapped := 0 # the last time the cold cost the zombie a limb
var held := 0.0
var held_at := Vector3.ZERO
var push := Vector3.ZERO # which way the zombie is pinned
var reeling := 0.0 # seconds left off balance
var cold := 0.0 # freezes at 1
var wave := 0 # the last KABOOM the zombie met
var fire_cry: AudioStreamPlayer3D
var torch := false # goes on running while the zombie burns
var smashed := false # against a wall
var doomed := false # the zombie lost the head or the chest, and no zombie is too tough for such a loss
var shatter := 0
var shattered := false # breaks into loose pieces
var sliced := false # by a blade, so the zombie doesn't also blow apart
var thrown := false
var toss := Vector3.ZERO # sideways speed of a throw
var toss_time := 0.0
var dragged := false # by a chain, until the zombie hits something
var impact := 0 # damage when the zombie hits something
var ram := 0 # and the damage to any zombie in the way of the flight
var soft := false # thrown by nothing but the zombie's own weight, so the zombie doesn't leave a crater
var met := [] # who that was
var goals := [] # the points the zombie flies through
var lands := false # and whether the zombie stops at the last point
var stuck := 0 # physics steps in which the zombie has hardly moved
var detours := 0 # and how often the zombie has gone another way since the throw
var hurled := 0 # and the damage to the player if the zombie hits the player
var kick := Vector3.ZERO # which way an explosion throws the body
var getting_up := 0.0
var resting := 0.0
var speed_before := Vector3.ZERO
var left := BODY_TIME
var keeps := false # the body has lain here for a long time (memory.gd), so the body stays
var flinch := 0.0 # jerks back when hit
var kept := 0.0 # above 0 the player's hand is on the zombie's chest, and the zombie wants past the hand (limbs.gd)
var recent := 0 # damage taken in a quarter second, so shotguns and miniguns count as one big hit
var recent_frame := -99
var drip_time := 0.0
# Ragdoll
var hull := CollisionShape3D.new() # used while walking
var pieces: Array[Dictionary] = [] # what the parts are made from, torso first
var parts: Array[RigidBody3D] = [] # empty unless the zombie is limp
var joints: Array[Joint3D] = []
var spin := Vector3.ZERO # while held; everyone's is different
var orbit := Vector3.ZERO
var orbit_axis := Vector3.UP
var orbit_speed := 0.0
var speed := 0.0
var crawling := false
var skin: Arena.Paint
var look := randi() % Bodies.LOOKS
var acid_breath: Node
var casting := -1.0 # seconds since the zombie began to spit or throw
var throwing := -1 # which arm the zombie throws with, or -1 to spit
var lump: MeshInstance3D # the lump of flesh that the zombie tore out
var strike := 9.0 # seconds since the zombie began a blow
var wind_up := WIND_UP
var eyes: Array[MeshInstance3D] = []
var shy := 6.0 # closer than this, one that keeps away backs off
var frenzy := 0.0 # how far a summoner drives the zombie into a frenzy, 0-1
var raised := false # has been dead before
var boss := false
var chief: Boss # what bosses share
var giant := false # the giant's own script says how the giant moves, and what the line carries
var slams := false # blows that shake the floor, and heavy steps
var rage := 0.0 # above 0 the zombie is furious; seconds since
var blow := 0 # with the left hand, the right, or both
var toppling := 0.0 # seconds left of falling over
var lame_side := 1.0 # the side the zombie falls to
var dying := 0.0 # seconds left of the zombie's last moments, before the zombie goes limp
var death := "knees"
var spun: float = [-1.0, 1.0].pick_random()
var jolt := Vector3.ZERO # twists the spine when shot
# Feet (0 and 1) and fists (2 and 3) that stay where the zombie puts the feet and fists (tread)
var spots: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF] # where each stands, or left the floor
var aims := spots.duplicate() # where each foot or fist comes down
var aloft: Array[bool] = [false, false, false, false]
var left_at: Array[float] = [0.0, 0.0, 0.0, 0.0] # how far into the step each foot or fist was then
var flow := Vector3.ZERO # how fast the zombie has been going lately
var cadence := 0.0 # and how fast the zombie steps, in radians a second
var turning := 0.0
var firm := 0.0 # 1 when the legs go exactly there
var gait := randf() * TAU # like stride, but goes on until both feet are down
var puppet_stride := 0.0
var stride_was := 0.0
var close := false # to the player, so the zombie walks properly
var waited := 0.0 # since the zombie last moved the limbs; a zombie far away doesn't move the limbs every time
var shift := randi() % 6
var clock := randf() * 20
var off := 0.0 # how far the zombie still has to turn
var gaze := 0.0 # and the zombie's head, which is there already
var trunk := Arena.Player.Spring.new(170, 15) # pitch, twist and roll of the chest, which follows late
var own := 11 # pieces the zombie was made with. All pieces after the first 11 are halves
var loose := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) # 1 for a part that was just hit and hangs in the joint
var loosened := 0.0 # seconds until all the parts are right again
var give: Array[float] = [0.0, 0.0] # a leg that was hit buckles
var trip := 0.0
var crowding := Vector3.ZERO # away from the others
var sideways := 0.0 # turns a shoulder to get past the other zombies
var bumped := 0.0
var wall_at := Vector3.ZERO # a wall that the zombie feels along the way
var touching := 0.0
# Nobody walks like anybody else
var stiff := randf() < 0.16 # doesn't bend the knees
var broken := randf() < 0.16 # the zombie's neck
var jerky := randf() < 0.3
var tic := 0.0
var sway := randf_range(0.6, 1.8) # how far the zombie rolls from one leg to the other
var pacing := 1.0 # hurries, dawdles, or stops to listen at 0
var pacing_left := randf_range(1, 6)
var zest := 1.0 # and how fast the pacing makes the zombie now
var harks := 0.0 # seconds left of standing still, because the zombie hears something
var awed := false # or the zombie saw something, and holds both arms before the face
var awed_by := Vector3.ZERO
var lost := 0.0 # and of having no idea where you are
var stray := Vector3.FORWARD # which way the zombie goes then
var lame: int = [-1, -1, 0, 1].pick_random() # a leg that drags
var hunch := randf_range(0.05, 0.4)
var tilt := randf_range(-0.45, 0.45) # of the head
var carry := randi() % HABITS # how the zombie holds the arms
var body := Node3D.new() # sways and falls over; the collision shape doesn't
var route: Array[Vector2i] = []
var think := randf() * 0.2
var attack := 1.0
var warned := 0.0
var strafe: float = [-1.0, 1.0].pick_random()
var sees := false
var screamed := false
var rising := RISE
var unseen := 0.0
var nearest_way := 999 # how many cells the zombie still had to go at best since the zombie last saw the player
var passes := -1.0 # seconds that nothing solid holds the zombie's parts, and after that until all the parts are out of the wall or floor
var limp_for := 0.0 # seconds, alive and with nothing that has hold of the zombie
var ground := 0.0
var vaults := Vector3.ZERO # the zombie doesn't come out of a grave but climbs over an edge: which way is out
var lands_at := Vector3.ZERO # and where the zombie lands
# Zombies that the player threw off the tower (debt.gd)
var goes_down := false # all the way to the street, because you're looking
var clinging := false # on the outside of the wall, and any hit there makes the zombie let go
var came_back := false # the zombie has climbed up again
var peeks := 0.0 # seconds the zombie only looks over the edge first
var below := 0.0 # metres the zombie still has to climb up the outside of the tower to reach the edge
var blends := 0.0 # seconds until the zombie is where the zombie should be, and where the zombie was: off the wall and over the edge
var blend_from := Transform3D.IDENTITY
var rushes := 0.0 # seconds until the zombie's broken leg gives way
var haste := 1.0 # how much faster the zombie gets out of the grave (rush.gd)
var storms := false # with a tide: straight at the player, even if the zombie would rather do something else
var hears := Vector3.INF # the sound that the zombie listens to while standing still
var called := Vector3.INF # a bell that the zombie goes to first (bell.gd),
var at_bell := 0.0 # and for how long the zombie has been at the bell
var lurks := false # at the edge of the hole over the stairs (above.gd)
var dusted := 0.0 # when something last came down from there
var final := false # the last zombie of a floor: the last zombie has everything the other zombies had,
var swallows := 0.0 # and takes so many seconds to swallow everything
var stride := randf() * TAU
var groan := randf_range(0, 6)
var throat := 1.0

func _ready() -> void:
	add_to_group("enemies")
	var stats: Dictionary = KINDS[kind]
	throat = {"walker": 0.88, "runner": 1.08, "spitter": 1.2, "host": 0.76, "brute": 0.6, "summoner": 0.8, "necromancer": 0.7, "floater": 0.62, "gargoyle": 0.55, "boss": 0.64, "hurler": 0.55}[kind] * randf_range(0.94, 1.06)
	max_health = int(stats.health * toughness(arena.wave))
	boss = kind in BOSSES
	if boss:
		chief = Boss.new(self)
		max_health = Boss.health(maxi(arena.wave, 1))
		if arena.coop: # as many more as come with a coop game
			max_health = arena.coop.more(max_health)
	health = max_health
	points = stats.points
	slams = kind in ["brute", "hurler", "boss"]
	damage = mini(12 + arena.wave / 2, 25)
	if kind == "hurler":
		damage = 38
	elif kind == "brute":
		size = BRUTE.size
		wind_up = BRUTE.wind_up
		damage = damage * 9 / 5
		carry = 3
		lame = -1
	if boss or slams:
		stiff = false
		broken = false
		jerky = false
		lame = -1
	if broken:
		tilt = randf_range(0.8, 1.2) * signf(tilt)
	speed = stats.speed + minf(arena.wave * 0.07, 1.1)
	if look >= Bodies.LOOKS:
		Arena.Carrier.Gear.prepare(self)
	body.scale = Vector3.ONE * size
	ground = position.y
	position.y -= DEPTH * size
	collision_layer = Arena.ENEMY
	collision_mask = Arena.SOLID | Arena.FENCE
	hull.shape = CapsuleShape3D.new()
	hull.shape.radius = 0.45
	hull.shape.height = 1.8 * size
	hull.position.y = 0.9 * size
	add_child(hull)

	skin = Arena.flesh.duplicate() # the skin flashes when the zombie is hit
	skin.emission = Color("ff1810")
	skin.emission_energy_multiplier = 0
	Bodies.dye(skin, Bodies.guise(kind, look), tag)
	skin.set_shader_parameter("wet", float(arena.rains_on(maxi(arena.wave, 1))))
	add_child(body)
	pieces.resize(11)
	var chest: Vector3 = Bodies.shape(Bodies.guise(kind, look), "chest")[0]
	var skull: float = Bodies.shape(kind, "head")[0].x / 0.4
	var wide := chest.x / 2 + (0.07 if not slams else 0.1)
	var stance := 0.125 if not slams else 0.16
	var pelvis := part(HIPS, "hips", body, Vector3(0, 0.69, 0), Vector3.ZERO, Vector3(0, 0.12, 0), 12, 0.35)
	var spine := part(0, "chest", pelvis, Vector3(0, 0.1, 0), Vector3(0, chest.y / 2 - 0.01, 0), Vector3(0, 0.01 - chest.y / 2, 0), 22, 0)
	var neck := part(1, "head", spine, Vector3(0, chest.y, -0.03 - (chest.z - 0.34) * 0.4), Vector3(0, 0.19 * skull, -0.03), Vector3(0, -0.2 * skull, 0), 5, 0.6)
	var shine := Arena.glow(Color("ffd23a") if not boss else Color("ff3a2a"), 3)
	for i in 2:
		var side := i * 2 - 1.0
		if pieces[1].has("eyes"):
			eyes.append(detail(neck.get_child(0), Bodies.Faces.EYE * skull, shine, pieces[1].eyes[i] * skull))
			eyes[i].visible = pieces[1].blind != i
		else: # a boss has eyes in front of the sockets
			eyes.append(detail(neck.get_child(0), Vector3(0.075, 0.05, 0.03) * skull, shine, Vector3(side * 0.088, 0.06, -0.197) * skull))
		var thigh := part(2 + i * 2, "thigh%d" % i, pelvis, Vector3(side * stance, -0.05, 0), Vector3(0, -0.15, 0), Vector3(0, 0.15, 0), 6, 1.0)
		part(7 + i * 2, "shin%d" % i, thigh, Vector3(0, -THIGH, 0), Vector3(0, -0.15, -0.064), Vector3(0, 0.15, 0.064), 4, 0.9)
		var arm := part(3 + i * 2, "arm%d" % i, spine, Vector3(side * wide, chest.y - 0.08, 0), Vector3(0, -0.14, 0), Vector3(0, 0.14, 0), 3, 1.3)
		part(8 + i * 2, "hand%d" % i, arm, Vector3(0, -ARM, 0), Vector3(0, -0.19, 0), Vector3(0, 0.19, 0), 3, 1.1)

	if kind == "host":
		brood = Bodies.brood()
		pieces[0].mesh.add_child(brood)
	if brings:
		gear = Arena.Carrier.Gear.new(self)
	Arena.Flutter.dress(self)

# Hangs a piece on a joint. Returns the new joint the piece turns on.
func part(i: int, name: String, home: Node3D, at: Vector3, offset: Vector3, hinge: Vector3, mass: float, bend: float) -> Node3D:
	var second: bool = i == 1 and tag & 1 and kind in Bodies.TWO_FACED and look < Bodies.LOOKS
	var piece: Dictionary = Bodies.model(kind, look, name if not second else "headb").duplicate()
	var joint := Node3D.new()
	joint.position = at
	home.add_child(joint)
	var m := MeshInstance3D.new()
	m.mesh = piece.mesh
	m.material_override = skin
	m.position = offset
	joint.add_child(m)
	piece.merge({node = joint, mesh = m, home = home, at = at, hinge = hinge, mass = mass, bend = bend, what = [kind, look, name]}, true)
	if ON[i] >= 0:
		piece.on = ON[i]
	pieces[i] = piece
	return joint

func is_limb(i: int) -> bool:
	return i > 1 and i != HIPS and i < own

func is_arm(i: int) -> bool:
	return is_limb(i) and i not in [2, 4, 7, 9]

# What hangs from an arm or a thigh.
static func lower_of(i: int) -> int:
	return i + (LOWER if i < 11 else 2)

# Too small for a shadow worth drawing.
func detail(on: Node3D, dimensions: Vector3, mat: Material, at: Vector3) -> MeshInstance3D:
	var m := Arena.mesh_box(dimensions, mat, at)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(m)
	return m

func glare(color: Color, wider := 1.0) -> void:
	var dusk: float = arena.rush.dusk * smoothstep(2, 6, position.distance_to(arena.player.position)) # in the dark the player sees the eyes first
	for e in eyes:
		e.material_override = Arena.glow(color, 3) if dusk < 0.4 else Arena.glow(color.lerp(Color("ff8a10"), 0.6), 3.6)
		e.scale = Vector3.ONE * wider * (1 + dusk * 0.25)

# How much more health zombies have on each floor.
static func toughness(floor_number: int) -> float:
	return (1 + 0.18 * (mini(floor_number, 10) - 1)) * pow(1.1, clampi(floor_number - 10, 0, 15)) * pow(1.02, maxi(floor_number - 25, 0)) # guns stop getting better, so this nearly does too

# --- Moving ---

# Turns a joint part of the way to where the joint should be.
func turn(i: int, x: float, y := 0.0, z := 0.0, speed_of := 0.3) -> void:
	var node: Node3D = pieces[i].node
	node.quaternion = node.quaternion.slerp(Quaternion.from_euler(Vector3(x, y, z)), speed_of * (1 - loose[i]))

func bring(i: int, to: Quaternion, speed_of: float) -> void:
	var node: Node3D = pieces[i].node
	node.quaternion = node.quaternion.slerp(to, speed_of * (1 - loose[i]))

func in_body(node: Node3D) -> Transform3D:
	return body.global_transform.affine_inverse() * node.global_transform

# Puts a hand or a foot somewhere (as seen from the feet, facing -z) by bending the elbow or knee towards "bend".
func reach(i: int, to: Vector3, bend: Vector3, speed_of := 0.4) -> void:
	var upper: float = THIGH if i in [2, 4] else ARM
	var lower: float = SHIN if i in [2, 4] else HAND
	var home := in_body(pieces[i].home)
	var way: Vector3 = to - home * pieces[i].node.position
	var far := clampf(way.length(), 0.12, upper + lower - 0.005)
	way = way.normalized()
	var out := bend - way * bend.dot(way)
	out = out.normalized() if out.length() > 0.01 else way.cross(Vector3.RIGHT).normalized()
	var c := clampf((upper * upper + far * far - lower * lower) / (2 * upper * far), -1, 1)
	var first := way * c + out * sqrt(1 - c * c)
	var second := (way * far - first * upper).normalized()
	var node: Node3D = pieces[i].node
	var axis := way.cross(out)
	if axis.dot((home.basis * node.basis).x) < 0: # whichever way the joint is turned already, or the arm flips over
		axis = -axis
	var one := Basis(axis, -first, axis.cross(-first))
	var two := Basis(axis, -second, axis.cross(-second))
	node.quaternion = node.quaternion.slerp((home.basis.orthonormalized().inverse() * one).get_rotation_quaternion(), speed_of * (1 - loose[i]))
	node = pieces[lower_of(i)].node
	node.quaternion = node.quaternion.slerp((one.inverse() * two).get_rotation_quaternion(), speed_of * (1 - loose[lower_of(i)]))

# Where a foot or fist is. The foot stands still on the floor for part of a step (from "swing" to 1), then swings to where the foot will be
# needed, which is further ahead the faster the zombie goes. "lead": how much of the way past the foot is still to come when the foot lands.
# "home": where the foot belongs when the zombie stands still, as seen from the feet.
func tread(n: int, beat: float, swing: float, home: Vector3, lead: float, high: float) -> Vector3:
	var under := position + basis * home * size
	if not spots[n].distance_to(under) < 1.5 * size: # the zombie was thrown, or came out of a grave
		spots[n] = under
		aloft[n] = false
		firm = 0.1
	var u := fposmod(beat, 1.0) / swing
	if u >= 1:
		if aloft[n]:
			aloft[n] = false
			spots[n] = aims[n]
			foot_down(n)
		return spots[n]
	var secs := TAU / maxf(cadence, 1.5) * ((1 - u) * swing + (1 - swing) * lead)
	var to := position + (flow * secs).limit_length(0.62 * size) + (basis * home * size).rotated(Vector3.UP, clampf(turning * secs, -0.6, 0.6))
	if not aloft[n]:
		aloft[n] = true
		left_at[n] = u
		aims[n].y = position.y + step_on(to) # there may be a body lying there
	aims[n] = Vector3(to.x, aims[n].y, to.z)
	u = clampf((u - left_at[n]) / (1 - left_at[n]), 0, 1)
	return spots[n].lerp(aims[n], smoothstep(0, 0.92, u)) + Vector3.UP * sin(PI * pow(u, 1.5)) * (high * size + absf(aims[n].y - spots[n].y) * 0.7) # peels off, comes down hard

# How high the obstacle there is: a body, or a step. The zombie may trip over the obstacle.
func step_on(at: Vector3) -> float:
	var hit: Dictionary = arena.ray(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.3, Arena.SOLID | Arena.DEAD)
	var up := clampf(hit.position.y - position.y, -0.2, 0.5) if hit else 0.0
	if up > 0.06 and hit.collider is RigidBody3D:
		hit.collider.apply_impulse((flow.normalized() * 1.2 + Vector3.UP * 0.4) * hit.collider.mass, hit.position - hit.collider.global_position)
		if trip <= -2 and flow.length() > 1 and randf() < 0.35:
			stumble_on()
	return up if up > 0.04 else 0.0

# The zombie's foot catches on something, or the zombie loses balance. The zombie throws both arms out and takes a few quick steps to stay up.
func stumble_on() -> void:
	trip = TRIP
	arena.play("stumble", position, throat, -2)
	trunk.speed += Vector3(-5.5, randf_range(-2, 2), randf_range(-3, 3))

# The ankle, when the toes or the heel, whichever is lower, are on that spot. Both as seen from the feet.
func on_sole(k: int, spot: Vector3) -> Vector3:
	var along := in_body(pieces[7 + k * 2].node).basis.z.normalized()
	return spot + ((along * Vector3(1, 0, 1)).normalized() - along) * sole(k) + Vector3.UP * 0.01

# How far behind the ankle the heel is, or the toes if the toes are lower.
func sole(k: int) -> float:
	var long: float = pieces[7 + k * 2].size.z / 2
	return -0.064 - long if pieces[7 + k * 2].node.global_basis.z.y > 0 else long - 0.064

func foot_down(n: int) -> void:
	trunk.speed.x -= 0.35 + flow.length() * 0.22
	if n > 1 or rising > 0:
		return
	var foot := "drag" if n == lame else "scramble" if kind == "runner" else "shuffle"
	arena.play("squelch" if foot == "shuffle" and arena.out_of_view(position) else foot, spots[n], 0.87 if n == lame else 1.0)
	if jerky and randf() < 0.05 or randf() < 0.012:
		stumble_on()

func drops(_at: Vector3) -> void:
	pass

func shamble(moved: float) -> void:
	var delta := get_physics_process_delta_time()
	var far := position.distance_to(arena.player.position)
	close = far < CLOSE * (1.15 if close else 1.0)
	waited += delta
	var ahead := maxf(moved * TAU / (1.75 * size if crawling else two_steps()), absf(turning) * 0.035)
	if (not close or crawling) and far < 14 and rising <= 0 and sin(stride) * sin(stride + ahead) < 0:
		arena.play("crawl" if crawling else "scramble" if kind == "runner" else "squelch" if arena.out_of_view(position) else "shuffle", position)
	stride += ahead
	flinch = move_toward(flinch, 0, 0.07)
	jolt = jolt.lerp(Vector3.ZERO, 0.1)
	if brood: # the parasite turns over inside the host
		var turned := pow(maxf(sin(stride * 0.9 + groan), 0), 3)
		if turned > 0.9 and brood.scale.x <= 1.215:
			arena.play("brood_turn", position + Vector3.UP, throat)
		brood.scale = Vector3.ONE * (0.9 + turned * 0.35)
		brood.rotation = Vector3(sin(stride * 1.7) * 0.25, sin(stride * 1.1) * 0.3, sin(stride * 2.3) * 0.3)
	if not close and strike > wind_up + STRIKE and loosened <= 0 and (Engine.get_physics_frames() + shift) % (2 if far < 24 else 3):
		return
	if crawling:
		crawl()
	elif arena.lean.far > arena.lean.PAWS and (kind == "runner" or fours) and strike > wind_up + STRIKE and kept <= 0:
		keep_step()
		arena.lean.paws(self, delta)
	else:
		walk()

# Share of a step that a foot is in the air: the faster, the longer.
func airy() -> float:
	return lerpf(0.44, 0.72, clampf((flow.length() / size - 1.3) / 3.2, 0, 1))

# How far two steps take the zombie. A leg on the ground only reaches so far, so faster means longer in the air, not only quicker.
func two_steps() -> float:
	return (0.76 if not stiff else 0.62) * size / (1 - airy())

# Works out how fast the zombie is going and stepping, for the feet. Returns the seconds since the last time.
func keep_step(usual := 8.0, hasty := 13.0) -> float:
	var delta := maxf(waited, get_physics_process_delta_time())
	waited = 0
	clock += delta
	var quick := 1 - pow(0.88, delta * 60)
	var flat := Vector3(velocity.x, 0, velocity.z)
	flow = flow.lerp(flat, quick)
	var ahead := absf(stride - stride_was)
	stride_was = stride
	if close and not crawling and (aloft[0] or aloft[1] or flat.length() < 0.6 and (strays(0) or strays(1))): # until both feet are down and under the zombie
		ahead = maxf(ahead, delta * (usual if reeling <= 0 and trip <= 0 and rage <= 0 else hasty))
	ahead = minf(ahead, 0.35 * delta * 60)
	gait = fposmod(gait + ahead, TAU)
	cadence = lerpf(cadence, ahead / delta, quick)
	tighten(delta)
	return delta

# A part that was hit only hangs in the joint for a moment.
func tighten(delta: float) -> void:
	if loosened > 0:
		loosened -= delta
		for i in loose.size():
			loose[i] = maxf(loose[i] - delta * 2.4, 0) if loosened > 0 else 0.0

func strays(k: int) -> bool:
	return spots[k].distance_to(position + basis.x * (k * 2 - 1) * 0.14 * size) > 0.3 * size

# The zombie's weight goes over one leg, the other leg swings ahead and comes down, and everything above follows. Close to the player the feet stay where
# the feet are, and the hips go where the legs let the hips go. Every angle is as seen from the feet; hips, chest and head share the angles out at the
# end. What else the zombie does with the upper body (casting, burning, dying) is turned into place after the walk.
func walk() -> void:
	var delta := keep_step()
	var runs := hurries()
	var go := clampf(flow.length() / 1.5, 0.12, 1)
	var phi := gait / TAU
	var s := sin(gait)
	var onto := cos(gait + 0.5) # the leg that carries the zombie: 1 right, -1 left
	var air := airy()
	var seat := Vector3(onto * 0.05 * sway * go, 0.675 - 0.025 * go - (0.03 if runs else 0.0) + (0.02 if stiff else 0.0), 0)
	var lean := Vector3(-(0.55 + bowed if runs else 0.1 + hunch) + flinch * 0.3, s * 0.26 * go + clampf(off, -0.8, 0.8) * 0.45, -onto * (0.16 if stiff else 0.08) * sway * go)
	if lame >= 0: # sinks onto the bad leg and hops off the bad leg again
		var bad := lame * 2 - 1.0
		var dip := maxf(onto * bad, 0) * go
		seat.y -= dip * 0.07
		lean += Vector3(-0.12, 0, -bad * 0.2) * dip
	for k in 2:
		if give[k] > 0:
			give[k] -= delta * 1.6
			seat.y -= 0.2 * maxf(give[k], 0)
			lean += Vector3(-0.3, 0, (1 - k * 2) * 0.35) * maxf(give[k], 0)
	if reeling > 0:
		var tip := basis.inverse() * push.normalized()
		var reel := clampf(reeling * 2.2, 0, 1)
		lean += Vector3(tip.z * 0.55, 0, -tip.x * 0.5) * reel
		seat.y -= 0.06 * reel
	if kept > 0: # up against you, face to face
		lean = Vector3(-0.08, lean.y * 0.4, lean.z)
		seat.y += 0.04
	var caught := 0.0
	if trip > 0:
		caught = sin(PI * clampf(1 - trip / TRIP, 0, 1))
		lean.x -= 0.6 * caught
		seat.y -= 0.07 * caught
	if absf(sideways) > 0.05:
		lean.y += sideways

	var pelvis: Node3D = pieces[HIPS].node
	if close:
		var into := body.global_transform.affine_inverse()
		var floor_y := (minf(spots[0].y, spots[1].y) - position.y) / size # standing on a body
		if absf(floor_y) < 0.5:
			seat.y += floor_y
		var ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		for k in 2:
			var side := k * 2 - 1.0
			var bad := lame == k and not runs
			ankles[k] = on_sole(k, into * tread(k, phi + air / 2 + k * 0.5, air, Vector3(side * (0.14 + 0.03 * sway), 0, 0), 0.12 if bad else 0.45 + 0.25 * caught, 0.012 if bad else 0.06 if stiff else 0.2 if runs else 0.12))
			var away := Vector2(ankles[k].x - side * 0.125 - seat.x, ankles[k].z - seat.z)
			seat.y = minf(seat.y, ankles[k].y + 0.05 + sqrt(maxf(0.402 - away.length_squared(), 0.03))) # no higher than a leg is long
		seat.y = maxf(seat.y, 0.48)
		trunk.step(lean, delta)
		pelvis.position = pelvis.position.lerp(seat, 0.5)
		bring(HIPS, Quaternion.from_euler(Vector3(trunk.at.x * 0.3, -s * 0.16 * go, trunk.at.z * 0.3 + cos(gait) * 0.06 * sway * go)), 0.5)
		for k in 2:
			reach(2 + k * 2, ankles[k], Vector3((k * 2 - 1) * (0.7 if stiff else 0.2), 0, -1), firm)
		firm = minf(firm + 0.07, 1)
	else:
		trunk.at = lean
		var lowest := 0.0
		for k in 2: # the leg that swings forward lifts the knee
			var side := k * 2 - 1.0
			var drag := 0.35 if lame == k and not runs else 1.0
			var most := (0.8 if runs else 0.48) * clampf(go, 0.12, 1) * drag
			var hip := -side * s * most + (0.12 if runs else 0.05) + maxf(give[k], 0) * 0.5
			var knee := maxf(-side * cos(gait), 0) * most * (0.5 if stiff else 1.6) + (0.05 if drag < 1 or stiff else 0.14) + maxf(give[k], 0)
			turn(2 + k * 2, hip, 0, side * (0.14 if drag < 1 or stiff else 0.03), 0.6)
			turn(7 + k * 2, -knee, 0, 0, 0.6)
			lowest = maxf(lowest, cos(hip) * THIGH + cos(hip - knee) * SHIN)
		firm = 0.3
		pelvis.position = pelvis.position.lerp(Vector3(seat.x, lowest + 0.05, 0), 0.6)
		bring(HIPS, Quaternion.from_euler(Vector3(lean.x * 0.3, -s * 0.16 * go, lean.z * 0.3)), 0.6)
	var chest := Quaternion.from_euler(trunk.at + jolt * 0.7)
	bring(0, pelvis.quaternion.inverse() * chest, 0.4)
	look_about(chest, delta)
	for k in 2:
		arms_out(k, s, lean.x, caught, runs)
	if strike < wind_up + STRIKE:
		hit_out()

# The head is with the player before the legs are. A broken neck lets the head roll about on the shoulder.
func look_about(chest: Quaternion, delta: float) -> void:
	tic -= delta
	if jerky and tic < -1 and randf() < delta * 0.7:
		tic = randf_range(0.12, 0.4)
	var twitch := Vector3(sin(clock * 61), sin(clock * 47), sin(clock * 53)) * (0.45 if tic > 0 else 0.0)
	if broken:
		bring(1, Quaternion.from_euler(Vector3(0.3 - trunk.speed.x * 0.09, gaze * 0.35, tilt - trunk.speed.z * 0.12 - trunk.speed.y * 0.05) + twitch), 0.16)
		return
	var listens: bool = (pacing == 0 and zest < 0.5 or lost > 0) and not awed and not arena.city.kaboom.stares()
	var sight := Vector3(-0.12 if not listens else 0.1, gaze if not listens else sin(clock * 1.9) * 1.1, tilt + (0.35 * signf(tilt) if listens else 0.0)) + twitch
	if harks > 0 and hears != Vector3.INF: # the zombie's head goes up, and the zombie doesn't move
		sight = Vector3(0.5, gaze, 0.3 * signf(tilt)) + twitch * 0.4
	if kept > 0: # the zombie snaps at the player
		sight.x += 0.3 - pow(maxf(sin(clock * 7.3) * sin(clock * 2.9 + 1), 0), 2) * 0.8
	bring(1, chest.inverse() * Quaternion.from_euler(sight), 0.25 if not listens else 0.12)

func arms_out(k: int, s: float, lean: float, caught: float, runs: bool) -> void:
	var side := k * 2 - 1.0
	var i := 3 + k * 2
	var up := 0.1 - lean * 0.4 + side * s * 0.45
	var bend := 0.4 + side * s * 0.15
	var out := side * 0.14
	if runs:
		match carry:
			3: # as if the zombie still knew how to run
				up = 0.35 + side * s * 1.2
				bend = 1.7
				out = side * 0.1
			4: # trailing behind the zombie
				up = -0.75 + side * s * 0.12
				bend = 0.15
				out = side * 0.4
			5: # both hands out for you
				up = 1.75 + side * s * 0.25
				bend = 0.35
			_: # flailing
				up = 0.5 + side * s * 1.15
				bend = 1.3 - side * s * 0.4
				out = side * 0.3
	elif carry == 0 or carry == 1 + k: # reaching for you
		up = 1.25 - lean * 0.6 + side * s * 0.13
		bend = 0.3 + cos(gait) * 0.1
		out = side * -0.06
	elif carry == 4 and k == shift % 2: # clutches the belly; the other hand hangs
		up = 0.75 - lean * 0.5
		bend = 1.75
		out = side * -0.6
	elif carry == 5: # claws spread
		up = 0.6 - lean * 0.5 + side * s * 0.2
		bend = 0.95 + side * s * 0.2
		out = side * (0.7 + 0.1 * sin(clock * 3 + k))
	if kept > 0: # past your arm, for your face
		up = 1.5 + sin(clock * 5.1 + k * 2.4) * 0.3
		bend = 0.4 + maxf(sin(clock * 6.3 + k * 1.7), -0.4) * 0.45
		out = side * (0.12 + sin(clock * 3.7 + k * 3) * 0.16)
	if awed:
		up = 1.75
		bend = 1.35
		out = side * -0.3
	if tic > 0:
		up += sin(clock * 57 + k) * 0.5
	if caught > 0 or reeling > 0: # grabs at the air
		var much := maxf(caught, clampf(reeling * 2.2, 0, 1) * 0.8)
		up = lerpf(up, 1.5 + sin(clock * 21 + k * 2) * 0.5, much)
		out = lerpf(out, side * 0.95, much)
		bend = lerpf(bend, 0.35, much)
	if absf(sideways) > 0.05: # hands up between this zombie and the other zombies
		up = lerpf(up, 1.0, minf(absf(sideways) * 1.6, 1))
		bend = lerpf(bend, 1.6, minf(absf(sideways) * 1.6, 1))
	if close and touching > 0 and loosened <= 0 and (basis.inverse() * (wall_at - position)).x * side > 0.1: # feels along the wall
		reach(i, body.global_transform.affine_inverse() * (wall_at + Vector3.UP * (1.05 + 0.1 * sin(gait)) * size + flow.normalized() * 0.3 * size), Vector3(side, -0.6, 0.6), 0.25 * touching)
		return
	turn(i, up, 0, out, 0.25)
	turn(i + LOWER, bend, 0, 0, 0.25)

# Draws back, then throws the whole upper body into the blow.
func hit_out() -> void:
	var back := strike < wind_up
	var fast := 0.6 if not back else 0.3
	for k in 2:
		if blow != 2 and blow != k:
			continue
		var side := 1.0 if k else -1.0
		if back:
			turn(3 + k * 2, 2.7, 0, side * 0.45, fast)
			turn(8 + k * 2, 0.9, 0, 0, fast)
		elif strike < wind_up + 0.2:
			turn(3 + k * 2, 0.75, 0, side * -0.5, fast)
			turn(8 + k * 2, 0.15, 0, 0, fast)
	if strike < wind_up + 0.2:
		var twist := 0.0 if blow == 2 else 0.6 if blow else -0.6
		var much := 1.0 if kept <= 0 else 0.35 # your arm's in the way
		turn(0, (0.25 if back else -0.75) * much, twist * (-1.0 if back else 1.0) * much, 0, fast)
		turn(1, -0.1 if back else 0.4, 0, tilt, fast)

# A leg is gone: the zombie lurches onto the stump, grabs at the air, goes down on both hands, lies there, and then looks up.
func topple(delta: float) -> void:
	var before := 1 - toppling / TOPPLE
	toppling -= delta
	var t := 1 - maxf(toppling, 0) / TOPPLE
	var sink := smoothstep(0.0, 0.3, t)
	var over := pow(clampf((t - 0.2) / 0.27, 0, 1), 2) # falls faster and faster
	var up := smoothstep(0.76, 0.98, t)
	var twitch := sin(t * 70) * 0.09 * float(t > 0.52 and t < 0.7)
	velocity = Vector3(0, velocity.y - 18 * delta, 0) - basis.z * (1.5 if t < 0.47 else 0.0) * size
	move_and_slide()
	flinch = 0
	jolt = jolt.lerp(Vector3.ZERO, 0.1)
	var pelvis: Node3D = pieces[HIPS].node
	var bounce := sin(clampf((t - 0.47) / 0.12, 0, 1) * PI) * 0.07
	pelvis.position = Vector3(lame_side * 0.12 * sink * (1 - over), lerpf(lerpf(0.69, 0.42, sink), 0.16, over) + bounce, 0.4 * over)
	turn(HIPS, lerpf(-0.2 * sink, -1.35, over), 0, -lame_side * (0.42 * sink * (1 - over) + 0.1), 0.6)
	turn(0, lerpf(0.25 * sink, lerpf(-0.12, 0.35, up), over) + jolt.x + bounce, lame_side * -0.4 * sink * (1 - over) + twitch, -lame_side * 0.25 * sink * (1 - over), 0.5)
	turn(1, lerpf(0.4, lerpf(-0.25, 1.05, up), over), twitch * 3 + (sin(t * 60) * 0.25 * up), tilt, 0.35)
	for k in 2:
		var side := 1.0 if k else -1.0
		var i := 3 + k * 2
		if over < 0.35: # grabs at nothing
			turn(i, 1.5 + sin(t * 30 + k * 2) * 0.7, 0, side * (1.1 if side == lame_side else 0.5), 0.35)
			turn(i + LOWER, 0.5, 0, 0, 0.3)
		else: # lands on both hands, then the arms give way
			reach(i, Vector3(side * (0.34 + 0.12 * float(t > 0.5)), 0.03, -0.62 - 0.1 * k), Vector3(side, 0.8, 0.5), 0.55)
		turn(2 + k * 2, lerpf(0.5 if side != lame_side else 0.15, -0.25, over), 0, side * 0.12, 0.35)
		turn(i - 1 + LOWER, lerpf(-1.1 if side != lame_side else -0.3, -0.12, over), 0, 0, 0.35)
	if before < 0.47 and t >= 0.47:
		set_hull()
		arena.play("knee_break", position)
		arena.spray(position + Vector3.UP * 0.25, (basis.x * lame_side + Vector3.UP * 0.7).normalized(), 1.6)
		for n in 3:
			arena.stains.drip(position + Vector3(randfn(0, 0.3), 0.3, randfn(0, 0.3)), 0.6)
	if before < 0.78 and t >= 0.78:
		arena.play("crawls", position, throat)

# The crawler hauls the body along on both arms, chest up: a hand slams down ahead and stays put while the body drags past the hand,
# then the other one. The hips and whatever is left of the legs scrape along behind.
func crawl() -> void:
	keep_step()
	var rear := clampf(1 - absf(strike - wind_up) / 0.25, 0, 1) if strike < wind_up + STRIKE else 0.0 # up, to strike
	var heave := absf(sin(stride))
	var sway := cos(stride) # which side is pulling
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(sway * 0.06, 0.16, 0.4), 0.3)
	turn(HIPS, -1.3, sway * 0.2, sway * 0.15)
	turn(0, 0.32 + heave * 0.22 + rear * 0.35 + jolt.x, sway * 0.18, sway * 0.18)
	turn(1, 0.95 - heave * 0.3 - rear * 0.4, -sway * 0.3 + randfn(0, 0.12), tilt + sway * 0.2)
	for k in 2:
		var i := 3 + k * 2
		var side := 1.0 if k else -1.0
		var step := fposmod(stride / TAU + 0.5 * k, 1.0)
		var ahead: float # how far in front of the shoulder the hand is
		var lift := 0.0
		if step < PULL: # planted
			ahead = lerpf(0.55, -0.24, step / PULL)
		else: # lifts off, swings round and settles; no snatching at either end
			var t := (step - PULL) / (1 - PULL)
			ahead = lerpf(-0.24, 0.55, smoothstep(0, 1, t))
			lift = pow(sin(PI * t), 2) * 0.3
		if blow == 2 or blow == k:
			ahead = lerpf(ahead, 0.7, rear)
			lift = lerpf(lift, 0.75, rear)
		var shoulder: Vector3 = in_body(pieces[i].home) * pieces[i].node.position
		var hand := Vector3(shoulder.x + side * 0.12, 0.03 + lift, shoulder.z - ahead)
		if close and rear <= 0 and rising <= 0:
			hand = body.global_transform.affine_inverse() * tread(2 + k, stride / TAU + 0.5 * k - PULL, 1 - PULL, Vector3(side * 0.42, 0, -0.42), 0.7, 0.3) + Vector3.UP * 0.03
		reach(i, hand, Vector3(side, 0.7, 0.5), 0.28 if hand.y > 0.08 else 0.6)
	for k in 2: # dead weight, trailing from side to side
		var side := 1.0 if k else -1.0
		turn(2 + k * 2, -0.25 + sway * side * 0.12, 0, side * 0.12 - sway * 0.2, 0.15)
		turn(7 + k * 2, -0.12 - maxf(sway * side, 0) * 0.35, 0, 0, 0.15)

# How far out of the grave the zombie is: a hand, the head, the chest, then the rest, in heaves.
static func height(t: float) -> float:
	const HEAVES := [[0.0, 0.05], [0.1, 0.2], [0.26, 0.22], [0.4, 0.37], [0.5, 0.39], [0.64, 0.62], [0.72, 0.64], [0.88, 0.93], [1.0, 1.0]]
	for i in range(1, HEAVES.size()):
		if t <= HEAVES[i][0]:
			return lerpf(HEAVES[i - 1][1], HEAVES[i][1], smoothstep(HEAVES[i - 1][0], HEAVES[i][0], t))
	return 1.0

# One hand bursts out of the earth, then both take hold of the edge and haul the rest up.
func climb(delta: float) -> void:
	if rope:
		arena.crane.climbs_down(self, delta)
		return
	if below > 0:
		arena.debt.scale_wall(self, delta)
		return
	var before := 1 - rising / RISE
	rising -= delta * haste
	if peeks > 0 and before >= 0.46: # the zombie's hands are on the edge, and the face just over the edge
		peeks -= delta
		rising += delta * haste
	var t := 1 - maxf(rising, 0) / RISE
	var lip := self.lip if vaults else 0.0
	var stares := smoothstep(0.24, 0.42, t) * (1 - smoothstep(0.46, 0.62, t)) if came_back and vaults else 0.0 # at you
	position.y = ground + lip - DEPTH * size * (1 - height(t)) + 0.24 * stares * size
	if vaults:
		var out := lands_at + vaults * 1.5 * (1 - smoothstep(0.84, 1.0, t))
		position = Vector3(out.x, position.y, out.z)
		if blends > 0: # the zombie hung there a moment ago, and the player saw the zombie
			blends -= delta
			var upright := Transform3D(Basis(Vector3.UP, atan2(vaults.x, vaults.z)), position)
			transform = blend_from.interpolate_with(upright, smoothstep(0, 1, 1 - maxf(blends, 0) / BLENDS))
		if rising <= 0:
			velocity = Vector3.ZERO
			var over := -vaults
			vaults = Vector3.ZERO # the zombie is on the floor, so anything that makes the zombie limp now needn't get the zombie out of the wall
			if randf() < 0.45 and arena.lean.far < 6 and ground > arena.floor_y(arena.wave) - 1 and not arena.player.last.how: # head first. Not where the zombie would roll off again, and not on a narrow walkway
				limp()
				shove(over * randf_range(2, 3.5) + Vector3.UP)
			ground = maxf(ground, arena.floor_y(arena.wave)) # the zombie may have come up out of a shaft
			return
	for k in 4: # the earth moves with every heave
		var when: float = [0.05, 0.28, 0.52, 0.74][k]
		if before < when and t >= when and vaults:
			arena.play("knuckle" if k else "groan", position + Vector3.UP * 2, 1.3, -2)
			arena.burst(Vector3(position.x, ground + lip, position.z), Color("6a665e"), 12, 0.07)
		elif before < when and t >= when:
			arena.dig(Vector3(position.x, ground + 0.1, position.z) - basis.z * 0.2, [1.0, 0.8, 1.3, 0.7][k] * size)
	var top := (ground + lip - position.y) / size # where the floor is, seen from the feet
	stride += delta * 5
	if crawling and t > 0.7:
		crawl()
		return
	var pelvis: Node3D = pieces[HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, 0.69, 0), 0.3)
	var heave := sin(t * 40) * 0.12
	turn(HIPS, -0.1, 0, heave * 0.5)
	turn(0, lerpf(-0.55 if t > 0.4 and t < 0.85 else -0.15, 0.1, stares), heave, heave)
	turn(1, lerpf(0.6 if t > 0.36 else -0.5, 0.0, stares), sin(t * 23) * 0.35 * (1 - stares), tilt)
	for k in 2:
		var side := 1.0 if k else -1.0
		var i := 3 + k * 2
		var out := 0.02 if k == look % 2 else 0.24 # when this hand breaks through
		var down := 0.26 if k == look % 2 else 0.38 # and when the hand slams down on the edge
		if t < down: # clawing at the air
			var up := top + 0.45 if t > out else top - 0.3
			reach(i, Vector3(side * 0.18 + sin(t * 50 + k) * 0.06, up, -0.12 + cos(t * 43) * 0.06), Vector3(side, 0, 0.6), 0.6)
		elif t < 0.86:
			reach(i, Vector3(side * 0.46, top + 0.08, -0.34), Vector3(side, 0.8, 0.6), 0.45)
		else:
			turn(i, 0.6, 0, side * 0.12, 0.12)
			turn(i + LOWER, 0.5, 0, 0, 0.12)
		if t > 0.68 and k == 0: # gets a knee up
			reach(2, Vector3(-0.14, minf(top + 0.02, 0.45), -0.3 * (1 - t) * 3), Vector3.FORWARD, 0.3)
		else:
			turn(2 + k * 2, 0.1 + sin(t * 30 + k * 3) * 0.2, 0, 0, 0.2)
			turn(7 + k * 2, -0.25, 0, 0, 0.2)

# Lurches forward with each pull and nearly stops in between.
func lurch() -> float:
	return 0.6 + 0.8 * sin(stride) * sin(stride)

func is_head(at: Vector3) -> bool:
	return not crawling and at.y - global_position.y > HEAD_Y * size

func _physics_process(delta: float) -> void:
	if chief:
		chief.step(delta)
	if goes_down:
		if parts:
			tumble(delta)
		if parts.is_empty() or position.y < (arena.City.STREET + 1 if not arena.crane else ground - arena.crane.LONG):
			queue_free()
		return
	if position.y < ground - 1.5 and rising <= 0 and feud and feud.friend and not feud.lifts and not parts and not arena.collapse: # a friendly zombie always finds the way back
		feud.digs_out()
	if position.y < ground - FALL and rising <= 0:
		goes_down = not arena.collapse and (arena.debt.over(self) or arena.crane != null) # the zombie may be back (debt.gd). From a floor that leans the player sees zombies fall all the way
		if not arena.debt.caught(self): # or lands on a car
			arena.city.street.takes(self)
		if health > 0 and not arena.collapse:
			kick = parts[0].linear_velocity if parts else velocity
			var had := [arena.cash, arena.score, arena.best, arena.player.edge.owed, arena.crane.owed if arena.crane else 0]
			var hangs: bool = arena.player.edge.how != "" # the player, from the edge: down there the player needs to see, and the player hears the zombie fall
			var evicted: bool = arena.has("evict") and not came_back and not (arena.crane and arena.crane.falling) # once each, and a corner that drops isn't your doing
			if not unpaid:
				if arena.crane:
					arena.crane.goes_down()
				if evicted:
					if not hangs:
						arena.hud.announce("EVICTED")
					arena.earn(EVICTION.pays, true)
					arena.player.mend(EVICTION.heals)
			arena.only_here(die)
			if unpaid:
				arena.cash = had[0]
				arena.score = had[1]
				arena.best = had[2]
				arena.player.edge.owed = had[3]
				if arena.crane:
					arena.crane.owed = had[4]
		if not goes_down or not parts:
			queue_free()
		return
	if parts:
		tumble(delta)
		return
	if lurks and frozen <= 0:
		arena.rush.above.hold(self, delta)
		return
	if dying > 0:
		last_moments(delta)
		return
	if volts and volts.step(delta):
		return
	kept -= delta * 5 # here, or a zombie that takes the player's boot with the player's hand still on the zombie's chest stays as straight as a post, far from the hand
	if clutch:
		clutch.step(delta)
		return
	if stake and frozen <= 0:
		stake.step(delta)
		return
	if upset and frozen <= 0:
		if arena.lean.pours_out(): # nobody sways at an edge that drops
			limp()
			return
		upset.step(delta)
		return
	if toppling > 0:
		topple(delta)
		return
	if arena.lean.far > 0 and pinned <= 0 and not sliding and arena.lean.carries(self, delta):
		return
	if burrow and frozen <= 0 and burrow.step(delta):
		return
	if getting_up > 0 and frozen <= 0 and pinned <= 0:
		slow -= delta
		if rouse:
			clock += delta
			rouse.step(delta)
		else:
			getting_up -= delta
		return
	if frozen > 0 and sliding:
		glide(delta)
		return
	if frozen > 0:
		frozen -= delta
		if frozen <= 0:
			tint()
		elif position.distance_to(arena.player.position) < 1.5:
			hurt(1) # walk into frozen zombies to break the ice
		return
	slow -= delta
	if pinned > 0:
		pinned -= delta
		velocity = push * 15
		move_and_slide()
		return
	if reeling > 0 and rising <= 0:
		reeling -= delta
		push = push.lerp(Vector3.ZERO, 1 - exp(-(7.0 if not slams else 3.5) * delta)) # so much weight goes on for longer
		velocity = Vector3(push.x, velocity.y - 18 * delta, push.z)
		move_and_slide()
		stride += push.length() * delta * 2.2 # a few steps to stay up
		flinch = clampf(reeling * 2.2, 0, 1)
		if not crawling:
			walk()
		return
	if feud and feud.step(delta):
		return
	var target: Vector3 = arena.player.position
	var to := target - position
	var flat := Vector3(to.x, 0, to.z)
	var dist: float = flat.length() - arena.player.girth
	if dist > 0.1:
		face(facing() - position, delta)
	groan -= delta
	if groan <= 0 and arena.debt.phase != "hush":
		groan = randf_range(3.5, 9)
		arena.play(Arena.Sfx.Foley.CALLS.get(kind, "groan"), position + Vector3.UP * (0.45 if crawling else 1.45), throat)
	if rising > 0:
		climb(delta)
		return
	if swallows > 0:
		arena.rush.rear(self, delta)
		return

	think -= delta
	if think <= 0:
		think = 0.25
		find_way(target)
		if randf() < 0.1:
			strafe = -strafe

	if sees and not screamed and dist < 12 and harks <= 0: # the zombie has seen the player
		screamed = true
		if kind == "runner" or randf() < 0.25:
			arena.play("scream" if kind == "runner" else Arena.Sfx.Foley.CALLS.get(kind, "snarl"), position + Vector3.UP * (0.45 if crawling else 1.45), throat * (0.85 if crawling else 1.0))

	# One stuck zombie would keep the next floor from ever appearing.
	unseen = 0.0 if sees else unseen + delta
	if unseen > LOST and not arena.over:
		goes_under(arena.ways.way_back())
		return

	if temper(delta) or called != Vector3.INF and arena.rush.bell and arena.rush.bell.mob(self, delta):
		return
	var dir := Vector3.ZERO
	var business: Variant = errand(delta) if not arena.over else null
	var holding := not crawling and sees and keeps_back(dist)
	if arena.over:
		pass
	elif business != null:
		dir = business
	elif casting >= 0: # stands still for the cast
		cast(delta)
	elif holding:
		dir = flat.normalized().cross(Vector3.UP) * strafe
		if dist < shy:
			dir -= flat.normalized()
	elif arena.player.fall.spared(): # the zombies left after a KABOOM wait until the player is standing again
		dir = arena.player.last.crowd(self, flat, dist)
	elif dist > MELEE_RANGE * 0.7 or not sees or kept > 0 or absf(to.y) > 1.7: # the zombie may stand right above the player, or below
		dir = flat
		if route.size() > 2:
			dir = arena.cell_center(route[1].x, route[1].y) - position
			if Vector2(dir.x, dir.z).length() < 0.5:
				route.remove_at(0)
	dir.y = 0
	var keen := maxf(dir.length(), 1) if business != null else 1.0
	dir = dir.normalized()
	if final and dist > 2.5: # the last zombie doesn't come in a straight line
		dir = dir.rotated(Vector3.UP, sin(clock * 5.3) * 0.6 * smoothstep(2.5, 7, dist))
	if kept > 0: # slower the closer the zombie is, or the zombie would tremble there
		dir *= clampf((dist - PRESSES) * 5, -0.5, 1)
	if (Engine.get_physics_frames() + shift) % 4 == 0:
		jostle()
	dir += crowding
	be_moody(delta, dist)
	if harks > 0:
		harks -= delta
		awed = awed and harks > 0
		dir = Vector3.ZERO
		if awed and trip <= 0: # away from the sight, with both eyes still on the sight
			dir = ((position - awed_by) * Vector3(1, 0, 1)).normalized() * 0.75
			zest = 1.0
	elif lost > 0:
		lost -= delta
		attack = maxf(attack, 0.4)
		stray = stray.rotated(Vector3.UP, sin(clock * 0.9) * delta * 1.4 + float(is_on_wall()) * delta * 5)
		dir = stray * 0.8
	var pace := speed * (1 + frenzy * 0.55) * (0.4 if slow > 0 else 1.0) * (0.55 * lurch() if crawling else 1.0)
	if rage > 0:
		pace *= BRUTE.fast
	if not crawling and not boss and not slams:
		pace *= zest * (1.0 if kind != "runner" else 1.1) * (1 + 0.3 * minf(sway, 1.2) * (cos(gait) ** 2 - 0.5)) * (1.0 if trip <= 0 else 1.5 if trip > TRIP * 0.45 else 0.4)
	drive(dir * pace * keen, delta)
	shamble(Vector2(velocity.x, velocity.z).length() * delta)
	if casting >= 0 and not crawling:
		cast_pose()
	if crawling:
		drip_time -= delta
		if drip_time <= 0:
			drip_time = 0.22
			arena.stains.drip(position - basis.z * -0.6, 0.35)
	if is_on_wall() and holding:
		strafe = -strafe

	if arena.over:
		return
	attack -= delta
	warned -= delta
	if holding:
		if attack <= 0:
			begin_cast()
	elif business == null and fights() and sees and absf(to.y) < 2 and (boss or not arena.player.edge.how): # the player isn't up there. The zombies come to the edge (tread.gd)
		var reach := reach_out()
		# Start the cry on the last stride. The swing and the hit stay in time with the animation.
		var lead := maxf(0.7 - wind_up, 0)
		if warned <= 0 and attack <= lead:
			var closing: float = (velocity - arena.player.velocity).dot(flat.normalized())
			if dist < reach + lead * maxf(closing, 0) and arena.out_of_view(position):
				arena.play("lunge", position + Vector3.UP, throat)
				warned = 0.78
		if warned <= 0 and strike > wind_up + 0.2:
			arena.sounds.hear_breath(self, dist)
		if dist < reach and attack <= 0:
			attack = 1.4 if not slams else 1.6 if rage > 0 else 2.2
			strike = 0.0
			blow = 2 if boss else randi() % 3
			if warned <= 0:
				var callout: String = "crawls" if crawling else Arena.Sfx.Foley.STRIKE.get(kind, "snarl")
				arena.play(callout, position + Vector3.UP * (0.45 if crawling else 1.45), throat)
	if strike < wind_up + STRIKE:
		var landing := strike < wind_up + 0.06
		strike += delta
		if landing and strike >= wind_up + 0.06:
			slam(dist)

func find_way(target: Vector3) -> void:
	route = arena.path(position, target if called == Vector3.INF else called, not crawling and size > 1.1)
	sees = arena.ray(position + Vector3.UP * 1.5, target + Vector3.UP * 1.4, Arena.WORLD).is_empty()
	if sees:
		nearest_way = 999
	elif route and route.size() < nearest_way: # a long way round isn't lost
		nearest_way = route.size()
		unseen = 0.0
	if not burrow and arena.holes.tunnels:
		burrow = Burrow.find(self, target)

# Down into the ground here, and up again there.
func goes_under(at: Vector3) -> void:
	unseen = 0.0
	nearest_way = 999
	rising = RISE
	velocity = Vector3.ZERO
	ground = at.y
	position = at + Vector3.DOWN * DEPTH * size

# On two feet again, whatever the zombie was doing, whatever has hold of the zombie and wherever the zombie is stuck. The caller then puts the zombie somewhere else.
func recovers_fully() -> void:
	limp() # which ends nearly everything there is
	if parts:
		gather()
	taken_over()
	for i in own if pieces.size() >= own else 0:
		if not pieces[i].has("gone"):
			pieces[i].node.transform = Transform3D(Basis.IDENTITY, pieces[i].at)
	if standing:
		standing.kill()
	if frozen > 0:
		tint()
	clutch = null
	upset = null
	stake = null
	volts = null
	rouse = null
	set_physics_process(true)
	for what: String in ["frozen", "held", "toss_time", "impact", "hurled", "ram", "reeling", "pinned", "harks", "lost", "kept", "peeks", "below", "blends", "spared", "resting", "slow"]:
		set(what, 0)
	for what: String in ["thrown", "soft", "lurks", "dragged"]:
		set(what, false)
	sliding = Vector3.ZERO
	goals = []
	slipping = {}
	remove_meta("goes")
	vaults = Vector3.ZERO
	called = Vector3.INF
	push = Vector3.ZERO
	strike = 9.0
	think = 0.0
	spots.fill(Vector3.INF)
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO)
	collision_layer = Arena.ENEMY
	collision_mask = Arena.SOLID | Arena.FENCE
	hull.disabled = false
	set_hull()

func face(way: Vector3, delta: float) -> void:
	var light: bool = arena.city.kaboom.stares()
	var to: Vector3 = arena.city.kaboom.way if light else (awed_by if awed else arena.player.position) - position
	var still := harks > 0 and hears != Vector3.INF
	if still or called != Vector3.INF:
		to = (hears if still else called) - position
	gaze = clampf(angle_difference(rotation.y, atan2(-to.x, -to.z)), -1.2, 1.2) if sees or light or still else sin(clock * 0.8) * 0.5
	off = angle_difference(rotation.y, atan2(-way.x, -way.z))
	if crawling:
		rotation.y += off * 10 * delta
		return
	var most := 3.6 if not hurries() else 6.0
	turning = move_toward(turning, clampf(off * 7, -most, most), 32 * delta)
	rotation.y += turning * delta

func drive(want: Vector3, delta: float) -> void:
	want = arena.lean.climbs(self, want)
	var grip := (30.0 if crawling else 13.0 if not hurries() else 22.0) * delta
	velocity.x = move_toward(velocity.x, want.x, grip)
	velocity.z = move_toward(velocity.z, want.z, grip)
	velocity.y -= 18 * delta
	move_and_slide()
	trip = maxf(trip - delta, -3)
	touching = move_toward(touching, 0, delta * 3)
	if close and is_on_wall() and flow.length() > 0.5:
		var out := get_wall_normal()
		if absf(out.y) < 0.3:
			wall_at = position - out * hull.shape.radius
			touching = 1.0

# Keeps zombies from stacking on top of each other. Close to the player zombies feel the crowd: zombies knock shoulders, and turn sideways to get past.
func jostle() -> void:
	crowding = Vector3.ZERO
	bumped -= 4.0 / 60
	var beside := 0.0
	for other in get_tree().get_nodes_in_group("enemies"):
		var away: Vector3 = position - other.position
		if other.clutch and other != self and arena.player.holds.keeps(other): # the zombie in the player's fist stays there, so other zombies would be pushed right into the player's face
			away = (position - arena.player.position) * Vector3(1, 0, 1)
			crowding += away.normalized() * clampf((1.8 - away.length()) * 6, 0, 1.6)
			continue
		if absf(away.x) > 1.2 or absf(away.z) > 1.2 or other == self or slams and not other.slams: # the smaller zombies get out of the way of a zombie that slams
			continue
		away.y = 0
		var far := away.length()
		if far > 1.2 or far < 0.001:
			continue
		away /= far
		crowding += away * (1.2 - far)
		if not close or crawling or other.crawling:
			continue
		var side := away.dot(basis.x) # the side of this zombie where the other zombie is not
		if far < 1.0:
			beside += side
		if far < 0.8 and bumped <= 0 and flow.dot(away) < -0.4:
			bumped = randf_range(0.7, 1.6)
			arena.play("jostle", position + Vector3.UP)
			trunk.speed += Vector3(randf_range(-1, 1), side * 3.5, -signf(side) * 4)
			other.trunk.speed += Vector3(0, randf_range(-2, 2), signf(away.dot(other.basis.x)) * 4)
			if randf() < 0.12:
				stumble_on()
				Brink.by_enemies(other, -away, 4) # right at the edge the other zombie may be the zombie who pays for the bump
	sideways = lerpf(sideways, clampf(beside * 1.2, -0.75, 0.75), 0.4)

# Zombies hurry, dawdle, and now and then stand still and listen.
func be_moody(delta: float, dist: float) -> void:
	if harks > 0:
		return
	if boss or slams or kind in ["summoner", "necromancer"]:
		zest = move_toward(zest, 1.0, delta * 3) # or the zombie would never walk again after listening to something
		return
	if came_back and kind == "runner": # a rush of two or three metres, and then the leg that the fall broke gives way
		rushes -= delta
		if rushes <= 0:
			rushes = randf_range(0.95, 1.5)
			stumble_on()
			flinch = 0.6
		zest = move_toward(zest, 0.35 if rushes > 0.75 else 1.3, delta * 7)
		return
	pacing_left -= delta
	if pacing_left <= 0:
		if pacing == 0: # that was you
			pacing = 1.45
			pacing_left = randf_range(0.8, 1.6)
			trunk.speed += Vector3(-3, 0, 0)
		elif dist > 6 and randf() < (0.2 if kind != "runner" else 0.07):
			pacing = 0.0
			pacing_left = randf_range(0.7, 1.6)
		else:
			pacing = [0.8, 1.0, 1.1, 1.3].pick_random() if kind != "runner" else [0.9, 1.0, 1.1, 1.25].pick_random()
			pacing_left = randf_range(2, 6)
		if storms:
			pacing = 1.45
			pacing_left = INF
	zest = move_toward(zest, maxf(pacing, 1.0) if dist < 5 else pacing, delta * 3)

# A bell. The zombie stops halfway through any action.
func hark(secs: float) -> void:
	hears = Vector3.INF
	if boss or rising > 0 or parts or health <= 0 or frozen > 0:
		return
	harks = secs * (0.6 if slams else 1.0)
	pacing = 0.0
	pacing_left = 0.0
	zest = 0.0
	attack = maxf(attack, harks)
	strike = 9.0
	if casting >= 0:
		stop_casting()
	if gear:
		gear.spoil()
	trunk.speed += Vector3(4, randf_range(-3, 3), 0)

# Something happened over there that the zombie has never seen: the zombie stops, stares and holds both arms before the face.
func gapes(at: Vector3, secs: float) -> void:
	if pieces.size() < 11 or harks > 0 or lost > 0 or strike < wind_up + STRIKE or crawling:
		return
	hark(secs)
	awed = harks > 0
	awed_by = at
	trunk.speed += Vector3(9, 0, randf_range(-3, 3)) # the zombie's head and shoulders first
	if not awed or slams:
		return
	arena.play("crowd_gasp", mouth(), throat)
	var roll := randf()
	if roll < 0.2: # the zombie's legs aren't quick enough, and the zombie sits down
		arena.later.append([get_instance_id(), "launch", [position - at, 2.6]])
	elif roll < 0.6:
		stumble_on()

# The zombie turns on the spot, reaches about and goes off somewhere.
func lose_track(secs: float) -> void:
	if boss or rising > 0 or parts or health <= 0 or frozen > 0:
		return
	if lost <= 0:
		stray = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	lost = maxf(lost, secs * (0.5 if slams else 1.0))
	if casting >= 0:
		stop_casting()

# Whether this machine moves the zombie. If not, another player's machine moves the zombie (coop.gd) and this machine only shows the zombie.
func lives_here() -> bool:
	return is_physics_processing()

# Two bytes for the other machines about what a pose doesn't show, and what a puppet does with the two bytes in every frame.
func shows() -> Array:
	return [clampi(roundi(casting * 20) + 1, 1, 255) if casting >= 0 else 0, gear.told() if gear else 0]

func show_as(a: int, b: int, _delta: float) -> void:
	casting = (a - 1) / 20.0 if a else -1.0
	if gear:
		gear.hears(b)

# A puppet that stays still, whatever the other machines say.
func holds_still(_a: int) -> bool:
	return false

# The player has done something to a puppet that needs the puppet's own step, so from now on the puppet belongs to the player's machine.
func disturbed() -> bool:
	return not parts.is_empty() or held > 0 or pinned > 0 or reeling > 0 or toppling > 0 or upset != null or frozen > 0 and not flags & arena.Coop.FROZEN

# Not in the middle of anything, so another machine can go on with the zombie.
func calm() -> bool:
	return not disturbed() and not volts and not feud and stooped.is_empty() and slipping.is_empty() and not clutch and not lurks and swallows <= 0 and frozen <= 0 and getting_up <= 0 and casting < 0 and rising <= 0 and kept <= 0 and strike > wind_up + STRIKE

# The zombie has just become this machine's, and the zombie may have been in the middle of something this machine knows nothing about.
func taken_over() -> void:
	pass

# Where the eyes of the zombie's prey are.
func eyes_of_prey() -> Vector3:
	return arena.player.camera.global_position if lives_here() else arena.coop.eyes_of(whose)

# How close the zombie gets before the zombie strikes.
func reach_out() -> float:
	return MELEE_RANGE * size

func strength() -> float:
	return (1 - 0.3 * int(armless(3)) - 0.3 * int(armless(5))) * (1 + frenzy * 0.5)

func hurries() -> bool:
	return kind == "runner" or final

# Another errand the zombie has to do first (hurler.gd, or a bell): which way to go for the errand, or null.
func errand(delta: float) -> Variant:
	if arena.collapse: # a zombie about to be buried has something better to do
		return arena.collapse.errand(self)
	if burrow:
		return burrow.leads(delta)
	if called == Vector3.INF:
		return null
	var way := (called - position) * Vector3(1, 0, 1)
	if route.size() > 2:
		way = (arena.cell_center(route[1].x, route[1].y) - position) * Vector3(1, 0, 1)
		if way.length() < 0.5:
			route.remove_at(0)
	return way.normalized() * float(way.length() > 1.0 or route.size() > 2)

# The zombie looks where the zombie walks, and only the head is on the player. A zombie that keeps a distance walks sideways.
func facing() -> Vector3:
	if lost > 0:
		return position + stray * 3
	if harks > 0 and hears != Vector3.INF:
		return hears
	if called != Vector3.INF and route.size() <= 2:
		return called
	return arena.cell_center(route[1].x, route[1].y) if route.size() > 2 and not keeps_back(position.distance_to(arena.player.position)) else arena.player.position

# Whether the zombie would rather stay away from the player, and whether the zombie hits.
func keeps_back(dist: float) -> bool:
	return kind == "spitter" and dist < SHOOT_RANGE and not final and not storms

func fights() -> bool:
	return kind != "spitter" or crawling or final or storms

# A summoner's doing: 0 when the frenzy is over.
func excite(much: float) -> void:
	if (much > 0) != (frenzy > 0):
		frenzy = much
		usual_eyes()
	frenzy = much

func usual_eyes() -> void:
	if frenzy > 0 or rage > 0:
		glare(Color("ff2a14"), 1.5 if not final else 2.2)
	elif came_back: # red as the lights on the towers, and nothing in the city's windows is
		glare(Color("ff0a02"), 1.5)
	else:
		glare(Color("ff3a2a") if boss else Color("4dff72") if raised else Color("ffd23a"), 1.3 if raised else 1.0)

# brute.gd: whether the zombie is too busy to do anything else.
func temper(delta: float) -> bool:
	return gear != null and gear.acts(delta)

# The zombie's blow lands.
func slam(dist: float) -> void:
	if dist < MELEE_RANGE * size * 1.25 and absf(arena.player.position.y - position.y) < 2:
		arena.player.hurt(maxi(int(damage * strength()), 1), position)

func armless(i: int) -> bool:
	return is_lost(i) or is_lost(lower_of(i))

func begin_cast() -> void:
	attack = randf_range(2.8, 4.2)
	casting = 0.0
	var arms := [0, 1].filter(func(k: int) -> bool: return not armless(3 + k * 2))
	throwing = arms.pick_random() if arms and randf() < THROWS else -1
	acid_breath = arena.play("retch" if throwing < 0 else "belly_hand", mouth(), throat)

# The spitter was hit while spitting or throwing.
func spoil() -> void:
	if casting < CAST.gone: # the acid goes down the wrong way
		arena.play("choke_back", mouth(), throat)
		arena.burst(mouth(), Orb.ACID, 14, 0.05)
		stop_casting()
		attack = maxf(attack, 1.6)

# Getting ready to spit or throw, and then spitting or throwing.
func cast(delta: float) -> void:
	var before := casting
	casting += delta
	if crawling:
		stop_casting()
		return
	if throwing >= 0 and before < 0.32 and casting >= 0.32: # digs into the spitter's own belly
		Gore.carve(pieces[0], Vector3(randf_range(-0.12, 0.12), -0.08, -0.2), 0.13)
		settle(0)
		arena.spray(mouth() + Vector3.DOWN * 0.6, -basis.z, 0.9)
		arena.play("dig_out", position + Vector3.UP, throat)
		if casting < 0 or health <= 0: # the digging killed the spitter
			return
		lump = Arena.mesh_box(Vector3(0.22, 0.2, 0.22), Arena.matte(Color("7a1414")), Vector3(0, -0.26, -0.04))
		lump.add_child(Arena.mesh_box(Vector3(0.13, 0.12, 0.13), Arena.glow(Orb.ACID, 2.5), Vector3(0.07, 0.05, -0.05)))
		pieces[8 + throwing * 2].mesh.add_child(lump)
	elif throwing < 0 and casting < CAST.gone and int(before * 14) != int(casting * 14): # the acid runs over
		arena.burst(mouth(), Orb.ACID, 1, 0.045)
	if before < CAST.gone and casting >= CAST.gone:
		spit()
	if casting >= CAST.over:
		stop_casting()

func stop_casting() -> void:
	if is_instance_valid(acid_breath):
		arena.hush(acid_breath)
	casting = -1.0
	pieces[0].mesh.scale = Vector3.ONE
	if is_instance_valid(lump):
		lump.queue_free()
	lump = null

# The spitter leans back while the belly swells, then snaps forwards. Or the spitter reaches into the belly, winds up and throws.
func cast_pose() -> void:
	var t: float = casting / CAST.gone
	if throwing < 0:
		var full := smoothstep(0, 0.95, t) if t < 1 else 0.0
		pieces[0].mesh.scale = Vector3(1 + full * 0.16, 1 + full * 0.05, 1 + full * 0.42 + sin(casting * 30) * 0.03 * full)
		if t < 1:
			turn(0, 0.62 * full, 0, sin(casting * 24) * 0.04, 0.35)
			turn(1, 0.45 * full + sin(casting * 21) * 0.1, 0, 0, 0.35)
		elif casting < CAST.gone + 0.24:
			turn(0, -0.85, 0, 0, 0.75)
			turn(1, 0.62, 0, 0, 0.75)
		for k in 2: # arms back, then flung behind the spitter
			turn(3 + k * 2, -0.5 * full if t < 1 else -1.0, 0, (k * 2 - 1) * (0.35 + 0.4 * full), 0.3)
		return
	var i := 3 + throwing * 2
	var side := throwing * 2 - 1.0
	if casting < 0.36: # into the belly
		reach(i, Vector3(0, 0.95, -0.3), Vector3(side, -0.4, 0.3), 0.5)
		turn(0, -0.35, side * 0.3, 0, 0.3)
		turn(1, -0.4, 0, 0, 0.3)
	elif t < 1: # back and up
		turn(i, 2.9, 0, side * 0.4, 0.3)
		turn(i + LOWER, 1.1, 0, 0, 0.3)
		turn(0, 0.35, side * -0.7, 0, 0.3)
		turn(1, 0.1, side * 0.5, 0, 0.3)
	elif casting < CAST.gone + 0.26: # and over the top
		turn(i, 0.6, 0, side * -0.3, 0.7)
		turn(i + LOWER, 0.1, 0, 0, 0.7)
		turn(0, -0.75, side * 0.7, 0, 0.7)

func mouth() -> Vector3:
	return pieces[1].mesh.global_transform * Vector3(0, -0.12, -0.24)

func spit() -> void:
	var orb := Orb.new()
	orb.arena = arena
	orb.flesh = throwing >= 0
	orb.position = lump.global_position if is_instance_valid(lump) else mouth()
	if is_instance_valid(lump):
		lump.queue_free()
	orb.aim(arena.player.position + Vector3.UP * 1.25, SPIT * (1.35 if orb.flesh else 1.0))
	arena.game.add_child(orb)
	if arena.coop:
		arena.coop.net.tell("spit", [orb.position, orb.velocity, orb.flesh, false])
	arena.play("lob" if orb.flesh else "spit", orb.position)

# --- What a boss does that happens to everybody ---

# Each player's own machine does the boss's deed: what the player sees of the deed, what the deed does to the player, and to the zombies of that machine.
func does(what: String, at := Vector3.ZERO, way := Vector3.ZERO, much := 0.0) -> void:
	if arena.coop and lives_here() and not arena.quiet:
		arena.coop.net.tell("deed", [tag, what, at, way, float(much)])
	happen(what, at, way, much)

func happen(what: String, at: Vector3, way: Vector3, much: float) -> void:
	var was: bool = arena.quiet
	arena.quiet = true
	arena.only_here(deed.bind(what, at, way, much))
	arena.quiet = was

func deed(what: String, at: Vector3, _way: Vector3, much: float) -> void:
	if what == "ring":
		chief.ring(at, much)

# The boss is down to the second or third phase. fresh: the boss was already in the phase before the player came.
func changes(_phase: int, _fresh: bool) -> void:
	pass

# Where the nearest part is of a boss who's too big for one place, as "position" would be.
func nearest_to(_from: Vector3) -> Vector3:
	return position

func hurt(amount: int, head := false) -> void:
	if feud and feud.friend: # only the zombie's opponent can hurt a friendly zombie, and feud.gd keeps count of the damage
		return
	if clinging:
		arena.debt.hit(self, amount, head)
		return
	if Engine.get_physics_frames() - recent_frame > 15:
		recent_frame = Engine.get_physics_frames()
		recent = 0
	recent += amount
	if health <= 0:
		return
	Brink.notice(self)
	if boss:
		amount = chief.takes(amount)
	elif kind == "brute" and not head and not doomed:
		amount = maxi(int(amount * BRUTE.tough), 1)
	if frenzy > 0 and not doomed:
		amount = maxi(int(amount * (1 - frenzy * 0.35)), 1)
	if spared and not doomed:
		amount = clampi(amount, 0, maxi(health - spared, 0))
	if frozen > 0:
		frozen = 0
		tint()
		arena.play("shatter", position)
		arena.burst(position + Vector3.UP, Color("a8f0ff"), 40)
		shattered = true
		amount = maxi(amount, max_health / 8 if boss else health)
		health -= amount
		arena.blast(position + Vector3.UP, 6.0 if arena.has("shards") else 3.0, shatter, false)
		if arena.has("shards"):
			for e in arena.near(position, 6):
				e.chill(0.5, 0, shatter)
	else:
		health -= amount
	arena.only_here(arena.burst.bind(middle(), Color("6a0808"), 6, 0.055))
	flinch = 1.0
	if volts:
		volts.hit()
	if casting >= 0:
		spoil()
	if upset and health > 0:
		upset.hit()
	if health <= 0:
		if head:
			arena.earn(arena.per_head(50 if points else 0))
			if not boss:
				arena.player.shots.took_head(self)
		arena.only_here(die) # friends see the zombie die on the friends' own machines
		if head and not boss:
			ruin_head(float(recent) / max_health)
			if dying > 0 and pieces[1].has("gone"): # the rest hasn't noticed yet
				death = "headless"
				dying = DEATHS.headless
			if arena.has("sendoff"):
				arena.player.shots.send_off(self)
		blow_up.call_deferred() # once every pellet has landed
	elif cold <= 0: # what's cold stays blue
		skin.emission_energy_multiplier = 0.5
		reddens = create_tween()
		reddens.tween_property(skin, "emission_energy_multiplier", 0.0, 0.15)

# Blood that every player's machine makes alone, because every machine has been told what the zombie lost.
func pours_out(at: Vector3, dir: Vector3, power: float) -> void:
	arena.only_here(arena.spray.bind(at, dir, power))

func die() -> void:
	health = 0
	if volts:
		volts.goes_off()
	pours_out(middle(), away(), 1.2)
	if not (wave and burst and arena.city.kaboom.sweeping()):
		arena.play("kill", position, throat)
	remove_from_group("enemies")
	died = Engine.get_physics_frames()
	collision_layer = Arena.DEAD
	for b in parts:
		b.collision_layer = b.collision_layer & ~Arena.ENEMY | Arena.DEAD
	held = 0
	if brood:
		brood.queue_free()
		brood = null
		if not kick and not shattered and position.y > ground - FALL:
			arena.hatch(self)
	add_to_group("bodies")
	if crawling and arena.has("splash"):
		arena.blast.call_deferred(position + Vector3.UP * 0.4, 3.4, 90)
	var fell := not rope.is_empty()
	if vaults: # the zombie lets go, and the fall is long
		rising = 0
		below = 0
		rope = {}
	var buried := rising > 0
	if buried and not torn_out(): # still in the ground
		collision_layer = 0
		set_physics_process(false)
		var sink := create_tween()
		sink.tween_property(self, "position:y", position.y - DEPTH, 0.6)
		sink.tween_callback(queue_free)
	elif not buried and not fell and lingers():
		death = "torch" if torch else ["knees", "knees", "back", "spin"].pick_random() if kind != "host" else "knees"
		dying = DEATHS[death]
	else:
		if upset is Brink and not kick:
			kick = upset.out * 2.6 + Vector3.UP
		limp(not shattered)
		if not kick:
			kick = (position - arena.player.position).normalized() * 3.5 + Vector3.UP * 1.5
		shove(kick)
	arena.enemy_died(self)

# Whether the zombie stays up for a moment before the zombie drops.
func lingers() -> bool:
	return torch or not vaults and not stake and not clutch and not upset and not kick and not parts and not crawling and not shattered and getting_up <= 0 and (dragged or randf() < 0.75)

# An explosion reached the zombie.
func blasted(at: Vector3, amount: int) -> void:
	if health <= 0 or sliding: # something else was faster
		return
	if gear and gear.blast(at, amount):
		return
	kick = (position + Vector3.UP - at).normalized() * 9 + Vector3.UP * 4
	blown = true
	if not clings_on(amount, 0.35):
		hurt(amount)
		if health <= 0 and rising <= 0:
			blow_apart(0.6)
		elif health > 0 and amount > max_health / 4 and randf() < 0.35: # lives, but not in one piece
			var i := randi_range(2, 5) if not boss else 3 + 2 * (randi() % 2)
			sever(i, kick)
			lose(i)
	kick = Vector3.ZERO

# Dead, but still standing.
func last_moments(delta: float) -> void:
	dying -= delta
	var t: float = 1 - maxf(dying, 0) / DEATHS[death]
	var off: Vector3 = position - arena.player.position
	off.y = 0
	off = off.normalized()
	velocity = Vector3(0, velocity.y - 18 * delta, 0)
	jolt = jolt.lerp(Vector3.ZERO, 0.08)
	drip_time -= delta
	if drip_time <= 0:
		drip_time = 0.1
		arena.stains.drip(position + Vector3(randfn(0, 0.15), 0.3, randfn(0, 0.15)), 0.4)
	match death:
		"torch": # runs about blindly, beating at the flames, and then the legs give way
			if is_instance_valid(fire_cry):
				fire_cry.global_position = middle()
			elif t >= 0.2 and t - delta / DEATHS.torch < 0.2 and arena.city.kaboom.over_you:
				fire_cry = arena.play("burning", middle(), clampf(throat, 0.8, 1.05), 0, self)
			spun = lerpf(spun, randf_range(-1, 1), 0.06)
			rotation.y += (spun * 7 + sin(dying * 5) * 3) * delta
			velocity -= basis.z * 4.2 * (1 - t * t)
			stride += delta * 13
			walk()
			turn(0, 0.35 - 0.9 * smoothstep(0.7, 1, t), sin(stride * 1.3) * 0.5, 0, 0.35)
			turn(1, 0.7, sin(stride * 1.9) * 0.6, 0, 0.35)
			for k in 2:
				turn(3 + k * 2, 2.2 + sin(stride * 1.6 + k * 2.4) * 1.0, 0, (k * 2 - 1) * (0.7 + sin(stride * 1.1 + k) * 0.5), 0.4)
				turn(8 + k * 2, 0.9 + cos(stride * 1.7 + k) * 0.8, 0, 0, 0.4)
		"knees":
			var down := smoothstep(0.05, 0.5, t)
			var bend := 1.65 * down
			var pelvis: Node3D = pieces[HIPS].node
			pelvis.position = pelvis.position.lerp(Vector3(0, 0.05 + THIGH + SHIN * maxf(cos(bend), 0.12), 0), 0.5)
			turn(HIPS, -0.15 * down, 0, 0.05)
			turn(0, jolt.x - 0.2 - 0.75 * smoothstep(0.6, 1, t), jolt.y, jolt.z + 0.1)
			turn(1, 0.35 - 1.0 * smoothstep(0.4, 0.9, t), 0, tilt)
			for k in 2:
				turn(2 + k * 2, 0.12, 0, (k * 2 - 1) * 0.12)
				turn(7 + k * 2, -bend, 0, 0, 0.5)
				turn(3 + k * 2, 0.15 + (0.9 if carry == k else 0.0) * (1 - t), 0, (k * 2 - 1) * 0.15, 0.15)
				turn(8 + k * 2, 0.3 + (1.3 if carry == k else 0.0) * (1 - t), 0, 0, 0.15) # clutches the chest
		"back": # stumbles away from the shot
			velocity += off * 2.6 * (1 - t * 0.6)
			stride -= delta * 11
			walk()
			turn(0, 0.45 + jolt.x, jolt.y, jolt.z, 0.3)
			for k in 2:
				turn(3 + k * 2, 1.9 - k * 0.4, 0, (k * 2 - 1) * 0.7, 0.25)
				turn(8 + k * 2, 0.5, 0, 0, 0.25)
		"spin":
			rotation.y += spun * 9 * delta * (1 - t * 0.5)
			velocity += off * 1.2
			stride += delta * 7
			walk()
			turn(0, -0.3, spun * 0.6, spun * 0.35, 0.3)
			for k in 2:
				turn(3 + k * 2, 0.5, 0, (k * 2 - 1) * 1.1, 0.25)
		"headless": # a few more steps, grabbing at nothing
			velocity -= basis.z * 1.5 * (1 - t)
			stride += delta * 6
			walk()
			for k in 2:
				turn(3 + k * 2, 1.6 + sin(stride * 1.7 + k * 2) * 0.6, 0, (k * 2 - 1) * 0.3, 0.2)
			if randf() < 0.3:
				arena.stains.drip(position + Vector3(randfn(0, 0.4), 1, randfn(0, 0.4)), 0.35)
	move_and_slide()
	if dying <= 0:
		limp()
		shove(velocity + (off * 1.8 if death == "back" else -basis.z * 1.4))

# Where to bleed from: the chest, or just above the grave if the chest is still in the grave.
func middle() -> Vector3:
	var at := position + Vector3.UP * 1.1
	if rising > 0:
		at.y = maxf(at.y, ground + 0.3)
	return at

# Killed halfway out of the grave: what's still in the ground stays there, and the rest is a body like any other.
# Returns false if the chest isn't out yet; then whatever does stick out bursts.
func torn_out() -> bool:
	var chest_out: bool = pieces[0].mesh.global_position.y > ground + 0.1
	for i: int in [1, 3, 5, 8, 10, HIPS, 2, 4, 7, 9]:
		var piece := pieces[i]
		if piece.has("gone"):
			continue
		if piece.mesh.global_position.y < ground:
			remove_piece(i)
		elif not chest_out:
			pop(i)
	if chest_out:
		rising = 0
	return chest_out

func away() -> Vector3:
	return (global_position + Vector3.UP - (hit_from if hit_from != null else arena.player.camera.global_position)).normalized()

# --- A KABOOM ---

# The wave gets here. The zombie catches fire, turns black and is hurled along, each zombie in a different way. Behind a wall the zombie is only knocked
# down. The wave throws bosses back, and costs a boss a third of the boss's health.
func swept(way: Vector3) -> void:
	var fire = arena.city.kaboom
	if health <= 0: # one of the dead
		for b in parts:
			if not b.freeze:
				b.sleeping = false
				b.apply_central_impulse((way * randf_range(7, 15) + Vector3.UP * randf_range(2, 6)) * b.mass)
		return
	fire.kindle(self, 9.0 if not boss else 5.0)
	fire.flame(middle(), 0.3 * size, 14)
	skin.emission = Color("ff4a08")
	skin.emission_energy_multiplier = 0.25 # hardly, so the zombie is a black shape before the fire
	blacken()
	if boss:
		excite(0.0) # the wave knocks the frenzy out of the boss
		chief.sure = true
		hurt(max_health / 3)
		chief.sure = false
		if health > 0:
			push = way * 15
			reeling = 0.9
			strike = 9.0
			attack = maxf(attack, 1.4)
		return
	sliced = true # enough happens to the zombie
	burst = true
	blown = true
	var roll := randf()
	kick = way * randf_range(8, 20) / size + Vector3.UP * randf_range(5, 10)
	var lee: Dictionary = arena.ways.shelter(position, -way, false)
	if lee and lee.position.distance_to(position) < 4.5: # right behind the wall
		kick = way * 3 + Vector3.UP * 2.5
	elif roll < 0.3: # apart at every joint
		shattered = true
	elif roll < 0.5 and can_torch(): # still standing
		torch = true
		kick = Vector3.ZERO
	held = 0
	toss_time = 0
	end_flight()
	hurt(max_health * 4)
	if parts and not torch:
		shove(kick) # the zombie may have been in the air already
		for b in parts:
			b.angular_velocity = random_direction() * (14 if shattered else 7)
			b.linear_velocity += random_direction() * (4.0 if shattered else 0.8)
		if shattered:
			arena.spray(middle(), way, 2.5)

func blacken() -> void:
	if arena.coop and not arena.quiet and not arena.apart:
		arena.coop.net.tell("charred", [tag])
	var chars := create_tween()
	chars.tween_property(skin, "albedo_color", Arena.CHAR.lerp(Color.WHITE, 0.3 if boss else 0.0), 0.45)
	if not boss:
		chars.tween_callback(burn_clothes)
	chars.tween_property(skin, "emission_energy_multiplier", 0.05 if not boss else 0.0, 0.8)

# Whether the zombie can run about in flames before the zombie drops.
func can_torch() -> bool:
	return pieces.size() >= own and rising <= 0 and not parts and not crawling and not brood and not slams and not boss and not stake and frozen <= 0 and toppling <= 0 and getting_up <= 0 and not upset

func burn_clothes() -> void:
	if is_instance_valid(rags):
		rags.hide()
	for piece in pieces:
		for extra in piece.mesh.get_children():
			if extra is MeshInstance3D and extra not in eyes:
				extra.material_override = Arena.burnt

# Flung against a wall by the wave. The zombie leaves a hole in the wall.
func meets_wall(way: Vector3) -> void:
	smashed = true
	var torso := parts[0]
	var hit: Dictionary = arena.ray(torso.position - way * 0.5, torso.position + way * 1.6, Arena.WORLD)
	if not hit:
		arena.play("thud", position)
		return
	arena.stains.crater(hit.position, hit.normal, way, true)
	arena.spray(torso.position, hit.normal, 2.4)
	arena.city.kaboom.flame(torso.position, 0.24, 20)
	if arena.city.kaboom.over_you:
		arena.play("body_wall", hit.position, 0.82)
	arena.later.append([get_instance_id(), "pop", [[1, 3, 5].pick_random()]])

# --- Losing pieces ---

func blow_up() -> void:
	if recent >= max_health * OVERKILL and rising <= 0 and not sliced:
		blow_apart(0.65)

# Each part but the torso has this chance to come off, whole or in bits.
func blow_apart(chance: float) -> void:
	if boss:
		return
	burst = true
	limp(not shattered)
	for i: int in [7, 8, 9, 10, 1, 2, 3, 4, 5]:
		if randf() < (chance if i < HIPS else chance * 0.4):
			if randf() < 0.5:
				pop(i)
			else:
				sever(i, kick + away() * 3 + random_direction() * 4 + Vector3.UP * 3)
	if chance < 1 and parts and randf() < 0.5: # the body tears in two as well
		arena.later.append([get_instance_id(), "tear", []])
	var torso := pieces[0]
	Gore.carve(torso, Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.15, 0.15)), 0.24)
	if not torso.has("dirty"):
		torso.dirty = true
		settle.call_deferred(0)
	pours_out(torso.mesh.global_position, (away() + Vector3.UP * 0.6).normalized(), 2.5)
	arena.play("chest", position)

func tear() -> void:
	if parts and health <= 0 and not raised:
		var was: bool = arena.quiet
		arena.quiet = true # the body tears another way on every player's machine
		slice(Plane(random_direction(), pieces[0].mesh.global_position), away())
		arena.quiet = was

# A deadly headshot. Small guns mostly leave a hole or take a slab off; the more overkill, the more likely the head is all gone.
func ruin_head(force: float) -> void:
	var head := pieces[1]
	if head.has("gone"):
		return
	var roll := randf() + clampf((force - 1) * 0.25, 0, 0.6)
	if roll > 1.1:
		pop(1)
		return
	if roll > 0.95: # clean off
		sever(1, away() * 4 + Vector3.UP * 4 + random_direction())
		return
	if roll > 0.4: # the top, the face, a side or the back
		var out := Vector3(randfn(0, 1), absf(randfn(0.5, 0.8)), randfn(0, 1)).normalized()
		var at: Transform3D = head.mesh.global_transform
		var off := Gore.cut(head, Plane((at.basis * out).normalized(), at * (out * randf_range(-0.04, 0.08))))
		if off:
			shatter_piece(off, randi_range(1, 3))
			pours_out(at.origin, ((at.basis * out).normalized() + away()).normalized(), 2.0)
			arena.play("head", position, randf_range(1.05, 1.3))
	else: # in one side and out the other
		var through: Vector3 = (head.mesh.global_basis.inverse() * away()).normalized()
		Gore.carve(head, through * 0.13, randf_range(0.14, 0.19))
		pours_out(head.mesh.global_transform * (through * 0.2), away(), 2.2)
		arena.play("crack", position)
	arena.stains.bleed(head.mesh, Vector3.ZERO, Vector3.UP, 1.5)
	if head.has("cells") and not head.has("dirty"):
		head.dirty = true
		settle.call_deferred(1)

# Throws a piece as a few uneven lumps. The lumps are worked out on another thread, and fly a frame or two later.
func shatter_piece(piece: Dictionary, lumps: int) -> void:
	var from: Transform3D = piece.mesh.global_transform
	var turned := from.basis.orthonormalized()
	var off := away()
	var here := arena.get_instance_id() # this one may be gone by then
	var worn := skin
	Gore.later(Gore.shatter.bind(Gore.snapshot(piece, piece.get("cells", piece.solid)), lumps), func(all: Array) -> void:
		var place := instance_from_id(here)
		for lump: Array in all if place else []:
			var m := MeshInstance3D.new()
			m.mesh = Gore.mesh_of(lump[0])
			m.set_meta("own", worn)
			place.gib_body(m, from, lump[1], turned * lump[2] * randf_range(5, 14) + off * randf_range(1, 5) + Vector3.UP * randf_range(1.5, 5)))

# Bursts a part into bits.
func pop(i: int) -> void:
	var piece := pieces[i]
	if piece.has("gone"):
		return
	Gore.split(piece)
	for j in hanging_from(i):
		sever(j, away() * 3 + random_direction() * 3 + Vector3.UP * 3)
	shatter_piece(piece, randi_range(4, 9))
	pours_out(piece.mesh.global_position, (away() + Vector3.UP).normalized(), 1.8)
	arena.play("head" if i == 1 else "rip", position)
	remove_piece(i)

# Which body part a shot meets: the piece and where on the piece. Empty if the shot slips past all the pieces.
func struck(from: Vector3, dir: Vector3) -> Dictionary:
	var found := {}
	var nearest := INF
	for i in pieces.size():
		if pieces[i].has("gone"):
			continue
		var at: Variant = Innards.meet(pieces[i], from, dir, Gore.meet(pieces[i], from, dir))
		if at == null:
			continue
		var where: Vector3 = pieces[i].mesh.global_transform * at
		if where.distance_to(from) < nearest:
			nearest = where.distance_to(from)
			found = {piece = i, on_piece = at, position = where}
	return found

# How big a hole the shot makes. A head has less flesh than the head seems to have, with an open mouth and sockets.
func hole_of(i: int, power: int) -> float:
	return clampf(0.14 + power * 0.0011, 0.15, 0.2 if i == 1 else 0.3) * (0.75 if is_limb(i) else 0.9 if i == 1 and not boss else 1.0) * (0.6 if boss else 0.8 if kind == "brute" else 1.0)

func wound(i: int, at: Vector3, power: int) -> void:
	var piece := pieces[i]
	if piece.has("gone"):
		return
	if piece.has("gear"):
		if gear:
			gear.hit(i, at, power)
		return
	var chunks := Gore.carve(piece, at, hole_of(i, power)) if not is_tough(i) else scar(i, at, power)
	if arena.coop and not arena.quiet:
		arena.coop.wounded(self, i, at, power)
	knock(i, at, power)
	jolt += Vector3(0.1, clampf(at.x * -2 if i == 0 else [-0.5, 0.5][int(i in [5, 10])] if i in [3, 5, 8, 10] else 0.0, -0.5, 0.5), randf_range(-0.15, 0.15)) * clampf(power / 50.0, 0.4, 1.4)
	jolt = jolt.limit_length(0.9)
	pours_out(piece.mesh.global_transform * at, away(), clampf(0.25 + power * 0.008, 0.3, 1.5) if chunks or is_tough(i) else 0.3)
	if not piece.has("dirty"): # several pellets, one rebuild
		piece.dirty = true
		# Just after the bang, or the player wouldn't hear the gore. Big guns sound deeper.
		get_tree().create_timer(0.05, false).timeout.connect(arena.play.bind("gore", global_position + Vector3.UP, clampf(1.15 - power * 0.0025, 0.7, 1.15) * randf_range(0.9, 1.1)))
		if i > 0 and randf() < 0.35: # bone
			arena.play("crack", position, randf_range(1.0, 1.4))
		settle.call_deferred(i)

# Shots don't shoot such parts away, as long as the boss is alive (scars.gd): a boss's head, chest and legs.
func is_tough(i: int) -> bool:
	return boss and health > 0 and not is_arm(i)

# Whose skin that is, for scars.gd.
func part_name(i: int) -> String:
	return pieces[i].what[2]

func lost_share() -> float:
	return 1 - clampf(float(health) / max_health, 0, 1)

# Skin, flesh and at most the outermost blocks. Returns how many blocks look worse than before.
func scar(i: int, at: Vector3, power: int) -> int:
	var piece := pieces[i]
	var worse := Scars.hit(piece, kind, part_name(i), at, hole_of(i, power) * 1.15, lost_share())
	if Gore.many(piece, piece.shed) > 5 and randf() < 0.6: # a scrap of the piece flies off
		arena.add_gib(piece, piece.shed, away() * randf_range(-2.5, 1) + random_direction() * 2.5 + Vector3.UP * randf_range(1.5, 4))
	piece.erase("shed")
	piece.worse = piece.has("worse") or worse > 0
	return worse

# What a boss loses at a set moment. Every player's machine takes the part off alone, because the moment depends on the boss's health. quietly: long before the player came.
func maims(i: int, phase: int, quietly := false, lumps := 5) -> void:
	var piece := pieces[i]
	if piece.has("gone"):
		return
	var gone := piece.duplicate()
	gone.cells = Scars.loses(piece, kind, part_name(i), phase)
	if quietly:
		Scars.ages(piece, kind, part_name(i), lost_share())
	redraw(i)
	if quietly or not gone.cells.has(1):
		return
	var at: Transform3D = piece.mesh.global_transform
	var from := at * Gore.extent(piece, gone.cells).get_center()
	shatter_piece(gone, lumps)
	for k in 3:
		pours_out(from, ((from - at.origin).normalized() + random_direction() * 0.5 + Vector3.UP * 0.4).normalized(), 2.2)
	arena.stains.bleed(piece.mesh, at.affine_inverse() * from, Vector3(0, 0.6, -1), 1.8)
	arena.play("head", from, 0.72, 4)
	arena.play("crack", from, 0.8, 4)

# And in the end the whole head.
func bursts_head() -> void:
	if pieces[1].has("gone"):
		return
	var at: Vector3 = pieces[1].mesh.global_position
	for k in 5:
		pours_out(at, (random_direction() + Vector3.UP * 0.7).normalized(), 3.0)
	pop(1)

# The same hole, shot by a friend in the same game. Whether the zombie loses a part to the shot, or dies, the friend's machine says.
func show_wound(i: int, at: Vector3, power: int, from: Vector3) -> void:
	if i >= pieces.size() or pieces.size() < 11 or pieces[i].has("gone"):
		return
	var piece := pieces[i]
	if piece.has("gear"):
		return
	hit_from = from
	if is_tough(i):
		scar(i, at, power)
	else:
		Gore.carve(piece, at, hole_of(i, power))
	if lives_here():
		knock(i, at, power)
	arena.spray(piece.mesh.global_transform * at, away(), clampf(0.25 + power * 0.008, 0.3, 1.5))
	if piece.has("torn"):
		if Gore.many(piece, piece.torn) > 4:
			arena.add_gib(piece, piece.torn, away() * randf_range(2, 5) + random_direction() * 1.5 + Vector3.UP * randf_range(1, 3.5))
		piece.erase("torn")
	arena.play("gore", global_position + Vector3.UP, clampf(1.15 - power * 0.0025, 0.7, 1.15))
	redraw(i)
	hit_from = null

# The part that was hit goes with the shot, hangs in the joint for a moment, and takes the rest along.
func knock(i: int, at: Vector3, power: int) -> void:
	if parts or i >= own:
		return
	var way := basis.inverse() * away()
	var much := clampf(power / 45.0, 0.45, 1.6) / (size * size)
	var axis := Vector3.UP.cross(way) if i in [0, 1, HIPS] else way.cross(Vector3.UP) # a head goes over backwards, an arm that hangs swings up
	var home := in_body(pieces[i].home).basis.orthonormalized()
	var node: Node3D = pieces[i].node
	node.quaternion = (home.inverse() * Basis((axis + Vector3(0, randf_range(-0.4, 0.4), 0)).normalized(), much * (1.05 if i == 1 else 0.7 if i in [0, HIPS] else 1.9)) * home).get_rotation_quaternion() * node.quaternion
	loose[i] = minf(0.6 + much * 0.3, 1)
	loosened = 0.5
	trunk.speed += axis * much * (7.0 if i in [0, 1] else 2.5)
	if i in [3, 8]: # an arm pulls the shoulder round
		trunk.speed.y -= way.z * much * 6
	elif i in [5, 10]:
		trunk.speed.y += way.z * much * 6
	elif i == 0:
		trunk.speed.y += clampf(at.x * 4, -1, 1) * way.z * much * 6
	elif i in [2, 4, 7, 9] and not crawling:
		give[int(i in [4, 9])] = minf(0.5 + much * 0.5, 1.2)

# The dead aren't done: shots go on tearing the bodies up and throwing the bodies about. force is the speed the shot gives the part.
func maul(hit: Dictionary, s: Dictionary, dir: Vector3, force: float) -> void:
	if not hit.has("piece") or rising > 0 or pieces[hit.piece].has("gone"):
		return
	touched = 2.5
	follows = false
	var volley := Engine.get_physics_frames() - died < 8 # pellets of the shot that killed the zombie
	wound(hit.piece, hit.on_piece, s.damage if not s.has("flies") else 10)
	if not volley:
		arena.play("dead_hit", hit.position, 1.19 if hit.piece == 1 else 0.89)
		hurt(s.damage) # only counts how much damage the body takes at once
		if recent >= max_health * OVERKILL * 2 and not burst and not s.has("flies"): # mostly bodies come apart bit by bit
			blow_apart.call_deferred(0.5)
		if dying > 0: # still standing, until now
			limp()
			shove(dir * force * 0.7 + Vector3.UP * 1.5)
	if s.has("nail"):
		nail(dir, s.get("fuse", 0.0), s.damage)
	var b: RigidBody3D = pieces[hit.piece].get("part")
	if not b or b.freeze:
		return
	b.sleeping = false
	b.apply_impulse((dir * force + Vector3.UP * force * 0.35) * b.mass, hit.position - b.global_position)
	if s.has("nail"): # and the parts that hang from the nailed part hang there
		var wall: Dictionary = arena.ray(hit.position, hit.position + dir * 3.5, Arena.WORLD)
		if wall and absf(wall.normal.y) < 0.5:
			b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			b.freeze = true
			b.create_tween().tween_property(b, "global_position", wall.position + wall.normal * 0.14 + b.global_position - hit.position, 0.06)
			arena.play("spike", wall.position)

# --- Blades ---

# Cuts the whole body along a plane: chest, head and whatever limbs are in the way. For the dead, who can be cut again.
func slice(plane: Plane, way: Vector3) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.sliced(self, plane, way)
	if parts:
		gather()
	sliced = true
	if plane.normal.y < 0:
		plane = -plane
	var halves := {} # upper: lower
	for k in pieces.size():
		var torso := pieces[k]
		if torso.root != Vector3.ZERO or torso.has("gone"):
			continue
		var under := Gore.cut(torso, -plane)
		if not under:
			continue
		var joint := Node3D.new()
		body.add_child(joint)
		joint.global_transform = torso.node.global_transform
		var m := MeshInstance3D.new()
		m.mesh = torso.mesh.mesh # both halves look whole until the meshes of the halves are ready
		m.material_override = skin
		joint.add_child(m)
		m.global_transform = torso.mesh.global_transform
		under.merge({mesh = m, node = joint, home = body}, true)
		torso.mass /= 2
		under.mass = torso.mass
		var n := pieces.size()
		halves[k] = n
		pieces.append(under)
		for piece in pieces: # each half keeps the pieces that hang from the half
			if piece.get("on", -1) == k and not plane.is_point_over(piece.mesh.global_transform * piece.hinge):
				piece.on = n
		if torso.has("on"): # hips: each half goes with the matching half of the chest, or the lower half just drops
			var over: bool = plane.is_point_over(torso.mesh.global_transform * torso.hinge)
			if torso.on in halves or halves.values().has(torso.on):
				var chest: int = torso.on if torso.on in halves else halves.find_key(torso.on)
				torso.on = chest
				under.on = halves[chest]
			else:
				(under if over else torso).erase("on")
		redraw(k)
		redraw(n)
		bleed_from_cut(torso)
		bleed_from_cut(under)
	for i in range(1, own):
		var piece := pieces[i]
		if piece.has("gone") or not is_limb(i) and i != 1:
			continue
		var hinge_over := plane.is_point_over(piece.mesh.global_transform * piece.hinge)
		var on := pieces[piece.on]
		if plane.is_point_over(on.mesh.global_transform * Gore.bounds(on).get_center()) != hinge_over: # cut right at the joint
			sever(i, way * 3 + Vector3.UP * randf_range(2, 4.5))
		else:
			cut_limb(i, -plane if hinge_over else plane, way)
	limp(not shattered)
	for b in parts:
		if plane.is_point_over(b.position):
			b.linear_velocity += plane.normal * 1.6 + way * 2.5 + Vector3.UP * 1.2
		else:
			b.linear_velocity -= plane.normal * 1.2
	pours_out(pieces[0].mesh.global_position, (way + Vector3.UP * 0.3).normalized(), 2.5)
	arena.play("rip", position)
	arena.play("crack", position)
	Arena.Sfx.halves_fall(self, halves)

# Takes off what's over the plane. Returns whether there was anything.
func cut_limb(i: int, plane: Plane, way: Vector3) -> bool:
	if pieces[i].has("gone"):
		return false
	var off := Gore.cut(pieces[i], plane)
	if not off:
		return false
	var with := hanging_from(i).filter(func(j: int) -> bool: return plane.is_point_over(pieces[j].mesh.global_transform * pieces[j].hinge))
	var goes := plane.normal * 1.5 + way * randf_range(2, 4) + Vector3.UP * randf_range(1.5, 3.5)
	var fell = arena.add_gib(off, off.cells, goes, with.map(func(j: int) -> Dictionary: return pieces[j]))
	arena.Graft.comes_off(fell, self, i, [off] + with.map(func(j: int) -> Dictionary: return pieces[j]), goes)
	arena.rest.keep(fell, self, i, [off] + with.map(func(j: int) -> Dictionary: return pieces[j]))
	for j: int in with:
		vanish(pieces[j])
	redraw(i)
	bleed_from_cut(pieces[i])
	Innards.cut_through(self, pieces[i], fell)
	return true

# A chain between two arrows goes through the zombie. off: where, from the zombie's position. normal and way: the cut, and where the chain goes on to.
# The parts that the chain cuts off go along with the chain.
func halve(off: Vector3, normal: Vector3, way: Vector3, hurts: int, fast: float) -> void:
	if normal.y < 0:
		normal = -normal
	if health > 0:
		var level := normal.y > 0.7
		var at_legs := off.y < 0.72 * size
		if level and clings_on(hurts, 0.5 if at_legs else 0.12, not at_legs, way):
			return
		sliced = true
		dragged = true # so the zombie stays standing until the cut, because going limp twice takes too long
		hurt(hurts)
		dragged = false
		if health > 0: # too strong for that
			sliced = false
			gash(Plane(normal, position + off), way)
			stagger(way, 16)
			jolt = (jolt + Vector3(0.6, randf_range(-0.6, 0.6), randf_range(-0.4, 0.4))).limit_length(0.9)
			return
		if dying > 0 and level and off.y > (HEAD_Y + 0.08) * size: # only the head, and the rest hasn't noticed yet
			if cut_limb(1, Plane(normal, position + off), way * 2):
				death = "headless"
				dying = DEATHS.headless * randf_range(0.5, 1.2)
				return
	elif burst or pieces.size() > own + 4 or not is_in_group("bodies"):
		return
	if rising <= 0 and not shattered:
		arena.later.push_front([get_instance_id(), "part_ways", [off, normal, way, fast]])

func part_ways(off: Vector3, normal: Vector3, way: Vector3, fast: float) -> void:
	if burst or not is_in_group("bodies"):
		return
	var plane := Plane(normal, position + off)
	slice(plane, way)
	if not parts or fast < 12:
		return
	way.y = 0
	toss = way.normalized() * minf(fast * 0.55, 24) * randf_range(0.8, 1.1)
	toss_time = randf_range(0.25, 0.4)
	dragged = true
	for b in parts:
		b.linear_velocity += toss * (0.9 if plane.is_point_over(b.position) else 0.25)

# The zombie walks into a chain that hangs there.
func trip_on(way: Vector3, hurts: int) -> void:
	if health <= 0 or parts or rising > 0:
		return
	hurt(hurts)
	if health > 0:
		launch(way, 3)

func bleed_from_cut(piece: Dictionary) -> void:
	var plane: Plane = piece.cuts[-1]
	arena.stains.bleed(piece.mesh, plane.project(Gore.bounds(piece).get_center()), plane.normal, 1.5)

# A slash the zombie survives: deep wounds along the blade, and perhaps an arm or a leg.
func gash(plane: Plane, way: Vector3) -> void:
	var from: Vector3 = arena.player.camera.global_position
	for k: float in [-0.25, 0.0, 0.25]:
		var hit := struck(from, (plane.project(pieces[0].mesh.global_position) + way * k * size - from).normalized())
		if hit:
			wound(hit.piece, hit.on_piece, 90)
	for i: int in [2, 3, 4, 5, 7, 8, 9, 10]:
		var root: Vector3 = pieces[i].mesh.global_transform * pieces[i].hinge
		var was_lost := is_lost(i)
		if randf() < 0.3 and (not boss or is_arm(i) and randf() < 0.3) and cut_limb(i, -plane if plane.is_point_over(root) else plane, way):
			arena.play("rip", position)
			if is_lost(i) and not was_lost:
				lose(i)

# Now and then a zombie that should have died loses both legs, or everything below the waist, and keeps coming.
func clings_on(amount: int, chance := CLING, waist := false, way := Vector3.ZERO) -> bool:
	if spared or clinging or amount < health or health <= 0 or crawling or parts or rising > 0 or frozen > 0 or boss or randf() > chance:
		return false
	health = maxi(max_health * 2 / 5, 1)
	if waist:
		sever(HIPS, way * 1.5 + away())
		lose(HIPS)
	else:
		var both := randf() < 0.6
		var one: int = [2, 4].pick_random()
		for i: int in [2, 4]:
			if both or i == one:
				var at := i + LOWER * (randi() % 2) # at the hip or the knee
				sever(at, away() * 2 + random_direction() * 2 + Vector3.UP * 2)
				lose(at)
	pours_out(middle() + Vector3.DOWN * 0.5, away(), 2.0)
	return true

# Some climb out of the grave without legs to begin with.
func start_legless() -> void:
	var one: int = [2, 4].pick_random()
	for i: int in [2, 4]:
		if i == one or randf() < 0.5:
			if randf() < 0.6:
				vanish(pieces[i])
			vanish(pieces[i + LOWER])
	crawling = true
	set_hull()

func is_lost(i: int) -> bool:
	return i < own and pieces[i].get("left", 1.0) < LOSE[i]

# Drops what came loose and redraws the rest.
func settle(i: int) -> void:
	var piece := pieces[i]
	piece.erase("dirty")
	if piece.has("gone"):
		return
	if is_tough(i):
		if not piece.get("worse", true): # the boss's wound was as bad there already
			piece.erase("worse")
			piece.erase("torn")
			return
		piece.erase("worse")
	var was_lost := is_lost(i)
	if piece.has("torn"): # what the shots knocked out flies off in one lump
		if Gore.many(piece, piece.torn) > 4:
			arena.add_gib(piece, piece.torn, away() * randf_range(2, 5) + random_direction() * 1.5 + Vector3.UP * randf_range(1, 3.5))
		piece.erase("torn")
	var fell := Gore.loose(piece)
	if Gore.many(piece, fell) > 3:
		arena.play("chunk", position)
		arena.Graft.falls(self, i, fell, (piece.mesh.global_position - arena.player.position).normalized() * 3 + Vector3.UP * 2)
	redraw(i)
	if piece.left == 0 and i > 0: # the rest of the ragdoll hangs on the torso
		for j in hanging_from(i):
			sever(j, Vector3.UP * 2)
			lose(j)
		remove_piece(i)
	for j in hanging_from(i): # nothing left to hang from
		if not Gore.holds(piece, piece.mesh.to_local(pieces[j].mesh.global_transform * pieces[j].hinge)) and not (boss and not is_arm(j)):
			sever(j, away() * 2 + Vector3.UP * 2)
			lose(j)
	if is_lost(i) and not was_lost and not (boss and health > 0 and not is_arm(i)):
		if i > 1 and Gore.many(piece, fell) <= 3 and piece.left > 0 and not boss: # hanging by a thread
			sever(i, Vector3.UP * 2)
		lose(i)

func redraw(i: int) -> void:
	draw_again(pieces[i])
	if i < 2 and is_instance_valid(rags) and rags.get_parent() == pieces[i].mesh and pieces[i].get("left", 1.0) < 0.72: # not much left for rags or hair to hang from
		rags.hide()

func draw_again(piece: Dictionary) -> void:
	piece.stale = piece.get("stale", 0) + 1 # the piece's mesh is behind until all the changes are in
	var id: int = piece.mesh.get_instance_id()
	Gore.later(Gore.arrays.bind(Gore.snapshot(piece, piece.cells)), func(made: Array) -> void:
		piece.stale -= 1
		var m: MeshInstance3D = instance_from_id(id)
		if m and piece.stale == 0: # or a newer one is coming
			m.mesh = Gore.mesh_of(made))
	for extra in piece.mesh.get_children(): # eyes, mouth
		if extra is MeshInstance3D and Gore.is_cut(piece, extra.position):
			extra.hide()
	Innards.changed(self, piece)

# What the hole shows.
func opens_up(piece: Dictionary) -> void:
	Innards.look(self, piece)

func lose(i: int) -> void:
	arena.play("crack", position)
	if i > 1 and health > 0 and arena.has("drinker") and not clutch: # zombies in the player's fist lose limbs to other attackers
		arena.player.mend(8)
	if i < 2:
		if not boss and health > 0:
			doomed = true
			hurt(health, i == 1)
			if i == 0:
				blow_apart(1)
		elif health <= 0 and i == 1:
			pop(1)
		elif health <= 0 and not burst:
			blow_apart(1)
	elif i in [2, 4, HIPS, 7, 9]:
		if rouse: # the zombie was getting up. The parts still on the floor stay there
			crawling = crawling or not rouse.old_hull.is_empty()
			end_rouse()
		if not crawling and not parts and health > 0 and rising <= 0 and not clutch:
			toppling = TOPPLE
			lame_side = 1.0 if i in [4, 9] else -1.0 if i != HIPS else [-1.0, 1.0].pick_random()
		elif not parts:
			set_hull()
		crawling = true

# Takes a whole part off.
func sever(i: int, speed_now: Vector3) -> void:
	var piece := pieces[i]
	if piece.has("gone") or piece.has("gear"): # gear falls off when the carrier dies (carrier.gd)
		return
	var rest := []
	for j in hanging_from(i):
		rest += [j] + hanging_from(j)
	var off = arena.add_gib(piece, null, speed_now, rest.map(func(j: int) -> Dictionary: return pieces[j]))
	if off and i != HIPS: # which zombie the limb came from, for a necromancer
		off.set_meta("of", self)
		off.set_meta("pieces", [i] + rest)
		off.set_meta("of_kind", [kind, look])
		var limb: Node = off.get_child(1)
		for k in rest.size() + 1: # which piece each mesh of the limb is
			(limb if k == 0 else limb.get_child(k - 1 - rest.size())).set_meta("piece", ([i] + rest)[k])
		arena.Graft.tag(off, self, i, [piece] + rest.map(func(j: int) -> Dictionary: return pieces[j])) # the limb may be of use to a player
	arena.rest.keep(off, self, i, [piece] + rest.map(func(j: int) -> Dictionary: return pieces[j])) # the limb isn't gone (rest.gd)
	if off:
		Innards.ends(off.get_child(1), piece, self)
	arena.play("rip", position)
	remove_piece(i)

# The pieces attached to this one.
func hanging_from(i: int) -> Array:
	return range(1, own).filter(func(j: int) -> bool: return pieces[j].get("on", -1) == i and not pieces[j].has("gone") and not pieces[j].has("gear"))

# Takes away a piece and everything on the piece, and leaves a stump.
func remove_piece(i: int) -> void:
	var piece := pieces[i]
	if piece.has("on"):
		var from: Node3D = pieces[piece.on].mesh
		var stump := from.to_local(piece.mesh.global_transform * piece.hinge)
		arena.stains.bleed(from, stump, stump.normalized(), 2.5)
		if not piece.has("gone"):
			Innards.stub(self, i)
	for j in hanging_from(i):
		for k in hanging_from(j):
			vanish(pieces[k])
		vanish(pieces[j])
	vanish(piece)

func vanish(piece: Dictionary) -> void:
	if not piece.has("gone"):
		piece.was = piece.get("left", 1.0)
	piece.left = 0.0
	piece.gone = true
	torn = true
	piece.mesh.hide()
	if piece.has("part"):
		if piece.has("link"):
			joints.erase(piece.link)
			piece.link.queue_free()
		piece.node.reparent(piece.home) # the node still gets moved after standing up, so the node can't go with the part
		parts.erase(piece.part)
		piece.part.queue_free()
		piece.erase("part")
		piece.erase("link")
	if gear:
		gear.lost_home(piece)

# Crawlers are low and long.
func set_hull() -> void:
	if clutch: # the zombie hangs from a fist
		return
	if crawling:
		hull.shape.radius = 0.48 * size # crawlers' heads are up
		hull.shape.height = 1.7 * size
		hull.rotation.x = PI / 2
		hull.position.y = 0.49 * size
	elif raised: # may have crawled before
		hull.shape.radius = 0.45
		hull.shape.height = 1.8 * size
		hull.rotation.x = 0
		hull.position.y = 0.9 * size

# On both hands for a while, and up again (burrow.gd).
func stoops(low: bool) -> void:
	if low and not crawling:
		stooped = [hull.shape.radius, hull.shape.height, hull.rotation.x, hull.position.y]
		crawling = true
		set_hull()
	elif not low and stooped:
		crawling = [2, 4, HIPS, 7, 9].any(is_lost)
		if not crawling:
			hull.shape.radius = stooped[0]
			hull.shape.height = stooped[1]
			hull.rotation.x = stooped[2]
			hull.position.y = stooped[3]
		stooped = []

# --- What special guns do to the zombie ---

func tint() -> void:
	cold = 0.0
	skin.emission = Color("ff1810")
	skin.emission_energy_multiplier = 0

# Out of the ground right away, so the zombie can be moved.
func unearth() -> void:
	if rope:
		arena.crane.off_rope(self)
	if rising > 0:
		rising = 0
		below = 0
		position.y = ground

# The zombie's muscles let go: every body part becomes a physical object.
func limp(joined := true) -> void:
	if torch:
		arena.hush(fire_cry)
	if parts:
		return
	if burrow:
		burrow.ends()
	if rope:
		arena.crane.off_rope(self)
	if clutch:
		clutch.let_go(false)
	if casting >= 0:
		stop_casting()
	hull.disabled = true
	dying = 0
	toppling = 0
	getting_up = 0
	if rouse:
		rouse.lets_go()
		rouse = null
	pinned = 0
	for piece in pieces:
		if piece.has("gone") or piece.has("fixed"):
			continue
		var node: Node3D = piece.node
		piece.rest = node.transform
		var b := RigidBody3D.new()
		b.top_level = true
		b.mass = piece.mass
		b.continuous_cd = true # or fast parts go through walls
		b.angular_damp = 0.6
		b.collision_layer = Arena.ENEMY if health > 0 else Arena.DEAD
		b.collision_mask = Arena.SOLID | Arena.ROOF
		if parts.is_empty(): # only torsos bump into each other, which is enough and much cheaper
			b.collision_layer |= Arena.BODY
			b.collision_mask |= Arena.BODY
		b.set_meta("zombie", self)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		var box := Gore.bounds(piece)
		shape.shape.size = box.size * size
		b.add_child(shape)
		var at: Transform3D = piece.mesh.global_transform
		b.transform = Transform3D(at.basis.orthonormalized(), at * box.get_center()) # everything before the part is in the world, or each change costs again
		b.linear_velocity = velocity
		b.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
		piece.pivot = at * piece.hinge
		add_child(b)
		node.reparent(b)
		parts.append(b)
		piece.part = b
	if joined:
		for piece in pieces:
			if piece.has("on") and piece.has("part") and pieces[piece.on].has("part"):
				piece.link = join(piece.part, pieces[piece.on].part, piece.pivot, piece.bend)
	passes = -1.0
	limp_for = 0.0
	if vaults: # half over an edge, with the edge between the arms and the legs
		vaults = Vector3.ZERO
		slips_through()
	if stake:
		stake.let_go()
	if upset:
		upset.lets_go()
	if volts:
		volts.went_limp()

# Nothing solid holds the zombie for so long, and after that until the zombie is out of everything. An enemy that goes limp with one half on either side of a
# parapet hangs there by the joints for good, alive, where the player can't find the enemy, and the floor never ends. So use this function for any enemy that goes
# over an edge, and never give the enemy's parts the collisions back by the clock.
func slips_through(least := 0.0) -> void:
	passes = least
	for b in parts:
		b.collision_mask = 0

# Is the zombie clear of everything solid? Over a floor always, or the zombie would sink into the floor.
func gets_out() -> bool:
	var torso := parts[0]
	if not arena.ways.off_edge(position) and arena.ray(torso.position, torso.position + Vector3.DOWN * 2.5, Arena.SOLID | Arena.ROOF):
		return true
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.collision_mask = Arena.SOLID | Arena.ROOF
	for piece in pieces:
		if not piece.has("part"):
			continue
		var b: RigidBody3D = piece.part
		ask.shape = b.get_child(0).shape
		ask.transform = b.transform.scaled_local(Vector3.ONE * 0.85) # the part may touch the wall
		if get_world_3d().direct_space_state.intersect_shape(ask, 1):
			return false
		if piece.has("on") and pieces[piece.on].has("part") and arena.ray(b.position, pieces[piece.on].part.position, ask.collision_mask): # or hang on the other side of the wall
			return false
	return true

func is_solid_again() -> void:
	passes = -1.0
	for b in parts:
		b.collision_mask |= Arena.SOLID | Arena.ROOF
	parts[0].collision_mask |= Arena.BODY

# The zombie has slipped and fallen, or slid over the edge (lean.gd).
func goes_limp() -> void:
	remove_meta("goes")
	slipping = {}
	if parts or health <= 0:
		return
	collision_mask |= Arena.FENCE
	limp()
	thrown = true
	resting = 0

func join(b: RigidBody3D, to: RigidBody3D, at: Vector3, bend: float) -> Joint3D:
	var j := ConeTwistJoint3D.new()
	j.top_level = true
	j.swing_span = bend
	j.twist_span = 0.4
	# The joint's x axis runs down the limb.
	var along := (b.global_position - at).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	j.transform = Transform3D(Basis(along, side, along.cross(side)), at)
	j.node_a = NodePath("../" + to.name) # all the joints hang on this zombie
	j.node_b = NodePath("../" + b.name)
	add_child(j)
	joints.append(j)
	return j

func shove(speed_now: Vector3) -> void:
	if health <= 0 and not arena.quiet and not follows:
		touched = 2.5
	for b in parts:
		b.linear_velocity = speed_now * randf_range(0.85, 1.15)
		b.sleeping = false

func random_direction() -> Vector3:
	return Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()

# Your boot, or the butt of your gun, on hands that hold on to the edge.
func loses_hold(way: Vector3) -> void:
	var out := vaults
	rising = 0
	limp()
	thrown = true
	shove(out * randf_range(3.2, 4.5) + way * 1.5 + Vector3.UP * 0.5)
	var over := Vector3.UP.cross(out) * randf_range(4, 7) # head over heels
	for b in parts:
		b.angular_velocity = over + random_direction() * 5
		b.linear_velocity += over.cross(b.global_position - parts[0].global_position) + random_direction() * 1.6
	arena.play_for_all("wall_cry", position + Vector3.UP, throat)

func launch(dir: Vector3, power: float) -> void:
	if clinging:
		arena.debt.hit(self, 1, false, dir.normalized() * power)
		return
	if boss or health <= 0 and rising > 0:
		return
	if kind == "brute" and health > 0 and power < 20 and not parts: # a brute takes a harder push
		stagger(dir, power)
		return
	unearth()
	limp()
	held = 0
	soft = false
	thrown = health > 0
	resting = 0
	end_flight()
	met = [self]
	dir.y = 0
	toss = dir.normalized() * power
	toss_time = TOSS_TIME if power > 0 else 0.0
	shove(toss + Vector3.UP * minf(power * 0.6, 9))
	parts[0].angular_velocity = random_direction() * randf_range(2, 9)

# By the gravity gun: straight to each point in turn, and the zombie doesn't stop for any enemy on the way.
# solid: the last point is on a floor or a wall. Otherwise the zombie goes on if no enemy is there. eye: where the player is aiming from, to
# find a way around the obstacle the zombie floats behind.
func throw_to(points: Array, power: int, solid := true, eye: Variant = null) -> void:
	unearth()
	limp()
	if not parts: # a parasite or a crow, all in one piece
		var time := maxf(position.distance_to(points[0]) / FLUNG, 0.05)
		launch(Vector3.FORWARD, 0)
		velocity = (points[0] - position) / time + Vector3.UP * 9 * time # makes up for falling
		impact = power
		return
	held = 0
	resting = 0
	thrown = health > 0
	impact = power
	soft = false
	ram = maxi(power / 2, 1)
	met = [self]
	lands = solid
	detours = 0
	if passes >= 0:
		is_solid_again()
	head_for(arena.ways.way_past(parts[0].position, points, solid, eye) if eye != null else points.duplicate())
	for b in parts:
		b.freeze = false # nailed to something
		b.collision_layer &= ~Arena.BODY # zombies behind the thrown zombie would get stuck on the parts
		b.collision_mask &= ~Arena.BODY
		if not solid and b != parts[0]: # off the roof: an arm that catches on a corner would hold the zombie back
			b.collision_mask = 0
		b.linear_velocity = toss
		b.sleeping = false
	parts[0].angular_velocity = random_direction() * randf_range(4, 12)

func head_for(points: Array) -> void:
	goals = points
	stuck = 0
	toss = parts[0].position.direction_to(goals[0]) * FLUNG
	toss_time = 0.3 # and 0.3 is more than the flight needs
	var from := parts[0].position
	for at: Vector3 in goals:
		toss_time += from.distance_to(at) / FLUNG
		from = at

func end_flight() -> void:
	if goals:
		goals = []
		if not lands and not goes_down and parts: # an arm may be in the wall by now, and the zombie would hang there by the arm. The chest is as solid as ever
			passes = 0.0

func fly(delta: float) -> void:
	var torso := parts[0]
	var way := toss.normalized()
	toss_time -= delta
	stuck = stuck + 1 if torso.linear_velocity.dot(way) < toss.length() * 0.25 else 0 # the zombie's own limbs can hold the zombie back for a moment
	if toss_time <= 0 or stuck > 2 or arena.ray(torso.position, torso.position + way * 0.6, Arena.WORLD): # something is in the way
		if not lands and (goals.size() > 1 or not arena.is_roof(goals[0])) and way.y < 0.9 and toss_time > 0 and detours < 4: # leaving, and not going up already
			detours += 1 # a zombie lay on the parapet once and tried forever, and the floor never ended
			var out: Vector3 = arena.ways.off_edge(position)
			head_for(arena.ways.over_top(torso.position, goals) if not out else [torso.position + out.normalized() * 0.8 + Vector3.UP * 0.5] + goals)
		else:
			crash(way)
			return
	var to: Vector3 = goals[0] - torso.position
	if to.length() < 0.25:
		if goals.size() == 1:
			end_flight()
			toss_time = 0
			if lands or arena.near(position, 1.7).any(func(e) -> bool: return e != self and e in met):
				crash(way)
			else: # nothing there, so the zombie goes on
				shove(way * FLUNG)
				speed_before = way * FLUNG
			return
		goals.pop_front()
		to = goals[0] - torso.position
	toss = to.limit_length(FLUNG * delta) / delta
	torso.linear_velocity = toss
	if randf() < 0.4:
		arena.burst(torso.position, Arena.BLOOD, 8, 0.08).fastest = 3

# A thrown zombie knocks down every zombie in the way, once each. With Dominoes the zombies that were hit fly on, into the next zombie.
func run_over(at: Vector3, reach: float, way: Vector3) -> void:
	for e in arena.near(at, reach):
		if e in met or e.rising > RISE * 0.6 or e.thrown or e.clutch:
			continue
		met.append(e)
		arena.play("plough", e.position, 1.1)
		arena.spray(e.middle(), (way + Vector3.UP * 0.4).normalized(), 2.0)
		e.hurt(ram if ram else 60)
		if e.rising > 0: # still halfway in the grave
			continue
		if e.boss or e.kind == "brute":
			e.stagger(way, 12)
			continue
		var after = null
		if arena.has("dominoes"):
			after = arena.player.shots.nearest(e.position, 9, [e] + get_tree().get_nodes_in_group("enemies").filter(func(o) -> bool: return o.thrown or o.rising > 0))
		if after:
			arena.later.push_front([e.get_instance_id(), "throw_to", [[after.position + Vector3.UP * (0.5 if after.crawling else 1.1)], (ram if ram else 60) * 2, false]])
		else:
			arena.later.push_front([e.get_instance_id(), "launch", [way + random_direction() * 0.5, 7]])

# The end of a throw: the zombie stops dead, and whatever the zombie hit gives way.
func crash(way: Vector3) -> void:
	var torso := parts[0]
	var hit: Dictionary = arena.ray(torso.position - way * 0.5, torso.position + way * 1.5, Arena.WORLD)
	if not hit: # skimming the floor
		hit = arena.ray(torso.position, torso.position + Vector3.DOWN * 0.9, Arena.SOLID)
	var out: Vector3 = hit.normal if hit else Vector3.UP
	arena.stains.crater(hit.get("position", torso.position), out, way, not hit.is_empty())
	if hit and absf(out.y) < 0.55: # the wall remembers the body
		arena.holes.shot(hit.position - out * 0.05, 0.42 * size, way)
	if absf(out.y) < 0.55:
		arena.play_for_all("body_wall", hit.position, 0.87, 1)
	else:
		arena.play("crater", hit.get("position", torso.position), 0.91)
	end_flight()
	toss_time = 0
	if gear:
		gear.slams()
	run_over(torso.position + Vector3.DOWN * 0.9, 2.1, way)
	arena.later.append([get_instance_id(), "smash", [impact]])
	impact = 0
	ram = 0
	for b in parts:
		b.linear_velocity = out * randf_range(1.5, 4) + random_direction() * 1.5
	torso.collision_layer |= Arena.BODY
	torso.collision_mask |= Arena.BODY
	speed_before = torso.linear_velocity

# Dragged into a wall by a chain. Some zombies leave a crater, zombies right behind only a stain.
func slam_into(way: Vector3) -> void:
	var hit: Dictionary = arena.ray(parts[0].position - way * 0.3, parts[0].position + way * 1.2, Arena.WORLD)
	if not hit:
		return
	if Engine.get_physics_frames() - slammed > 7:
		slammed = Engine.get_physics_frames()
		arena.stains.crater(hit.position, hit.normal, way, true)
		arena.play_for_all("body_wall", hit.position, 0.95)
	else:
		arena.play("collision", hit.position, 0.9)
		arena.spray(hit.position + hit.normal * 0.2, (way.bounce(hit.normal) + hit.normal).normalized(), 2.5)
		for i in 3:
			arena.splat(hit.position + random_direction() * 0.4 * (Vector3.ONE - hit.normal.abs()), hit.normal, randf_range(0.6, 1.3))
	for b in parts:
		b.linear_velocity = hit.normal * randf_range(0.5, 2) + random_direction()
	speed_before = Vector3.ZERO

# What the wall does to the zombie. The zombie bursts a moment later, because there are rarely fewer than two zombies on the chain.
func smash(hurts: int) -> void:
	var was_alive := health > 0
	hurt(hurts)
	recent = 0 # or the zombie would burst right now
	if health > 0:
		return
	if was_alive:
		shove(Vector3.UP * 2)
	if not burst and hurts >= max_health * OVERKILL:
		arena.later.append([get_instance_id(), "blow_apart", [0.65]])

# Thrown at you by another one.
func hurl(speed_now: Vector3, hurts: int) -> void:
	held = 0
	end_flight()
	toss_time = 0
	resting = 0
	thrown = health > 0
	hurled = hurts
	impact = max_health / 4 if health > 0 else 0
	for b in parts:
		b.linear_velocity = speed_now
		b.angular_velocity = random_direction() * 5
		b.sleeping = false
	speed_before = speed_now

func grab(at: Vector3) -> void:
	if boss:
		slow = HELD_TIME
		return
	unearth()
	limp()
	touched = HELD_TIME + 2.5
	follows = false
	held = HELD_TIME
	thrown = true
	end_flight()
	ram = 0
	resting = 0
	held_at = at
	spin = random_direction() * randf_range(1.5, 8)
	orbit = random_direction() * randf_range(0.6, 2.2)
	orbit_axis = random_direction()
	orbit_speed = randf_range(0.6, 3) * [-1, 1].pick_random()
	shove(Vector3.UP * randf_range(2, 5)) # not all at once

func tumble(delta: float) -> void:
	var torso := parts[0]
	position = torso.position + Vector3.DOWN * 0.9 * size
	if passes >= 0:
		passes = maxf(passes - delta, 0)
		if passes == 0 and gets_out():
			is_solid_again()
	limp_for = limp_for + delta if health > 0 and held <= 0 and not goals and toss_time <= 0 and not goes_down and arena.lean.far <= 0 else 0.0
	if limp_for > WEDGED.digs and not arena.ways.off_edge(position): # the zombie can't get up, whatever the reason. A zombie that hangs over the edge falls
		recovers_fully()
		goes_under(arena.ways.way_back())
		return
	if arena.shell and torso.linear_velocity.length() > 4:
		arena.shell.pierce(torso.position, torso.position + torso.linear_velocity * delta * 3)
		if goals: # thrown over the walls
			arena.shell.burst_through(torso.position, torso.position + torso.linear_velocity * delta)
	bowls -= delta
	if held <= 0 and torso.linear_velocity.length() > 6 and (ram or bowls > 0 or thrown and arena.has("dominoes")):
		run_over(position, 1.5 if ram else 1.9, torso.linear_velocity.normalized())
	if goals:
		fly(delta)
		return
	if soft and health > 0:
		Headlong.flies(self)
	if health <= 0:
		if not keeps and (not arena.crane or not arena.crane.keeps()): # bodies count on the crane
			left -= delta * (0.4 if get_tree().get_node_count_in_group("necromancers") else 1.0) # something to work with
		drip_time -= delta
		if drip_time <= 0 and left > BODY_TIME - 2.5 and not keeps: # a trail, then a pool
			drip_time = 0.12
			arena.stains.drip(torso.position + Vector3(randfn(0, 0.25), 0, randfn(0, 0.25)), 0.5)
		if left <= 0:
			rot_away()
	if held > 0:
		held -= delta
		orbit = orbit.rotated(orbit_axis, orbit_speed * delta)
		var pull := ((held_at + orbit - torso.position) * 5).limit_length(16)
		torso.linear_velocity = torso.linear_velocity.lerp(pull, 1 - exp(-6 * delta))
		torso.angular_velocity = torso.angular_velocity.lerp(spin, 1 - exp(-8 * delta))
		return
	if toss_time > 0:
		toss_time -= delta
		if dragged and arena.ray(torso.position, torso.position + toss.normalized() * 0.8, Arena.WORLD):
			dragged = false
			toss_time = 0
			slam_into(toss.normalized())
			return
		Arena.Sfx.play_wall_hit(self, torso, toss)
		torso.linear_velocity = Vector3(toss.x, torso.linear_velocity.y, toss.z)
		speed_before = toss
		return
	if hurled:
		var me = arena.player
		if parts.any(func(b: RigidBody3D) -> bool: return Vector2(b.position.x - me.position.x, b.position.z - me.position.z).length() < 0.75 and b.position.y > me.position.y - 0.2 and b.position.y < me.position.y + 2):
			if me.dodged > me.DODGE.safe:
				me.hurt(hurled, position)
				me.velocity += speed_before.normalized() * 8 + Vector3.UP * 3
				arena.play("collision")
				shove(speed_before * 0.25 + Vector3.UP * 2)
			else: # the zombie goes on without the player, towards any zombie behind the player
				ram = maxi(max_health / 2, 1)
				soft = true
				met = [self]
			hurled = 0
	var stopped := (speed_before - torso.linear_velocity).length() > 7
	var wall_hit: bool = stopped and wave and burst and health <= 0 and not smashed and absf(speed_before.normalized().y) < 0.6
	if wall_hit:
		meets_wall(speed_before.normalized())
	var hit := stopped or speed_before.y < -2.5 and torso.linear_velocity.y > -0.5
	if hit and ram and not soft:
		crash(speed_before.normalized())
		return
	if stopped and soft:
		soft = false
		ram = 0
		arena.play("backfall", position, 1.05)
	var heavy_hit := hit and slams and speed_before.length() > 3
	if heavy_hit:
		drops(torso.position)
	# Arms and knees can slow the torso over several frames.
	if heavy_hit or slams and speed_before.y < -2.5 and torso.linear_velocity.y >= -2.5:
		if wall_hit or not Arena.Sfx.play_wall_hit(self, torso, speed_before):
			arena.play("topple", torso.position, 0.86)
	elif hit and not wall_hit:
		if not Arena.Sfx.play_wall_hit(self, torso, speed_before):
			arena.play("collision" if hurled else "thud", position)
	if stopped:
		hurled = 0
	speed_before = torso.linear_velocity
	if health <= 0:
		return
	arena.lean.claws(self, delta)
	resting = resting + delta if torso.linear_velocity.length() < 1.2 else 0.0
	if impact and (stopped or resting > 0.2):
		var landed := impact
		impact = 0
		hurt(landed)
		return
	if resting < 0.35:
		return
	# Landed on the edge: the zombie goes over.
	var out: Vector3 = arena.ways.off_edge(position)
	if out:
		if limp_for > WEDGED.frees: # part of the zombie is in the stone
			slips_through(0.5)
		shove(out.normalized() * 4 + Vector3.UP * 3)
		resting = 0
		return
	stand()

# The opposite of limp: the parts stop being physical objects, wherever the parts are.
func gather() -> void:
	velocity = parts[0].linear_velocity
	for i: int in [HIPS] + range(pieces.size()): # what others hang from comes first
		var piece := pieces[i]
		if piece.has("part"):
			piece.node.reparent(piece.home)
			piece.erase("part")
			piece.erase("link")
	for b in parts:
		b.queue_free()
	for j in joints:
		j.queue_free()
	parts.clear()
	joints.clear()

func end_rouse() -> void:
	rouse.lets_go()
	rouse = null
	getting_up = 0
	for i in own:
		if i != HIPS:
			pieces[i].node.position = pieces[i].at

# The zombie gets up (getup.gd). With a time, the body parts only swing back into place for so long.
func stand(time := 0.0) -> void:
	var floor_hit: Dictionary = arena.ray(parts[0].position, parts[0].position + Vector3.DOWN * 6, Arena.SOLID | Arena.ROOF) # so far down, because the zombie may hang over the edge of a hole in the ceiling
	if not floor_hit: # the zombie hangs in the edge of the floor, right under the player
		slips_through()
		return
	if arena.shell and floor_hit.collider == arena.shell.roof: # the zombie lies on top of the ceiling, where the player would never find the zombie
		arena.shell.drop(arena.cell_of(floor_hit.position), Vector3(0.01, -1, 0))
		resting = 0
		return
	set_hull()
	if time > 0:
		position = floor_hit.position
	else:
		rouse = GetUp.new(self, floor_hit.position)
	gather() # after moving, so the parts stay where the parts lie
	velocity = Vector3.ZERO
	if time > 0:
		standing = create_tween().set_parallel()
		for piece in pieces:
			if not piece.has("gone"):
				standing.tween_property(piece.node, "transform", piece.get("rest", piece.node.transform), time)
	hull.disabled = false
	thrown = false
	soft = false
	ram = 0
	getting_up = maxf(time, 0.01)
	think = 0

# --- Raised by a necromancer ---

# Once each, and only if there's enough left: shoot, blow or cut bodies up and the bodies stay down. Not on the way down to the street.
func can_rise() -> bool:
	return health <= 0 and not parts.is_empty() and not goes_down and not raised and not burst and pieces.size() == own and not boss and kind not in ["summoner", "necromancer"] \
		and is_in_group("bodies") and not is_lost(0) and not is_lost(HIPS)

# Limbs lying about that belong to the zombie.
func own_limbs() -> Array:
	if not is_inside_tree(): # the whole game is going
		return []
	return get_tree().get_nodes_in_group("gibs").filter(func(g: Node) -> bool: return g.has_meta("of") and is_instance_valid(g.get_meta("of")) and g.get_meta("of") == self)

# Up again, with every hole the player put in the zombie. Without legs the zombie crawls. revival.gd has put everything in place.
func rise_again() -> void:
	raised = true
	doomed = false
	for g: Node in own_limbs():
		var glued: Array = g.get_meta("pieces")
		if not pieces[pieces[glued[0]].on].has("gone"):
			for i: int in glued:
				var piece := pieces[i]
				piece.erase("gone")
				piece.left = maxf(piece.was, LOSE[i] + 0.05)
				piece.mesh.show()
			g.remove_from_group("gibs")
			g.queue_free()
	patch_head()
	for piece in pieces: # standing straight, whatever the death was like
		piece.rest = Transform3D(Basis.IDENTITY, piece.at)
	remove_from_group("bodies")
	add_to_group("enemies")
	collision_layer = Arena.ENEMY
	for b in parts:
		b.freeze = false # the part may have been nailed to a wall
		b.collision_layer = b.collision_layer & ~Arena.DEAD | Arena.ENEMY
	max_health = maxi(max_health / 2, 1)
	health = max_health
	points = 10
	speed *= 0.85
	hunch = 0.5
	tilt = 0.5 * signf(tilt)
	crawling = [2, 4, 7, 9].any(is_lost)
	recent = 0
	kick = Vector3.ZERO
	impact = 0
	shattered = false
	sliced = false
	thrown = false
	rage = 0
	strike = 9.0
	attack = 1.0
	unseen = 0
	left = BODY_TIME
	arena.alive += 1
	usual_eyes()
	stand(0.0 if keeps else 0.3) # a body that lay there all this time gets up by hand and foot
	keeps = false
	if arena.coop:
		arena.coop.back(self)

# Every raised zombie gets a head again, so there's something to aim at: what's left of the head with some of the holes filled in, or a new head
# from scraps. Never a whole one.
func patch_head() -> void:
	var head := pieces[1]
	var lost := head.has("gone")
	head.erase("gone")
	head.erase("torn")
	Gore.split(head)
	head.cuts = []
	if lost:
		head.cells = head.solid.duplicate()
		for k in 3:
			Gore.carve(head, Vector3(randf_range(-0.2, 0.2), randf_range(0.0, 0.2), randf_range(-0.12, 0.2)), 0.085)
		head.erase("torn")
		Gore.loose(head)
	else:
		var i: int = head.solid.find(1)
		while i >= 0: # from the neck up, where most of the head is still there
			if not head.cells[i] and randf() < 0.55:
				head.cells[i] = 1
			i = head.solid.find(1, i + 1)
		Gore.loose(head)
	if head.left > 0.95: # the head was only torn off, but the head can't come back like new
		Gore.carve(head, Vector3(0.14 * spun, 0.13, randf_range(-0.1, 0.1)), 0.1)
		head.erase("torn")
		Gore.loose(head)
	if is_lost(1) or head.left < 0.6: # too many holes
		head.cells = head.solid.duplicate()
		Gore.carve(head, Vector3(0.12 * spun, 0.12, -0.05), 0.12)
		head.erase("torn")
		Gore.loose(head)
	head.mesh.show()
	for eye in eyes:
		eye.show()
	redraw(1)

# The dead sink into the floor.
func rot_away() -> void:
	arena.memory.bury(self)
	remove_from_group("bodies")
	set_physics_process(false)
	var sink := create_tween().set_parallel()
	for b in parts:
		b.collision_layer = 0
		b.freeze = true
		sink.tween_property(b, "position:y", b.position.y - 0.8, 1.0)
	sink.chain().tween_callback(queue_free)

# Knocked off balance: back a few steps, and whatever the zombie was about to do is off.
func stagger(way: Vector3, power: float) -> void:
	if volts and volts.pushed(way):
		return
	if clinging or rising > 0 or parts or health <= 0 or frozen > 0 or pinned > 0 or Brink.takes(self, way, power):
		return
	way.y = 0
	if kind != "brute" or power >= 12:
		strike = 9.0
		attack = maxf(attack, 0.9)
	if casting >= 0:
		stop_casting()
	if gear:
		gear.spoil()
	if boss or kind == "brute" and power < 12:
		jolt += Vector3(0.25, randf_range(-0.2, 0.2), 0)
		return
	if rouse: # the zombie goes down again
		launch(way, power * 0.5)
		return
	push = way.normalized() * power / size
	reeling = 0.55
	jolt = (jolt + Vector3(0.5, randf_range(-0.6, 0.6), randf_range(-0.3, 0.3))).limit_length(0.9)

func is_ahead(from: Vector3, way: Vector3) -> bool:
	return (position - from).normalized().dot(way) > 0.2

func nail(dir: Vector3, fuse: float, power: int) -> void:
	if clinging or goes_down:
		return
	slow = 2.5
	dir.y = 0
	push = dir.normalized()
	if health > 0 and rising <= 0 and not parts and not boss and arena.ray(position + Vector3.UP * 0.9, position + Vector3.UP * 0.9 + push * 3, Arena.WORLD):
		pinned = 2.0
	if fuse:
		create_tween().tween_callback(func() -> void: arena.blast(position + Vector3.UP, fuse, power)).set_delay(1.0)

# A frozen zombie can be sent across the floor like a curling stone. Any zombie in the way freezes and bursts, and at a wall the sliding zombie bursts too.
func slide(way: Vector3) -> void:
	sliding = (way * Vector3(1, 0, 1)).normalized() * SLIDES
	frozen = SLIDES_FOR
	met = [self]
	collision_mask = Arena.SOLID # over the edge, if there's nothing in the way
	arena.play("ice_slide", position)

func glide(delta: float) -> void:
	frozen -= delta
	rotation.y += delta * 5
	velocity = Vector3(sliding.x, velocity.y - 18 * delta, sliding.z)
	move_and_slide()
	var ice = arena.burst(position + Vector3.UP * 0.05, Color("c8f4ff"), 3, 0.05)
	ice.direction = Vector3.UP - sliding * 0.05
	ice.spread = 40
	ice.fastest = 3.0
	ice.life = 0.5
	for e in arena.near(position, 1.45 * size):
		if e in met or e.rising > 0:
			continue
		met.append(e)
		arena.play("brittle", e.position, 1.08)
		if e.boss or e.slams:
			e.hurt(e.max_health / 10)
			e.stagger(sliding, 14)
			frozen = 0
			break
		e.chill(9.0, 0, maxi(shatter, 100))
		e.hurt(1)
	if frozen <= 0 or is_on_wall():
		sliding = Vector3.ZERO
		frozen = 1
		hurt(1)

func turn_blue() -> void:
	skin.emission = Color("2f9ae0")
	skin.emission_energy_multiplier = minf(cold, 1) * 0.5 # any more blue and the face can't be seen

func chill(amount: float, hit: int, power: int) -> void:
	if clinging:
		hurt(hit)
		return
	if frozen > 0 or health <= 0:
		return
	cold += amount * (0.15 if boss else 1.0) # before the zombie is hurt, or the hit would make the zombie flash red
	hurt(hit)
	if health <= 0:
		return
	shatter = power
	slow = 1.0
	if reddens:
		reddens.kill()
	turn_blue()
	if arena.coop and not arena.quiet and int(cold * 5) != int((cold - amount) * 5): # now and then is enough
		arena.coop.net.tell("chilled", [tag, minf(cold, 0.99)])
	if cold >= 1 and rising <= 0 and not parts:
		frozen = FREEZE_TIME
		arena.play("freeze", position)
		if upset: # stiff as a board, with nothing to hold the zombie
			var goes: Vector3 = upset.out if upset is Brink else upset.way
			limp()
			shove(goes * 2)
