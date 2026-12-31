extends Node3D
# How a run begins (issue 51; the user's scene). The player lies in the grave. The letters of the title fall, and then a helicopter comes flying between the buildings, roars over the grave and lets a
# rope down. The player grabs the rope, is pulled out past the zombies at the edge, and hangs under the helicopter around a skyscraper and up the tower. Over
# the roof the player lets go. The helicopter turns the open door to the player, a soldier tosses the starting pistol, the player catches and inspects
# the pistol, the soldier salutes, and the helicopter weaves away between the buildings while the first floor begins.
# The way is a few smooth curves (`plans`), worked out from the city and flown by pilot.gd, so with friends every machine flies the same way and only has to know
# when the scene began. The scene is a node that frees everything the scene needed: nothing is left once the helicopter is out of sight.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Copter := preload("res://game/copter.gd")
const Pilot := preload("res://game/pilot.gd")
const City := preload("res://game/city.gd")
const Guns := preload("res://game/guns.gd")
const Clinger := preload("res://game/clinger.gd")
const Hemp := preload("res://game/hemp.gd")

# Seconds of the scene. Below 0 the letters of the title and the long ropes fall, before the helicopter comes
const LETTERS := 3.2
const OVER := 7.0 # the helicopter is nearly over the grave
const STOPS := 8.3 # and stands there
const DROPS := 8.3 # the rope comes down
const GRABS := 9.4 # the first player has the rope
const LIFTS := 9.9 # and the rope pulls
const ROOF := 25.8 # the helicopter stands still over the roof
const OFF := 28.2 # a player who still hangs there lets go
const NOWHERE := -99.0 # there is no scene
const LOOKS_AFTER := 15.6 # until then friends look after each other on the ropes
const SIDE := 31.6 # the helicopter shows the open door
const THROWS := 31.5 # the soldier begins to toss the first pistol
const LEAVES_HAND := 0.45 # and that long after, the pistol flies
const FLIES := 0.62
const NEXT := 0.5 # and the next player's pistol so much later
const SALUTES := 33.5
const LEAVES := 34.6 # the helicopter goes, and the first floor begins
const GONE := 47.4
const WHOOSHES := [1.2, 3.0, 4.8, 37.0, 38.8]

const ROPE := 11.0 # metres from the helicopter to the first player's hands
const TAKEN_IN := 8.5 # and over the roof
const TAIL := Hemp.LONG * 8 # that hang down under each player. Whole pieces, so two pieces meet in the upper hand
const HOOKS := [[Vector3.ZERO], [Vector3(0, 0, 0.95), Vector3(0, 0, -0.95)], [Vector3(0.6, 0, 1.6), Vector3(-0.75, 0, 0), Vector3(0.6, 0, -1.6)], [Vector3(0, 0, 1.75), Vector3(-1.15, 0, 0), Vector3(0, 0, -1.75), Vector3(1.15, 0, 0)]] # where the ropes of one to four players hang, from the middle of the belly: in the order in which the players land (`lands_at`), or the players swing through each other over the roof
const LOWER := [0.0, 0.75, 0.35, 1.1] # metres that the players hang under each other, so everybody sees the others' faces
const STOOD := 1.45 # the ropes are so much shorter for friends, who stand up in the graves (lobby.gd)
const RUSH := 0.35 # seconds the ropes wait for the slowest of several players,
const LATE := 0.6 # and how much later the slowest player is pulled out
const SWAY := 0.42 # share of the helicopter's turns that the rope feels, or the player would fly into the buildings
const HANGS := [Vector3(0.04, -0.27, 0.33), Vector3(0.12, 0.1, 0.38)] # the player's eyes, seen from the upper hand on the rope: with long arms as the rope pulls, and then with the rope at the chest, or the player's own arms would hide the city
const HIPS := Vector3(0, -0.68, 0.17)
const BOWS := [[1.05, 0.13], [1.9, 0.1], [3.1, 0.09]] # the rope swings in one, two and three bows between helicopter and hand: how often a second, and how soon each bow calms down
const BENDS := 0.025 # metres that the wind bends the rope for each metre a second,
const LAGS := 0.03 # and how far the middle of the rope stays behind when the helicopter speeds up or turns, for each metre a second a second
const SLANT := 0.72 # how far a fist tips along the forearm, at most: then the rope runs slantwise through the palm
const FLAT := Vector3(1, 0, 1)
const FEET := 1.7 # metres over the roof that the player's boots hang
const EDGE := 1.8 # from where the player lands to the edge of the roof
const BESIDE := EDGE + Arena.PARAPET_W + 1.95 # and to the middle of the helicopter, or the skids go through the parapet
const DOOR := 1.35 # how high over the roof the floor of the cabin is: the soldier stands a little over the player
const WIDE := 6.2 # the helicopter with the rotor, from the middle
const RING := Vector2(38, 38) # how far from the middle of the tower the helicopter circles the tower: halfway to the towers next door
const CELL := 18.0
const HOLDS := 0.45 # seconds the key is held to skip the scene
const NEARBY := 95.0 # metres from the grave: any further and nobody sees the grave any more
# The pistol while the player turns the pistol over: [seconds, where the eyes see the pistol, how the pistol is turned]
const TURNS := [[0.0, Vector3(-0.1, 0.0, -0.5), Vector3(0.5, 0.9, 1.2)], [0.22, Vector3(0.02, -0.14, -0.42), Vector3(0.3, 0.5, 0.5)], [0.5, Vector3(0.0, -0.075, -0.36), Vector3(0.12, 1.2, 0.12)], [0.95, Vector3(0.01, -0.07, -0.35), Vector3(0.2, 1.35, 0.2)],
	[1.35, Vector3(0.09, -0.08, -0.36), Vector3(0.3, -0.95, -0.35)], [1.75, Vector3(0.08, -0.075, -0.36), Vector3(0.22, -1.1, -0.5)], [2.1, Vector3(0.12, -0.13, -0.38), Vector3(0.35, 0.25, 0.25)], [2.5, Vector3(0.2, -0.17, -0.42), Vector3.ZERO]]
const RACKS := 2.0

static var off := false # the tests switch the helicopter off. A player is always fetched, also after a death (the user)

var arena: Node3D
var me: CharacterBody3D
var t := 0.0
var stage := "" # of the player at this machine. "": not in the scene. "lies": in the grave. "hangs": on the rope. "waits": on the roof, without a gun. "looks": at the pistol. "over"
var pilot := Pilot.new()
var ways: Array[PackedVector3Array] = [] # the four parts of the way: to the grave, up to the roof, to the edge, and away
var turns := 1.0 # 1: clockwise around the tower, so the soldier's door is on the side of the tower. -1: the other way
var aloft := 0.0 # seconds in the air, which never jump
var aim := Vector3.ZERO # where the searchlight points
var near := {} # the buildings close to each cell, while the way is worked out
var spot := Vector3.ZERO # where the player lands
var out := Vector3.BACK # from there to the edge of the roof
var middle := Vector3.ZERO # of the tower, on the street
var look: Copter
var lean := Vector3.ZERO
var speed := Vector3.ZERO
var was := Transform3D() # the helicopter a step ago
var now := Transform3D()
var swing := Vector2.ZERO # how far the rope hangs out to the side, x and z
var swings := Vector2.ZERO
var swing_was := Vector2.ZERO
var ropes: Array[Hemp] = [] # one for each player
var bows: Array[Array] = [] # and how far each rope is out of the straight line in each of the BOWS: [x and z, the same a step ago, how fast]
var rests: Array[Vector3] = [] # where each rope ends in the grave of that player. Empty without the lobby
var grabbed := {} # who has taken the rope, and when
var slowest := -1 # who gets a zombie on the leg (clinger.gd)
var clinger: Clinger
var order: Array = [] # who hangs on the rope, from the top
var grabs: Array[float] = [] # and when each player has the rope
var lies := Transform3D() # the player's eyes in the grave
var eyes := Vector3.ZERO
var hands_in := [0.0, 0.0] # how far each hand has come up to the rope, right and left
var idle := 9.0 # seconds since the player moved the mouse
var held := 0.0 # and how long the player has held the key that skips the scene
var pressed := true # the key was down before the scene began
var tossed := {} # who: the pistol on the way to that player
var caught := 9.0 # seconds since the player has the pistol
var dust := 0.0
var legs := [Vector3.ZERO, Vector3.ZERO]
var hint: Control
var said := {} # sounds that have been played

func _init(from: Node3D) -> void:
	arena = from
	me = from.player
	name = "arrival"
	process_priority = -2 # before the player, who hangs on the helicopter
	process_physics_priority = -2

func _ready() -> void:
	middle = arena.city.middle * Vector3(1, 0, 1) + Vector3.UP * City.STREET
	finds_spot()
	plans()
	look = Copter.new()
	add_child(look)
	Guns.model("pistol", 0, false).free() # made once now, or the toss makes a frame late
	hint = Control.new()
	hint.set_anchors_preset(Control.PRESET_FULL_RECT)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.draw.connect(paint)
	arena.hud.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	steer(0.0)
	was = now

func _exit_tree() -> void:
	Arena.rid(hint)
	if arena.arrival == self:
		arena.arrival = null

# --- Who is in the scene ---

# The player leaves the menu. False if the scene is too far on already: then the player just appears on the roof (a friend who comes late).
# menu: the camera through which the player has seen the menu. The player goes on seeing exactly the same (the user, 2026-12-30: "the camera should not move").
func joins(menu: Camera3D = null) -> bool:
	if stage: # back from the menu
		if carries() and eyes.distance_to(grave_at()) < NEARBY:
			arena.hud.grave.sets_stage()
		return true
	if t > DROPS:
		return false
	arena.hud.lie_down() # without the menu there's no grave yet
	stage = "lies"
	var grave: Node3D = arena.hud.grave
	grave.sets_stage()
	lies = menu.global_transform if menu else grave.global_transform * (Transform3D(Basis.from_euler(Vector3(grave.UP, 0, 0)), grave.EYE) if not grave.lobby else grave.lobby.body.eyes()) # friends stand already
	me.weapon().away = true
	me.loadout.equip(me.slot)
	me.rotation.y = lies.basis.get_euler().y
	me.camera.rotation = lies.basis.get_euler() * Vector3(1, 0, 1)
	me.camera.position = Vector3.ZERO
	me.camera.current = true
	me.camera.fov = menu.fov if menu else grave.FOV
	me.fall.lids = float(menu != null) # from a roof into the grave the player blinks
	for spring in [me.neck, me.carry]: # no nod either
		spring.at = Vector3.ZERO
		spring.speed = Vector3.ZERO
	eyes = lies.origin
	me.position = eyes - Vector3.UP * me.EYES
	Armory.fists(me)
	Arena.show_in_the_dark(me.camera)
	return true

# Whether the scene moves the player at this machine.
func carries() -> bool:
	return stage in ["lies", "hangs"]

# How far the mouse turns the view, 0-1: not before the letters are down.
func lets_look() -> float:
	return smoothstep(-0.5, 0.0, t)

func hides_display() -> bool:
	return stage in ["lies", "hangs", "waits"]

# Whether the first floor still has to wait.
func holds() -> bool:
	return t < LEAVES and (stage not in ["", "over"] or arena.coop and arena.coop.mates.values().any(rides))

func alone() -> bool:
	return not arena.coop or arena.coop.mates.is_empty()

# Whether that friend hangs on the rope or lies in the grave, and doesn't stand on the roof yet. On the way up the friend passes the height of the roof as well.
func rides(mate: Node3D) -> bool:
	if mate.away or not mate.track:
		return false
	var off: Vector3 = mate.track[-1][1] - spot
	return absf(off.y) > 0.6 or t > LIFTS and t < ROOF - 1 and Vector2(off.x, off.z).length() > 16

# The player is on another floor all of a sudden (settle_in in arena.gd).
func ends() -> void:
	if carries():
		frees_hands()
		me.fall.lids = 1.0
	if stage not in ["", "over"]:
		arms()
	stage = "over"
	queue_free()
	arena.arrival = null

# Straight to the roof, with the pistol.
func skip() -> void:
	if stage in ["", "over"]:
		return
	if carries():
		frees_hands()
		me.position = lands_at(mine()) + Vector3.UP * 0.05
		me.velocity = Vector3.ZERO
		me.rotation.y = atan2(-out.x, -out.z)
		me.camera.rotation = Vector3(0.1, 0, 0)
		me.fall.lids = 0.0
	arms()
	me.drawn = 0.0
	caught = 9.0
	stage = "over"
	if alone(): # and the player still sees the helicopter leave
		t = maxf(t, LEAVES)
		steer(0.0)
		was = now
		arena.timer = minf(arena.timer, 1.5)

# --- The way ---

# In front of the tower lies the player's own block, wide open. Between any two blocks there is a street of 14 metres or more, and 37 around the tower (city.gd), so
# the helicopter can circle the tower without a tight turn: down on one side, over the grave, and up on the other side.
func plans() -> void:
	sorts_city()
	turns = -1.0 if out.x > 0.5 else 1.0 # the edge should come after more than half a circle, or the climb is too steep
	ways.assign([best(comes), best(climbs), Pilot.curve([hover(), beside() + Vector3.UP * 7.5 + out * 1.2, beside() + Vector3.UP * 2.5 + out * 0.4, beside()], 3.0), best(goes)])
	pilot.fly([[0.0, STOPS, ways[0], 34.0, 0.0], [LIFTS, ROOF - 0.2, ways[1], 0.0, 0.0], [OFF + 0.2, SIDE, ways[2], 0.0, 0.0], [LEAVES, GONE, ways[3], 0.0, Pilot.FASTEST]], [[ROOF - 0.9, LEAVES + 0.7, atan2(-out.cross(Vector3.UP).x, -out.cross(Vector3.UP).z)]], GONE) # the soldier's door is on the right. The other way round the soldier showed the player the back
	near.clear()

# The way with the most room, out of fifteen: lower or higher, nearer or further from the tower.
func best(way: Callable) -> PackedVector3Array:
	var most := -INF
	var found := PackedVector3Array()
	for higher: float in [0.0, 10.0, -10.0, 20.0, 34.0]:
		for wider: float in [0.0, 5.0, -5.0]:
			var one := Pilot.curve(way.call(higher, wider))
			var room := minf(clear(one, way == climbs), 6.0) - absf(higher) * 0.03 - absf(wider) * 0.05
			if room > most:
				most = room
				found = one
	return found

func over_grave() -> Vector3:
	return middle + Vector3(0, 0.95 + ROPE - Copter.HOOK.y, -City.GRAVE - 0.2) + between_graves()

# So high that a player on the rope can let go.
func hover() -> Vector3:
	return spot + Vector3.UP * (FEET + me.EYES - HANGS[1].y + TAKEN_IN - Copter.HOOK.y) + out * HANGS[1].z + out.cross(Vector3.UP) * -HANGS[1].x

# Right outside the parapet, with the soldier's door to the player.
func beside() -> Vector3:
	return spot + out * BESIDE + Vector3.UP * (DOOR - Copter.SILL)

# A place on the circle around the tower. angle: in degrees from the side where the grave is, the way the helicopter goes round.
func round_tower(angle: float, high: float, wider: float) -> Vector3:
	var a := deg_to_rad(angle)
	return middle + Vector3(sin(a) * turns * (RING.x + wider), high, -cos(a) * (RING.y + wider))

# Out from behind the tower, down past the tower's lit windows before the player's eyes, and with the nose high to a stop over the grave.
func comes(higher: float, wider: float) -> Array:
	var x := -turns * (RING.x + wider)
	var over := over_grave()
	return [middle + Vector3(x, 112 + higher * 0.6, 44), middle + Vector3(x, 101 + higher * 0.6, 12), middle + Vector3(x, 78 + higher * 0.5, -24), middle + Vector3(x * 0.8, 50 + higher * 0.3, -58),
		over + Vector3(-turns * 15, 14, 9), over + Vector3(-turns * 4, 2.5, 1.5), over]

# On around the tower, higher and higher, and along the edge of the roof to where the player lands.
func climbs(higher: float, wider: float) -> Array:
	var over := over_grave()
	var ends := hover()
	var last := rad_to_deg(atan2(out.x * turns, -out.z)) # where the edge is on the circle
	last += 360.0 if last < 170 else 0.0
	var way: Array = [over, over + Vector3(turns * 0.5, 6, 0.5), over + Vector3(turns * 10, 13, 4), middle + Vector3(turns * 30, 32 + higher * 0.4, -70)]
	var from := 55.0
	var many := maxi(roundi((last - 40 - from) / 28), 2)
	for k in many + 1:
		var u := k / float(many)
		way.append(round_tower(lerpf(from, last - 40, u), lerpf(46, ends.y - middle.y + 1, u) + higher * sin(PI * u), wider))
	var along_edge := out.cross(Vector3.UP) * turns # which way the helicopter comes along the edge
	return way + [ends + out * 12 - along_edge * 17 + Vector3.UP * 4, ends + out * 4 - along_edge * 6 + Vector3.UP * 2.6, ends + Vector3.UP * 0.6, ends]

# Off the wall to the side, along the edge, and between the towers into the distance.
func goes(higher: float, wider: float) -> Array:
	var side := beside()
	var nose := out.cross(Vector3.UP)
	var far := (side - middle).dot(out)
	var street := func(away: float, across: float, up: float) -> Vector3: return Vector3(middle.x, side.y, middle.z) + out * away + nose * across + Vector3.UP * up
	return [side, side + Vector3.UP * 1.6 + out * 0.8, side + Vector3.UP * 4 + out * 5 + nose * 6, side + Vector3.UP * 7 + out * 15 + nose * 20, street.call(maxf(far + 30, 56), 35, 6 + higher * 0.5), street.call(98, 38 + wider, 1 + higher),
		street.call(160, 45 - wider, 4 + higher), street.call(225, 33 + wider, 14 + higher), street.call(300, 38, 26 + higher)]

# How much room the helicopter has on that way, and the players under the helicopter, at the narrowest place. Less than 0 in a wall.
func clear(way: PackedVector3Array, hangs := false) -> float:
	var least := 12.0
	for i in range(0, way.size(), 3):
		var at := way[i]
		for b: Array in near.get(Vector2i(floori(at.x / CELL), floori(at.z / CELL)), []):
			var half: Vector3 = b[0] / 2
			var off: Vector3 = (at - b[1]).rotated(Vector3.UP, -b[2]).abs() - half
			var far := Vector2(maxf(off.x, 0), maxf(off.z, 0)).length()
			if off.y < 3.5:
				least = minf(least, far - WIDE)
			if hangs and off.y < 18: # with some friends further down on the rope
				least = minf(least, far - 5.5)
	return least

# Which boxes of the city are close to each cell, high enough to be in the way.
func sorts_city() -> void:
	near.clear()
	for b: Array in arena.city.list:
		var at: Vector3 = b[1]
		if (Vector2(at.x, at.z) - Vector2(middle.x, middle.z)).length() > 370 or at.y + b[0].y / 2 < City.STREET + 40:
			continue
		var reach: float = maxf(b[0].x, b[0].z) / 2 * (1.0 if b[2] == 0 else 1.2) + 20
		for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
			for z in range(floori((at.z - reach) / CELL), floori((at.z + reach) / CELL) + 1):
				near.get_or_add(Vector2i(x, z), []).append(b)

# A place to land right behind the edge, with room around the place and nothing but air behind the edge.
func finds_spot() -> void:
	var map: Dictionary = arena.map
	var ground: float = arena.floor_y(1)
	var from: Vector3 = me.position if not arena.coop else Vector3(arena.COLS, 0, arena.ROWS) * arena.CELL / 2 # friends begin beside each other, and must come down at the same place
	spot = from
	var best := -INF
	for at: Vector2i in map:
		if map[at] != ".":
			continue
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var aside := Vector2i(d.y, d.x)
			if range(1, 6).any(func(k: int) -> bool: return range(-2, 3).any(func(j: int) -> bool: return map.get(at + d * k + aside * j, " ") != " ")):
				continue
			if [at - d, at - d * 2, at - d + aside, at - d - aside, at + aside, at - aside].any(func(c: Vector2i) -> bool: return map.get(c, " ") != "."):
				continue
			var good := 0.0
			for x in range(-3, 4):
				for y in range(-3, 4):
					good += float(map.get(at - d + Vector2i(x, y), " ") == ".") * 0.2
			var away := Vector3(d.x, 0, d.y)
			var lands: Vector3 = arena.cell_center(at.x, at.y) * Vector3(1, 0, 1) + away * (Arena.CELL / 2 - EDGE) + Vector3.UP * ground
			if range(-6, 7).any(func(j: int) -> bool: return range(1, 4).any(func(k: int) -> bool: return map.get(at + d * k + aside * j, " ") != " ")): # the tail is nine metres long
				good -= 30
			if d == Vector2i.UP: # a whole circle around the tower, and that is fast
				good -= 3
			if absf(arena.builder.post_by(lands + away * (EDGE + 0.3) + Vector3.UP, away)) < 2.5: # a lamp post would stand before the open door
				good -= 4
			good -= (lands - from).length() * 0.02
			if good > best:
				best = good
				spot = lands
				out = away

# --- Every step ---

func _physics_process(delta: float) -> void:
	t += delta
	caught += delta
	if t > GONE:
		queue_free()
		return
	steer(delta)
	sounds()
	if t >= DROPS and order.is_empty():
		lines_up()
	hang(delta)
	winds(delta)
	toss()
	if order.size() > 1:
		if ["use", "shoot"].any(func(key: String) -> bool: return Input.is_action_just_pressed(key)):
			grabs_rope()
		if t > LIFTS and slowest < 0 and (not arena.coop or arena.coop.leads()):
			picks_slowest()
	match stage:
		"hangs":
			if t > ROOF - 0.4 and (t > OFF or ["use", "jump", "dodge", "shoot"].any(func(key: String) -> bool: return Input.is_action_just_pressed(key))):
				lets_go()
		"waits":
			turns_eyes(delta)
			reaches()
		"looks":
			if caught > TURNS[-1][0]:
				stage = "over"
	if t > LEAVES and stage == "waits": # nobody goes without a pistol
		arms()
		stage = "over"
	holds_key(delta)

func once(what: String, when: float) -> bool:
	if t < when or said.has(what):
		return false
	said[what] = true
	return t < when + 0.5 # not after a skip

func holds_key(delta: float) -> void:
	var is_down := Input.is_action_pressed("jump") and stage not in ["", "over"]
	pressed = pressed and is_down
	held = held + delta if is_down and not pressed else 0.0
	if held > HOLDS:
		skip()

# Where the helicopter is, how the helicopter leans, and where the searchlight points.
func steer(delta: float) -> void:
	was = now
	aloft += delta
	speed = pilot.speed(t)
	lean = pilot.push(t)
	var flat := Vector2(speed.x, speed.z).length()
	now = pilot.stands(t, aloft, lerpf(1.0, 0.35, smoothstep(OFF, SIDE, t) * (1 - smoothstep(LEAVES, LEAVES + 1, t))) * smoothstep(16, 4, flat))
	if delta <= 0:
		was = now
	look.turn_blades(delta)
	look.visible = t > 0
	transform = now
	var at := now.origin
	var ahead := -now.basis.z * FLAT
	var to: Vector3 = at + ahead * 30 + Vector3.DOWN * 34 + ahead.cross(Vector3.UP) * 11 * sin(t * 0.8) # over the streets, slowly from side to side
	if t > OVER - 3.4 and t < LIFTS + 1.5:
		to = grave_at()
	elif t > ROOF - 3.0 and t < OFF + 2.0:
		to = spot
	elif t > LIFTS and t < ROOF: # along the walls of the tower
		to = at + ahead * 34 + Vector3.DOWN * 16 + (middle - at) * FLAT * 0.3
	aim = aim.lerp(to, 1 - exp(-delta * 3.2)) if delta > 0 and aim else to # a place in the city: measured from the helicopter the light fell behind, and pointed past the grave
	var ray: Vector3 = (aim - look.beam.global_position).normalized()
	look.beam.look_at(look.beam.global_position + ray, Vector3.UP if absf(ray.y) < 0.98 else Vector3.BACK)
	look.shines = move_toward(look.shines, float(t < OFF + 1.4 or t > LEAVES + 1.2), delta * 1.6)
	pose_soldier()

func grave_at() -> Vector3:
	return middle + Vector3(0, 0.5, -City.GRAVE)

func pose_soldier() -> void:
	var throws := -1.0
	for i in order.size():
		var since := t - THROWS - i * NEXT
		if since > 0 and since < 0.95 and (tossed.has(order[i]) or needs(i)):
			throws = since / 0.95
	look.pose(t, throws, smoothstep(SALUTES, SALUTES + 0.3, t) * (1 - smoothstep(LEAVES + 1.6, LEAVES + 2.0, t)), me.camera.global_position)

# --- The rope ---

# Each player has a rope, in the order the room gave everybody a number.
func lines_up() -> void:
	order = [0]
	if arena.coop:
		order = [arena.coop.net.me] + arena.coop.mates.keys()
	var lobby := lobby_of()
	if lobby:
		order.append_array(lobby.pretends)
	order.sort()
	for i in order.size():
		ropes.append(new_rope())
		if lobby and lobby.plots.has(order[i]): # friends stand, and a player who sleeps is pulled off the bottom of the grave
			var one: Node3D = lobby.plots[order[i]]
			rests.append(one.global_transform * Vector3(0.05, 2.4 if one.body.up > 0.5 else 0.95, -0.35))
	if rests.size() != order.size():
		rests.clear()
	if order.size() > 1:
		clinger = Clinger.new(self)
		add_child(clinger)
	takes_turns()

func new_rope() -> Hemp:
	var rope := Hemp.new(ROPE + LOWER[-1] + TAIL)
	add_child(rope)
	bows.append(BOWS.map(func(_bow: Array) -> Array: return [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]))
	return rope

func lobby_of() -> Node3D:
	return arena.hud.grave.lobby if arena.hud.grave else null

# The middle of all friends' graves, seen from the player's own grave. The helicopter stands over that place.
func between_graves() -> Vector3:
	var lobby := lobby_of()
	var sum := Vector3.ZERO
	for one: Node3D in lobby.plots.values() if lobby else []:
		sum += (one.global_position - lobby.global_position) / lobby.plots.size()
	return sum

func takes_turns() -> void:
	grabs.clear()
	for i in order.size():
		grabs.append(GRABS + RUSH * float(order.size() > 1) + LATE * float(order[i] == slowest and order.size() > 1))

# Several players: who takes the rope last? Every machine tells when the player there has taken the rope, and the leader says who was the slowest.
func grabs_rope() -> void:
	if order.size() > 1 and stage == "lies" and t > DROPS + 0.6 and not grabbed.has(order[mine()]):
		grabbed[order[mine()]] = t
		arena.play("line_grip")
		if arena.coop:
			arena.coop.net.tell("rope", [t])

func says_slowest(id: int) -> void:
	if slowest < 0 and id in order:
		slowest = id
		takes_turns()
		clinger.climbs_on(order.find(id))

func mine() -> int:
	return maxi(order.find(arena.coop.net.me if arena.coop else 0), 0)

func hang(delta: float) -> void:
	swing_was = swing
	if t > LIFTS and t < OFF + 1.5:
		var push := lean * SWAY + speed * 0.05
		swings += (-swing * 11.0 - Vector2(push.x, push.z) - swings * lerpf(1.1, 4.0, smoothstep(ROOF - 2.5, ROOF - 0.5, t)) * ROPE) / ROPE * delta
		swing = (swing + swings * delta).limit_length(0.62)
	else:
		swing *= exp(-delta * 3)
	bends(delta)
	if stage == "":
		return
	if carries() and order and stage == "lies" and t > grabs[mine()] + LIFTS - GRABS:
		stage = "hangs"

# The rope is never a straight line (the user, 2026-12-30: "not natural or immersive"): the wind bends the rope, the middle stays behind in every turn and swings back, the rotor shakes the upper
# half, and the jerk that pulls the player out runs along the rope.
func bends(delta: float) -> void:
	for i in ropes.size():
		var jerks: bool = t - delta <= grabs[i] + LIFTS - GRABS and t > grabs[i] + LIFTS - GRABS
		for n in BOWS.size():
			var bow: Array = bows[i][n]
			var fast: float = TAU * BOWS[n][0]
			var shakes := Vector2(sin(t * 5.3 + i * 2 + n) + sin(t * 8.9 + n * 3), cos(t * 4.7 + i + n * 2) + sin(t * 7.7 + n)) * 0.02
			var to: Vector2 = shakes - (Vector2(speed.x, speed.z) * BENDS + Vector2(lean.x, lean.z) * LAGS) * [1.0, -0.12, 0.06][n]
			if jerks:
				bow[2] += Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * [1.0, 1.6, 1.8][n]
			bow[1] = bow[0]
			bow[2] += ((to.limit_length(0.75) - bow[0]) * fast * fast - bow[2] * fast * 2 * BOWS[n][1]) * delta
			bow[0] += bow[2] * delta

# How far that rope is out of the straight line, that share of the way from the helicopter to the hand, or how fast that changes on the way (slopes).
func bowed(i: int, u: float, share: float, slopes := false) -> Vector3:
	var off := Vector2.ZERO
	for n in BOWS.size():
		var much: Vector2 = bows[i][n][1].lerp(bows[i][n][0], u)
		off += much * (sin(PI * (n + 1) * share) if not slopes else PI * (n + 1) * cos(PI * (n + 1) * share))
	return Vector3(off.x, 0, off.y)

# Which way that rope runs through the player's hands, down.
func through_hands(i: int, u: float) -> Vector3:
	return (hold(i, u) - hook(i, u) + bowed(i, u, 1.0, true)).normalized()

func hook(i: int, u: float) -> Vector3:
	return was.interpolate_with(now, u) * (Copter.HOOK + HOOKS[clampi(order.size() - 1, 0, 3)][mini(i, 3)])

func down(u: float) -> Vector3:
	var s := swing_was.lerp(swing, u)
	return Vector3(s.x, -sqrt(1 - s.length_squared()), s.y)

# Where on the rope that player's upper hand is.
func hold(i: int, u: float) -> Vector3:
	return hanging(i, u) if not rests else rests[i].lerp(hanging(i, u), pull(i))

# The same once the helicopter has pulled the player up. Before the roof all ropes get equally long, so everybody hangs right over the roof, and nobody in the roof.
func hanging(i: int, u: float) -> Vector3:
	var long: float = ROPE + (LOWER[mini(i, 3)] if order.size() > 1 else 0.0) - (STOOD if rests else 0.0)
	var at := hook(i, u) + down(u) * lerpf(long, TAKEN_IN, smoothstep(ROOF - 5, ROOF - 2.2, t))
	if order.size() > 1: # over the player's own place: two players who came down at the same place pushed each other 5 m apart
		var over := lands_at(i)
		at = at.lerp(Vector3(over.x, at.y, over.z), smoothstep(ROOF - 3, ROOF - 0.3, t))
	return at

# Where that player comes down: beside each other along the edge, and the fourth player behind the others.
func lands_at(i: int) -> Vector3:
	var along_edge := out.cross(Vector3.UP)
	match order.size():
		0, 1: return spot
		2: return spot + along_edge * (i * 1.9 - 0.95)
	return spot + along_edge * (i - 1) * 1.8 if i < 3 else spot - out * 1.8

# How far the rope has pulled that player out of the grave, 0-1.
func pull(i: int) -> float:
	var pulls := grabs[i] + LIFTS - GRABS
	return smoothstep(pulls - 0.1, pulls + 0.75, t)

func show_rope(i: int, u: float) -> void:
	var rope := ropes[i]
	var top := hook(i, u)
	var hand := hold(i, u)
	var taut := top.distance_to(hand)
	var long := (taut + TAIL) * minf(smoothstep(DROPS - 0.1, DROPS + 0.75, t), 1 - smoothstep(OFF + 0.4, OFF + 1.6, t))
	rope.visible = long > 0.2
	if not rope.visible:
		return
	var clock := t - (1 - u) / Engine.physics_ticks_per_second
	var runs := through_hands(i, u)
	var trails := (Vector3.DOWN - speed * FLAT * 0.055).normalized() # the end under the player's boots flies behind,
	var across := trails.cross(Vector3(0.6, 0.3, 0.7)).normalized()
	var wild := 0.12 + 0.24 * smoothstep(3, 20, speed.length()) # and flaps
	var ground := grave_at().y - 0.44
	var foot := top if not rests else rests[i]
	var points := PackedVector3Array()
	var last := hand
	var was_at := taut
	for far in Hemp.marks(long):
		var at := top.lerp(hand, far / taut) + bowed(i, u, far / taut)
		if far > taut:
			var under := far - taut
			var way := Vector3.DOWN if t < LIFTS else runs.lerp(trails, smoothstep(0.7, 1.9, under)) + (across * sin(clock * 9 - under * 4.2) + across.cross(trails) * sin(clock * 6.3 - under * 3.4)) * wild * smoothstep(0.7, 2.4, under)
			last += way.normalized() * (far - was_at)
			was_at = far
			at = last
		if at.y < ground and t < LIFTS + 2: # what's too long lies in coils in the grave
			var coil := ground - at.y
			at = Vector3(foot.x + sin(coil * 4.1) * 0.24 - 0.05, ground + coil * 0.03, foot.z + 0.25 + cos(coil * 4.1) * 0.24)
		points.append(at)
	rope.lies(points)

# --- The player on the rope ---

# The player's eyes, wherever the player looks: the player turns around the rope, and the rope stays before the player.
func sees_from(u: float) -> Vector3:
	var i := mine()
	var up := -down(u)
	var back := me.basis.z
	back = (back - up * back.dot(up)).normalized()
	if not order:
		return lies.origin
	var pulls: float = grabs[i] + LIFTS - GRABS
	var hangs := hanging(i, u) + Basis(up.cross(back), up, back) * HANGS[0].lerp(HANGS[1], smoothstep(pulls + 1.3, pulls + 2.7, t))
	return lies.origin.lerp(hangs, smoothstep(pulls - 0.1, pulls + 0.75, t))

# Sixty times a second, instead of everything else the player does.
func drive(delta: float) -> void:
	eyes = sees_from(1.0)
	me.velocity = Vector3.ZERO
	me.velocity_was = Vector3.ZERO
	me.position = eyes - Vector3.UP * me.EYES
	me.in_air = 0.0
	me.fall.lids = move_toward(me.fall.lids, 1.0, delta / 0.7)
	turns_eyes(delta)
	me.shake = move_toward(me.shake, 0, delta * 3.5)
	var much: float = (me.shake * me.shake * 0.07 + 0.0016 * smoothstep(20, 5, now.origin.distance_to(eyes))) * arena.hud.movement.value * me.Settings.now.shaking
	me.camera.h_offset = randf_range(-1, 1) * much
	me.camera.v_offset = randf_range(-1, 1) * much
	if stage == "hangs": # in the grave the view stays as in the menu
		me.camera.fov = lerpf(me.camera.fov, me.fov + 6 * smoothstep(10, 30, speed.length()), 1 - exp(-delta * 1.5))
		me.camera.rotation.z *= exp(-delta * 1.5)
	var starts: float = GRABS if order.size() < 2 else grabbed[order[mine()]] + 0.35 if grabbed.has(order[mine()]) else grabs[mine()] + 0.5 # the rope takes a sleeper along
	for i in 2:
		var before: float = hands_in[i]
		hands_in[i] = clampf((t - starts + 0.6 - i * 0.35) / 0.5, 0, 1)
		if before < 1 and hands_in[i] >= 1:
			arena.play("line_grip", null, 0.9 + i * 0.18)
			me.neck.speed.x += 0.5
	me.limbs.step(delta)
	me.shown = [me.position, me.head.position, me.head.rotation, me.gun.transform]
	me.shown_was = me.shown

# Before each frame.
func show_at(u: float, delta: float) -> void:
	var movement: float = arena.hud.movement.value
	me.carry.step(Vector3.ZERO, minf(delta, 0.05))
	me.neck.step(Vector3.ZERO, minf(delta, 0.05))
	var from := sees_from(u)
	var s := swing_was.lerp(swing, u)
	var side := me.basis.inverse() * Vector3(s.x, 0, s.y)
	me.head.position = me.basis.inverse() * (from - me.position)
	me.head.rotation = (Vector3(side.z * 0.12, 0, side.x * 0.35) * float(stage == "hangs") + me.carry.at + me.neck.at) * movement
	var up := -through_hands(mine(), u) if order else Vector3.UP
	var eye: Transform3D = me.camera.global_transform
	for i in 2:
		var hand: Node3D = me.grabbing[i]
		var side_way := 1.0 - i * 2
		var gripping := eye.affine_inverse() * grips(side_way, hold(mine(), u) + up * (0.02 - 0.17 * i), up)
		var rest := Transform3D(Basis.from_euler(Vector3(0.6, side_way * 0.3, 0)), Vector3(side_way * 0.26, -0.75, -0.3))
		hand.transform = rest.interpolate_with(gripping, smoothstep(0, 1, hands_in[i]))
	me.limbs.show_at(from - Vector3.UP * me.EYES, u)

# A fist on the rope, as a real hand holds a rope: the fist goes round the rope to the side that the forearm comes from, and tips along the forearm, so the rope runs slantwise through the palm and
# the wrist hardly bends (the user, 2026-12-30: "perfectly up and down, looks unnatural"). side: 1 for the right hand. up: which way the rope runs.
func grips(side: float, at: Vector3, up: Vector3) -> Transform3D:
	var fist: Node3D = me.grabbing[int(side < 0)].get_child(0)
	var back := me.basis.z # out of the wrist, along the arm
	var turn := Basis()
	for again in 3:
		var flat := (back - up * back.dot(up)).normalized()
		var tips := clampf(asin(clampf(-back.dot(up), -1, 1)), -0.2, SLANT)
		var y := up * cos(tips) + flat * sin(tips)
		var z := flat * cos(tips) - up * sin(tips)
		turn = Basis(y.cross(z), y, z)
		var wrist: Vector3 = at + turn * fist.get_meta("wrist")
		back = wrist.direction_to(me.limbs.fold(side, wrist, z)[1])
	return Transform3D(turn, at)

# Where the player's hips and boots hang (limbs.gd).
func hips() -> Vector3:
	return me.camera.global_position + Basis(Vector3.UP, me.limbs.facing) * HIPS

func dangle(feet: Array[Dictionary], delta: float) -> void:
	for n: Node3D in [me.limbs.hips] + me.limbs.legs[0] + me.limbs.legs[1]:
		n.visible = stage == "hangs"
	me.limbs.facing_was = me.limbs.facing
	me.limbs.facing = lerp_angle(me.limbs.facing, me.rotation.y, 1 - exp(-delta * 6))
	var turn := Basis(Vector3.UP, me.limbs.facing)
	var push := -(lean * 0.012 + speed * 0.007).limit_length(0.34)
	for i in 2:
		var f := feet[i]
		var one := 1.0 - i * 2
		legs[i] = legs[i].lerp(push + Vector3(sin(t * 1.9 + i * 2.1), 0, cos(t * 1.6 + i * 1.7)) * 0.05, 1 - exp(-delta * (5 - i)))
		f.was = f.at
		f.at = eyes + turn * (HIPS + Vector3(one * 0.1, -0.82 + 0.04 * i, -0.1 + 0.16 * i)) + legs[i]
		if (f.was - f.at).length() > 3:
			f.was = f.at
		f.down = false
		f.t = 1.0
		f.from = f.at - me.position
		f.tip = -0.6 + sin(t * 2.3 + i) * 0.1
		f.yaw = me.limbs.facing - one * 0.12

# On the rope and on the roof the player's eyes go where there's most to see, as long as the player doesn't move the mouse. The mouse always wins, and in the grave only the
# mouse moves the view. Before the roof and on the roof the eyes have one direction, out over the edge, where the helicopter will stand: when the eyes followed the helicopter,
# which hung right over the player's head, the player turned by 392 degrees (the user: "a real player would turn left if that meant less degrees").
func turns_eyes(delta: float) -> void:
	idle = idle + delta if me.turned.length() < 0.002 else 0.0
	if carries():
		me.turned = Vector2.ZERO
	if stage == "lies":
		return
	var to: Vector3
	var fast := 1.3
	if stage == "waits":
		to = beside() * FLAT + Vector3.UP * (now * Vector3(1.2, 0.4, 0)).y
		fast = 3.0
	elif order.size() > 1 and t > LIFTS + 1.6 and t < LOOKS_AFTER: # after the friends, and after the zombie on the leg: the player's own leg or a friend's
		to = clinger.ankle(1.0) + Vector3.UP * (0.4 if slowest == order[mine()] else 1.1) if slowest >= 0 else hold((mine() + 1) % order.size(), 1.0) + Vector3.DOWN * 0.6
		fast = 2.6
	elif t < LIFTS + 2.6:
		to = eyes + Vector3(0, 1.0, 9)
	elif t < ROOF - 5.0: # past the walls, with the street far below
		to = eyes + (speed * Vector3(1, 0, 1)).normalized() * 20 + Vector3.DOWN * 6
	else:
		to = spot + out * 6 + Vector3.UP * 1.5
	if idle < 1.2:
		return
	var off: Vector3 = to - me.camera.global_position
	var much := 1 - exp(-delta * fast * smoothstep(1.2, 2.0, idle))
	me.rotation.y = lerp_angle(me.rotation.y, atan2(-off.x, -off.z), much)
	me.camera.rotation.x = lerpf(me.camera.rotation.x, clampf(atan2(off.y, Vector2(off.x, off.z).length()), -0.9 if t > LOOKS_AFTER or stage != "hangs" else -1.25, 0.9), much)

func frees_hands() -> void:
	Arena.rid_all(me.grabbing)

func lets_go() -> void:
	frees_hands()
	stage = "waits"
	pressed = true # a key that is still down doesn't skip the pistol
	idle = 9.0
	var here := lands_at(mine())
	var free := 0.9 if order.size() < 2 else 0.5
	me.position = Vector3(clampf(me.position.x, here.x - free, here.x + free), me.position.y, clampf(me.position.z, here.z - free, here.z + free))
	me.velocity = Vector3.DOWN * 0.5
	me.head.position = Vector3(0, me.EYES, 0)
	me.head.rotation = Vector3.ZERO
	me.shown = [me.position, me.head.position, me.head.rotation, me.gun.transform]
	me.shown_was = me.shown
	for n: Node3D in [me.limbs.hips] + me.limbs.legs[0] + me.limbs.legs[1]:
		n.visible = true
	arena.play("line_free")
	if alone(): # nobody else hangs there, so the helicopter needn't wait
		t = maxf(t, OFF)

# --- Friends (after coop.gd has put each friend where the friend was a moment ago) ---

# At this speed even a tenth of a second is some metres, so every friend is moved to the friend's place on the rope. In the grave nobody sees anybody.
func places(mates: Dictionary) -> void:
	for id: int in mates:
		var mate: Node3D = mates[id]
		var i := order.find(id)
		if not mate.visible or not rides(mate) or t > OFF + 0.5:
			continue
		if i < 0 or t < grabs[i] + LIFTS - GRABS:
			mate.hide()
			continue
		var hand: Node3D = mate.loose.get(mate.LOOSE.find("fist right"))
		if not hand or not hand.visible:
			continue
		var by := hold(i, Engine.get_physics_interpolation_fraction()) - hand.global_position
		if by.length() > 90: # with a line that stops for a second the friend is 35 m behind, and hung there alone in the air
			continue
		mate.global_position += by
		for part: Node3D in mate.parts + mate.guns + mate.loose.values():
			if part.is_inside_tree() and not mate.is_ancestor_of(part) or part.top_level or part.get_parent() == mate.body:
				part.global_position += by

# What friends do on the ropes. The values come from the friends' computers.
func hear(from: int, what: String, v: Array) -> void:
	if not clinger or from not in order:
		return
	match what:
		"rope":
			if arena.coop.fits(v, [TYPE_FLOAT]):
				grabbed[from] = clampf(v[0], DROPS, GONE)
		"leg":
			if arena.coop.fits(v, [TYPE_INT]) and from == arena.coop.net.runs_room():
				says_slowest(v[0])
		"bone":
			if arena.coop.fits(v, [TYPE_BOOL]):
				clinger.friend_throws(from, v[0])

# A player who has said nothing yet was slower than everybody else.
func picks_slowest() -> void:
	var lobby := lobby_of()
	for id: int in lobby.pretends if lobby else []:
		grabbed[id] = DROPS + 0.8 + 0.25 * (id % 3)
	var last: int = order[0]
	for id: int in order:
		if grabbed.get(id, GONE) >= grabbed.get(last, GONE):
			last = id
	if arena.coop:
		arena.coop.net.tell("leg", [last])
	says_slowest(last)

# Whether the rope has pulled that friend out of the friend's grave (lobby.gd).
func has_lifted(id: int) -> bool:
	return t > grabs[order.find(id)] + LIFTS - GRABS if id in order else t > LIFTS + 1.2

# --- The pistol ---

# Whether that player stands on the roof without a pistol. A friend who has skipped the scene has the pistol already, and a friend in the menu catches nothing.
func needs(i: int) -> bool:
	if i == mine():
		return stage == "waits"
	var mate: Node3D = arena.coop.mates.get(order[i]) if arena.coop else null
	return mate != null and not mate.away and mate.track and not mate.track[-1][3] & 1

func toss() -> void:
	for i in order.size():
		var who: int = order[i]
		var since := t - THROWS - i * NEXT - LEAVES_HAND
		var is_me: bool = i == mine()
		if since < 0 or since > FLIES + 0.2 or is_me and stage != "waits" or not is_me and not (arena.coop and arena.coop.mates.has(who)):
			if tossed.has(who):
				tossed[who].node.queue_free()
				tossed.erase(who)
			continue
		if not tossed.has(who):
			if since > 0.1 or not needs(i):
				continue
			var gun := Guns.model("pistol", 0, false)
			gun.scale = Vector3.ONE * 0.8
			gun.top_level = true
			add_child(gun)
			tossed[who] = {node = gun, from = look.arms[0][2].global_position}
			arena.play("pistol_arc", look.global_position)
		if is_me and since >= FLIES:
			tossed[who].node.queue_free() # or the player sees two pistols for a moment
			tossed.erase(who)
			catches()

# The pistol turns over in the air, and never misses: the pistol comes to wherever the player's hand is by then.
func show_pistols(u: float) -> void:
	for who: int in tossed:
		var i := order.find(who)
		var s := clampf((t - THROWS - i * NEXT - LEAVES_HAND - (1 - u) / 60.0) / FLIES, 0, 1)
		var to: Vector3 = palm().origin if i == mine() else arena.coop.mates[who].global_position + Vector3.UP * 1.3 if arena.coop and arena.coop.mates.has(who) else spot
		var from: Vector3 = tossed[who].from
		tossed[who].node.global_transform = Transform3D(Basis(Vector3.UP, me.rotation.y + 1.2) * Basis(Vector3.RIGHT, 0.6 + s * TAU * 1.5) * Basis(Vector3.BACK, s * 2.0), from.lerp(to, s) + Vector3.UP * sin(s * PI) * 1.1).scaled_local(Vector3.ONE * 0.8)

# The player's left hand goes up for the pistol.
func reaches() -> void:
	var starts := THROWS + mine() * NEXT + LEAVES_HAND - 0.15
	if t > starts and me.limbs.place != palm:
		me.limbs.hold_on(palm, "open")

func palm() -> Transform3D:
	var eye: Transform3D = me.camera.global_transform
	return me.limbs.facing_point(eye * Vector3(-0.13, -0.03, -0.47), (eye.basis * Vector3(0.1, 0.35, -1)).normalized(), (eye.basis * Vector3(0.25, 1, 0.3)).normalized())

func catches() -> void:
	stage = "looks"
	caught = 0.0
	arms()
	me.drawn = me.DRAW
	me.neck.speed += Vector3(0.5, 0.3, 0.2)
	me.body.speed.z += 0.5
	me.rattle(0.25)
	arena.play("pistol_palm")
	if me.limbs.place == palm:
		me.limbs.lets_go()

func arms() -> void:
	if me.weapon().erase("away"):
		me.loadout.equip(me.slot)
	if me.limbs.place == palm:
		me.limbs.lets_go()

# Both sides of the pistol, and the slide. hip: where the pistol would be. A player who wants to shoot, aim or run has the pistol ready at once.
func inspects(hip: Transform3D) -> Transform3D:
	if stage != "looks":
		return hip
	if ["shoot", "aim", "reload", "sprint", "melee"].any(Input.is_action_pressed):
		caught = maxf(caught, TURNS[-1][0] - 0.15)
	var before := caught - 1 / 60.0
	if before < 0.5 and caught >= 0.5:
		arena.play("pistol_turn")
	if before < RACKS and caught >= RACKS:
		me.recoil[0] = 1.0
		me.wrist.speed.x += 1.2
		arena.play("first_slide")
	var at := Armory.along(TURNS, caught)
	return Transform3D(Basis.from_euler(at[1]), at[0] + me.arms.at * 0.5).interpolate_with(hip, smoothstep(TURNS[-2][0], TURNS[-1][0], caught))

# --- What the rotor does ---

# From where the wind comes and how strong the wind is (flutter.gd).
func wind() -> Array:
	return [now.origin, smoothstep(45, 14, now.origin.distance_to(me.camera.global_position))]

# How hard the rotor blows into the grave, 0-1 (grave.gd).
func washes() -> float:
	return smoothstep(34, 13, now.origin.distance_to(grave_at()))

# Whether the zombies at the grave go for the player: as soon as the player is on the way out.
func tears_loose() -> float:
	return smoothstep(GRABS - 0.2, LIFTS, t)

# The rain is blown away from the helicopter too (city.gd).
func gust() -> Vector3:
	var off: Vector3 = me.camera.global_position - now.origin
	return (off * Vector3(1, 0, 1)).limit_length(1) * 9 * wind()[1] + Vector3.DOWN * 5 * wind()[1]

func winds(delta: float) -> void:
	dust -= delta
	if dust > 0:
		return
	dust = 0.06
	var ground := grave_at().y + 1.05 if t < LIFTS + 4 else spot.y + 0.05
	var high := now.origin.y - ground
	if high < 0 or high > 24 or t > LEAVES + 1.5 or t > LIFTS + 4 and t < ROOF - 1:
		return
	var a := randf() * TAU
	var way := Vector3(sin(a), 0, cos(a))
	var at := now.origin * Vector3(1, 0, 1) + way * randf_range(2.5, 7) + Vector3.UP * (ground + 0.1)
	if t > ROOF - 1:
		if t > OFF:
			at -= out * randf_range(3, 9)
			way = (way - out * 1.4).normalized()
		if not arena.is_roof(at):
			return
	arena.untold(func() -> void: # every friend's machine blows dust of the machine's own
		for k in 2:
			var grit = arena.burst(at, Color("6e675b") if k else Color("4a3a28"), 7 if k else 4, 0.12 if k else 0.07)
			grit.direction = way + Vector3.UP * 0.22
			grit.spread = 24
			grit.slowest = 5
			grit.fastest = 13
			grit.damping = 4
			grit.gravity = 0.8
			grit.life = 1.0
			grit.smallest = 0.3)

func sounds() -> void:
	if t < 0: # only letters fall
		return
	var flying := smoothstep(3, 29, speed.length())
	var carried := stage == "hangs"
	var gain := linear_to_db(clampf(smoothstep(0, 2, t) * (1 - smoothstep(GONE - 5, GONE, t)), 0.02, 1))
	arena.sounds.engine(self, "transport", 0.94 + 0.1 * flying, gain - (3.0 if carried else 0.0))
	if carried:
		arena.sounds.engine(self, "line_wind", 0.73 + 0.47 * flying, -19 + 21 * flying, eyes)
		if order and mine() < bows.size():
			arena.sounds.turn_under_load(self, bows[mine()][0], lean.length(), eyes)
	elif has_node("motor_line_wind"):
		arena.hush(get_node("motor_line_wind"))
	if stage == "":
		return
	for i in WHOOSHES.size(): # round a corner of a tower, from the side where the helicopter is
		if once("whoosh%d" % i, WHOOSHES[i]):
			var ears: Vector3 = me.camera.global_position
			arena.play("blade_wash", ears + ears.direction_to(now.origin) * 9, 1.38 - 0.24 * (i % 3), [-5, -1, 3, 1, -3][i])
	if once("over", OVER - 0.7):
		arena.play("yard_pass", now.origin)
		me.rattle(0.9)
	if once("rope", DROPS):
		arena.play("line_uncoils", now * Copter.HOOK)
	if once("lands", DROPS + 0.7):
		arena.play("line_heaps", grave_at())
	if stage in ["lies", "hangs"] and order and once("yank", grabs[mine()] + LIFTS - GRABS):
		arena.play("rope_taut")
		arena.play("earth_out")
		arena.play("grave_miss", eyes - me.camera.global_basis.x * 1.4 + Vector3.UP * 0.6)
		me.rattle(1.0)
		me.neck.speed += Vector3(1.6, 0, 0.8)
	if stage == "hangs" and order and once("miss", grabs[mine()] + LIFTS - GRABS + 0.37):
		arena.play("grave_miss", eyes + me.camera.global_basis.x * 1.6, 0.77)
	for i in 4: # walls that rush past
		if stage == "hangs" and once("past%d" % i, [14.0, 16.2, 18.4, 20.6][i]):
			arena.play("brick_air", eyes + Vector3(speed.z, 0, -speed.x).normalized() * 4 * (1 if i % 2 else -1), [1.18, 0.74, 0.93, 1.24][i], [1, 3, -3, 0][i])
	if once("salute", SALUTES):
		arena.play("soldier_cuff", look.soldier.global_position)
	if once("leaves", LEAVES + 0.5):
		arena.play("yard_pass", now.origin, 0.78, -2)

# --- Every frame ---

func _process(_delta: float) -> void:
	var u := Engine.get_physics_interpolation_fraction()
	transform = was.interpolate_with(now, u)
	look.shine(t, me.camera.global_position)
	for i in ropes.size():
		show_rope(i, u)
	show_pistols(u)
	hint.queue_redraw()

# No words: the key and two arrows for the end of the scene, and over the roof the key that opens the hands.
func paint() -> void:
	if arena.hud.paused or stage in ["", "over"] or me.camera.is_current() == false:
		return
	var hud = arena.hud
	var before: Control = hud.ink # given back below: the display goes on after the scene is gone
	hud.ink = hint
	var size := hint.size
	var shows := clampf(minf(t - 0.8, 5.5 - t), 0, 1) if held <= 0 else 1.0
	if t > SIDE and held <= 0:
		shows = 0.0
	if shows > 0:
		hint.draw_set_transform(Vector2(size.x - 190, size.y - 70), 0, Vector2.ONE)
		hint.modulate.a = shows * 0.85
		var wide: float = hud.key(Vector2.ZERO, "SPACE", 20)
		for k in 2:
			hint.draw_colored_polygon(PackedVector2Array([Vector2(wide + 14 + k * 17, 3), Vector2(wide + 31 + k * 17, 14), Vector2(wide + 14 + k * 17, 25)]), Color("dcd0b2"))
		hint.draw_rect(Rect2(0, 36, wide + 48, 5), Color(0, 0, 0, 0.5))
		hint.draw_rect(Rect2(0, 36, (wide + 48) * clampf(held / HOLDS, 0, 1), 5), Color("c4201a"))
	elif stage == "lies" and order.size() > 1 and t > DROPS + 0.5 and not grabbed.has(order[mine()]): # quick, or the zombie has the player's leg
		hint.modulate.a = 1.0 if fmod(t, 0.24) < 0.17 else 0.35
		hint.draw_set_transform(Vector2(size.x / 2 - 24, size.y * 0.6), 0, Vector2.ONE)
		hud.key(Vector2.ZERO, "F", 38)
	elif stage == "hangs" and t > ROOF - 0.4:
		hint.modulate.a = 1.0
		hint.draw_set_transform(Vector2(size.x / 2 - 14, size.y * 0.66), 0, Vector2.ONE)
		hud.key(Vector2.ZERO, "F", 24)
		var down_by := 6 * sin(t * 6)
		hint.draw_colored_polygon(PackedVector2Array([Vector2(1, 46 + down_by), Vector2(27, 46 + down_by), Vector2(14, 64 + down_by)]), Color("dcd0b2"))
	hint.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	hud.ink = before
