extends RefCounted
# The edge of the tower, for the player too. A blow with weight behind the blow, a jump or the player's own dodge takes the player over the edge, never a step. The player always
# catches the edge: the left hand slams onto the stone, the player's whole weight comes down on that arm, and there the player hangs, 120 metres over the
# street, with a gun in the other hand (onehand.gd). Zombies come to the edge and lean over the edge, or climb onto the stone and lift a boot (tread.gd).
# F takes a zombie by the ankle, V kicks, A and D take the player along, Space pulls the player up, and when the player's hand has slid off the stone
# you fall (`lets_go`).
#
# You yourself (`me.position`) never leave the roof: you stay right inside the edge without a body to bump into, so everything that asks
# which cell you're on, or where to go to get you, finds you there. Only what you see and what's seen of you hangs outside: `eyes`,
# and with the eyes the player's arms, gun and legs. So use `me.camera` for where the player really is.
#
# `s` is where your hand is along the edge, in metres from where you went over, `off` points away from the tower, `along` to your right
# when you look at the wall, and `top(s)` is the outer rim of the stone.

const Arena := preload("res://game/arena.gd")
const Tread := preload("res://game/tread.gd")
const Wrist := preload("res://game/wrist.gd")
const FLAT := Vector3(1, 0, 1)
const REACH := 0.62 # metres from the player's middle to where the floor ends, when the player meets the edge
const HARD := 4.4 # metres a second a blow has to add, to take the player over. A zombie's hit adds up to 2.6
const FLUNG := 0.85 # seconds you go on flying after that
const RUN_UP := 0.55 # metres a dodge needs before the dodge carries the player over a parapet
const MEANT := 0.5 # and how much the player has to look out over the parapet: the cosine of 60 degrees. If not, the stone holds the player
const TIMES := {over = 0.74, turns = 0.2, catches = 0.5, up = 1.2, falls = 1.7, shuffle = 0.4}
# The short scene after the hand holds (issue 41, the user): seconds until the view goes down from the hand, until the view comes up again, and
# until the scene is over. pitch: how far down the player looks. again: how much faster the scene goes the next times in a run.
const SCENE := {hand = 0.26, down = 1.02, up = 1.62, pitch = -1.3, again = 1.7, prompt = 3.5}
const UP_WAITS := 0.6 # seconds that Space is remembered. One hold to the side takes less
const SKIDS := 0.16 # metres the player's hand slides over the stone before the hand holds
const LASTS := 23.0 # seconds you can hang still
const KICKS := [0.0028, 0.0165] # of your grip, times how hard your gun kicks (KICK in shots.gd), for each shot: a light gun and a heavy one
const LAST := 0.34 # of the player's grip, from where on the hand shows how bad the grip is
const LOOKS := 0.25 # and here your eyes go up to your hand, once
const COMES_BACK := 14.0 # seconds on your feet until your arm is as good as new
const LONG := [0.73, 0.61] # from the player's shoulder to the wrist: a worn out arm is drawn straight and the player hangs low, at first the player still holds the body up
const CLEAR := [0.34, 0.46] # metres from the wall to your eyes, at least: worn out, and at first
const DEEP := [-0.03, 0.05] # and how far in on the stone your hand is
const HEAVE := 0.52 # metres each time the player moves the hand along
const COSTS := {stamp = 0.15, claw = 0.03, blow = 0.1, fist = 0.2, acid = 0.02, shuffle = 0.012, ankle = 0.075, arm = 0.045, tug = 0.05} # of the player's grip. ankle: the zombie's whole weight hangs on the grip
const RESTS := 1.6 # seconds until the next zombie comes, once the player has shot a zombie down
const STEADY := 2.0 # and in which nobody throws you over again after you've climbed up
const FELL := 40 # health a fall costs the player, until falling is a part of the run
const POST := 0.8 # metres you keep from a lamp on the parapet,
const BESIDE_STUB := 0.62 # and from the broken end of a parapet
# Up again with a zombie waiting there: the player kicks off the wall, swings out over the street and comes up over the stone boots first. far:
# metres within which the zombie waits. winds: seconds, angle: how far out. over: seconds until the player is above the zombies, lifts: metres above the roof.
# up: metres a second from there, and in: how far onto the roof you go, the furthest that has a floor.
const SWINGS := {far = 4.5, winds = 0.7, angle = 1.3, over = 0.34, lifts = 1.0, up = 3.6, into = [2.1, 1.6, 1.0], costs = 0.14, wide = 1.7}
const DUCKS := Vector3(0.0, -0.28, -0.1) # and how much lower and further ahead the eyes are while the arm goes over the player's head
const EYES := Vector3(0.22, 0.09, -0.08) # from the shoulder you hang by to your eyes, the way you face
const HIPS := 0.74 # how far the hips are under the player's eyes
const HOLDS := 1.3 # seconds a friend has the player by the wrist before the friend pulls
const SWAYS := 1.6 # seconds before you sway again at an open edge
const SLOPE := 20.0 # degrees the floor has to lean before the player slides off the floor (lean.gd)
const BIG := 3.4 # metres an explosion reaches that takes the player over. Smaller explosions only make the player sway
const PINNED := 0.3 # seconds with the player's weight against the parapet, until the tag says the player could go over the parapet
const STAYS := 5.0 # and until the tag says so without any enemy being after the player
const CORNERED := 5.0 # metres; who's that near is after you
const TEACHES := 2 # times the tag says what the player can do

var me: CharacterBody3D
var arena: Node3D
var how := "" # over, hangs, up, falls. Empty while you're on your feet
var t := 0.0
var why := "" # you went over: blow, jump, dodge, gale, push
# The edge you hang from, or would go over
var foot := Vector3.ZERO # where the floor ends
var off := Vector3.ZERO
var along := Vector3.ZERO
var side := Vector2i.ZERO
var high := 0.0 # of what stands there: a parapet, a kerb, or nothing
var deep := 0.0
var floor_no := 0 # of a rig: -1 below, 1 above
var level: Node3D
var s := 0.0
var hop := Vector2.ZERO # the player's hand on the way along: from, to
var wants_up := 0.0 # seconds left of the last Space
var hopped := 9.0 # seconds since that began
# Your arm
var grip := 1.0
var seen_grip := 1.0 # what the player sees of the grip. The seen grip goes in jerks
var shot := 9.0 # seconds since you last fired
var draught: Node
var grunt := 2.0
var slides := false # your hand does, right now
var scene := -1.0 # seconds into that short scene, or -1
var scenes := 0 # how many the player has seen in this run
var nudged := 0.0 # radians the mouse has moved during the scene
var since_scene := 9.0
var looks := 0.0 # seconds your eyes still go to your hand
var looked := false
var owed := 0 # what kills paid the player while the player hung there. The player gets the money when standing again
var eyes := Vector3.ZERO
var eyes_was := Vector3.ZERO
var from := Vector3.ZERO # where the eyes were when the move began
var to := Vector3.ZERO # and where you'll stand
var pace_up := 1.0 # how much faster the player comes up, with a friend to pull
var swing := Arena.Player.Spring.new(15, 1.7) # how far you swing from where you'd hang
var drop := Arena.Player.Spring.new(130, 11) # your arm gives and takes: y
var hand := Transform3D() # the glove, and where the glove was a step ago
var hand_was := Transform3D()
var patch: MeshInstance3D # leather on the back of the glove, which the player looks at from below
var glow: OmniLight3D # the street's, from below, or you couldn't tell a black boot from the night
var skin: MeshInstance3D # and the player's wrist, once the wrist has come out of the sleeve
var yaw_left := 0.0 # radians your arm still turns you round by
var pitch_left := 0.0
var turned := 0.0 # share of that
var turns_in := 0.62 # seconds the turn takes
var roll := 0.0 # of what you see, on your way over
var nod := 0.0
var spins := 1.0 # to which side
var legs := [Arena.Player.Spring.new(24, 2.2), Arena.Player.Spring.new(19, 1.9)] # right and left, behind the rest of you
var kicked := 9.0 # seconds since you kicked with your right one
var swung := -1.0 # seconds since the player kicked off the wall to get up over the zombies. -1: the player hasn't
var vaults := false # and you're on your way over the stone
var struggles := 0.0 # how much your legs work, 0-1
# The zombies who are after the player
var above: Array[Tread] = [] # on the stone, or bent over the stone
var below: Array[Tread] = [] # on the player's leg, the first zombie on the player and the next zombie on the first zombie
var taken: Tread # the zombie the player has by the ankle
var look_again := 0.0
var own := false # the zombies really hit the player, and not the roof where the player stands for everybody else
# Before you go
var flung := Vector3.ZERO # a blow threw you that way
var flung_for := 0.0
var left_at := Vector3.ZERO # how fast you went after the last step
var ran := 0.0 # metres into a dodge
var stopped := false # the stone held you
var steady := 0.0
var pinned := 0.0 # seconds you've been pushing against an edge
var spaced := 0.0 # seconds Space has been down
var jumped := false
var swayed := 9.0
var quiet := 0.0 # seconds until another zombie comes
var asked := -1 # the friend who reached for you while you were still on your way
var by := -1 # and the one who has you by the wrist
var by_for := 0.0
var helping: Wrist # and the one you have
# Letting go, where the tower is still under the player
var under := "" # "deck": a walkway, "floor": the next floor down, through a shaft. Empty over the street
var under_at := Vector3.INF # the place on the edge that `under` was asked for
var chosen := false # the player let go on purpose
var lands := false # and is on the way down
var falls_long: float = TIMES.falls # seconds of the short fall, with friends
var higher := 0.0 # metres that the player flies higher over the edge than after a swing, on the rope of the hook (hook.gd)
var falls_for := 0.0 # seconds since then
var levels := 0.0 # seconds in which your eyes come up again after that

func _init(player: CharacterBody3D) -> void:
	me = player

# Whether you hang there, and can fight.
func hangs() -> bool:
	return how == "hangs"

func top(at: float) -> Vector3:
	return foot + along * at + off * deep + Vector3.UP * high

# Where you'd stand.
func inside(at: float) -> Vector3:
	return foot + along * at - off * 0.46

# How bad the player's grip is: the player's heart pounds and the rest of the world goes quiet (sounds.gd).
func worn() -> float:
	return 0.0 if how in ["", "up"] else 0.8 if how == "over" else 1.0 if how == "falls" else smoothstep(0.75, 0.15, grip) * 0.95

# How much more wind there is out here (sounds.gd).
func wind() -> float:
	return 0.0 if how in ["", "up"] else -8.0 if how == "falls" else 0.0 if how == "hangs" else 7.0

# --- Finding one ---

func stands(c: Vector2i, no: int) -> bool:
	return arena.map.get(c, " ") not in " #c/T" if no == 0 else arena.rig != null and Vector3i(c.x, no, c.y) in arena.rig.rig.decks

# Whether the player can hold on to the edge from outside there. Along a wall the player can, though there's no way up.
func goes_on(c: Vector2i, no: int) -> bool:
	return arena.map.get(c, " ") != " " if no == 0 else stands(c, no)

# The edge you'd go over from there that way: {foot, off, side, high, deep, no, pane}, or nothing. near: metres to where the floor ends.
func find(at: Vector3, way: Vector3, near := REACH) -> Dictionary:
	arena = me.arena
	var flat := (way * FLAT).normalized()
	var ground: float = arena.level.position.y
	var no := roundi((at.y - ground - 0.4) / Arena.Rig.HIGH) if arena.rig else 0
	var y: float = ground + no * Arena.Rig.HIGH
	var c := Arena.cell_at(at)
	if flat == Vector3.ZERO or at.y - y > 1.9 or at.y - y < -0.3 or not stands(c, no) or arena.map[c] == Arena.Goals.Bridge.ON or arena.next and absf(me.climb) > 0.5:
		return {}
	var best := {}
	var most := 0.5
	for s_to: Vector2i in Arena.Floors.WAYS:
		var out := Vector3(s_to.x, 0, s_to.y)
		var middle: Vector3 = arena.cell_center(c.x, c.y) + out * Arena.CELL / 2
		var far := (middle - at).dot(out)
		if flat.dot(out) <= most or far > near or arena.map.get(c + s_to, " ") != " " or no and stands(c + s_to, no) or arena.rig and is_way_on(c, s_to, no):
			continue
		var found := look_at_edge((at + out * far) * FLAT + Vector3.UP * y, out)
		if found:
			found.merge({off = out, side = s_to, no = no, cell = c})
			best = found
			most = flat.dot(out)
	return best

# A ramp leaves there, or another one arrives.
func is_way_on(c: Vector2i, way: Vector2i, no: int) -> bool:
	var r: Dictionary = arena.rig.rig
	return no == 0 and [c, way] in r.gates or no != 0 and r.ramps.any(func(p: Dictionary) -> bool:
		return p.top == c and p.way == way and p.level == no or p.top + p.way * (arena.rig.LONG + 1) == c and p.way == -way and p.level - 1 == no)

# What stands there, and whether there's nothing but air behind the edge.
func look_at_edge(at: Vector3, out: Vector3) -> Dictionary:
	var post: float = arena.builder.post_by(at, out)
	if absf(post) < POST: # past the lamp post, and not through the post
		at -= out.cross(Vector3.UP) * (POST - absf(post)) * (signf(post) if post else 1.0)
		var c := Vector2i(floori((at.x - out.x * 0.3) / Arena.CELL), floori((at.z - out.z * 0.3) / Arena.CELL))
		if not stands(c, 0) or arena.map.get(c + Vector2i(roundi(out.x), roundi(out.z)), " ") != " ":
			return {}
	at += out.cross(Vector3.UP) * past_stubs(at, out)
	var stone: Dictionary = arena.ray(at + out * 0.45 + Vector3.UP * 2.6, at + out * 0.45 + Vector3.DOWN * 0.3, Arena.WORLD)
	var tall := clampf(stone.position.y - at.y, 0, 9) if stone else 0.0
	var wide := Arena.PARAPET_W if stone else 0.0
	if tall > Arena.PARAPET_H + 0.15: # a lamp stands on the stone, or the stone is a wall
		return {}
	var lip := at + out * wide + Vector3.UP * tall
	if arena.ray(at - out * 0.3 + Vector3.UP * (tall + 0.6), lip + out * 1.1 + Vector3.UP * 0.6, Arena.WORLD) \
			or arena.ray(lip + out * 0.1 + Vector3.DOWN * 0.4, lip + out * 1.0 + Vector3.DOWN * 0.4, Arena.SOLID) \
			or arena.ray(lip + out * 0.5, lip + out * 0.5 + Vector3.DOWN * 4.0, Arena.SOLID):
		return {} # there's no room out there, or somewhere to land
	for k: float in [-0.5, 0.5]: # nor beside you
		var by_you := at + out.cross(Vector3.UP) * k
		if arena.ray(by_you - out * 0.3 + Vector3.UP * (tall + 0.5), by_you + out * 1.2 + Vector3.UP * (tall + 0.5), Arena.WORLD):
			return {}
	var pane := -1
	if arena.shell and tall > 1.0: # only through a window
		var here: Vector3 = arena.shell.to_local(at)
		for p: Dictionary in arena.shell.panes:
			if p.out.dot(out) > 0.9 and absf((here - p.at).dot(out)) < 1.0 and absf((here - p.at).dot(out.cross(Vector3.UP))) < p.wide / 2:
				pane = p.i
		if pane < 0:
			return {}
	return {foot = at, high = tall, deep = wide, pane = pane}

# How far aside a player has to hang, so the broken end of a wall (`gap` in wreck.gd) isn't in the player's face.
func past_stubs(at: Vector3, out: Vector3) -> float:
	var aside := 0.0
	for s: Vector3 in arena.level.get_meta("stubs", []):
		var off: Vector3 = arena.level.to_global(s) - at
		var by := off.dot(out.cross(Vector3.UP)) - aside
		if absf(off.dot(out)) < 1.0 and absf(by) < BESIDE_STUB:
			aside -= (BESIDE_STUB - absf(by)) * (signf(by) if by else 1.0)
	return aside

# Whether the stone is there, further along, and nothing in the way.
func holds_at(at: float) -> bool:
	if high <= 0 and floor_no == 0 and absf(past_stubs(foot + along * at, off)) > 0.05:
		return false
	var c := cell_at(at)
	if not goes_on(c, floor_no) or arena.map.get(c + side, " ") != " " or floor_no and stands(c + side, floor_no) or arena.rig and is_way_on(c, side, floor_no):
		return false
	var lip := top(at)
	if high > 0:
		var stone: Dictionary = arena.ray(lip - off * 0.1 + Vector3.UP * 1.0, lip - off * 0.1 + Vector3.DOWN * 0.3, Arena.WORLD)
		if not stone or absf(stone.position.y - lip.y) > 0.08:
			return false
	var here := top(s) + off * 0.4 + Vector3.DOWN * 0.4
	return not arena.ray(here, lip + off * 0.4 + Vector3.DOWN * 0.4 + along * 0.3 * signf(at - s), Arena.SOLID)

# The same for a zombie who stands or lies on the stone: not where a lamp is.
func has_room(at: float) -> bool:
	return holds_at(at) and (floor_no != 0 or absf(arena.builder.post_by(top(at), off)) > POST / 2)

func cell_at(at: float) -> Vector2i:
	var p := foot + along * at - off * 0.3
	return Arena.cell_at(p)

# Where you can stand up again, near your hand: nothing in the way, not even a gravestone. INF if there's nowhere.
func room(near := 1.0) -> Vector3:
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = CapsuleShape3D.new()
	ask.shape.radius = 0.36
	ask.shape.height = 1.6
	ask.collision_mask = Arena.SOLID | Arena.ROOF
	for k in ceili(near / 0.25) * 2 + 1:
		var at := s + (k + 1) / 2 * 0.25 * (1 if k % 2 else -1)
		if not stands(cell_at(at), floor_no):
			continue
		for back: float in [0.0, 0.16, 0.45]: # there may be a railing
			ask.transform.origin = inside(at) - off * back + Vector3.UP * 1.0
			if me.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty():
				return inside(at) - off * back
	return Vector3.INF

# The edge nearest to the player, for the console and the tests: where the player would stand, and what `find` says about the edge.
func nearest(no := 0, from_here := Vector3.INF) -> Array:
	arena = me.arena
	var here: Vector3 = from_here if from_here.is_finite() else me.position
	var best := []
	var least := INF
	for c: Vector2i in arena.map:
		if not stands(c, no):
			continue
		for way: Vector2i in Arena.Floors.WAYS:
			var out := Vector3(way.x, 0, way.y)
			var at: Vector3 = arena.cell_center(c.x, c.y) + out * 0.5 + Vector3.UP * (arena.level.position.y + no * Arena.Rig.HIGH)
			var far := at.distance_to(here)
			if far < least and arena.map.get(c + way, " ") == " ":
				var e := find(at, out)
				if e:
					best = [at, e]
					least = far
	return best

# --- Before you go over ---

# Sixty times a second, before you move. What isn't you moving yourself is a push.
func watch(delta: float) -> void:
	arena = me.arena
	swayed += delta
	flung_for -= delta
	steady -= delta
	spaced = spaced + delta if Input.is_action_pressed("jump") else 0.0
	if helping:
		helping.step(delta)
	if how == "":
		grip = minf(grip + delta / COMES_BACK, 1)
	var push: Vector3 = (me.velocity - left_at) * FLAT
	if push.length() > HARD and me.dodging <= 0 and me.velocity.dot(push) > push.length() * 2: # the blow has to move the player, not only stop the player
		flung = me.velocity
		flung_for = FLUNG
	if me.dodging > 0:
		ran += left_at.length() * delta
	else:
		ran = 0.0
		stopped = false
	if me.is_on_floor():
		jumped = false
		if lands and falls_for > 0.1: # on one knee. Before that the player's body still remembers the floor from before the ledge
			lands = false
			if arena.rig:
				arena.play("grate_drop")
			me.fall.lands(0.8, me.velocity)
	falls_for = falls_for + delta if lands else 0.0
	if how or me.suit or me.down or arena.over or me.flight.how or me.holds.has("leap") or arena.freefall.how == "falls": # flight.gd has another way of getting the player here
		pinned = 0.0
		return
	leans_on(delta)
	if flung_for > 0 and steady <= 0:
		meets(flung, "blow")
	elif me.dodging > 0:
		var e := find(me.position, me.dodge_way)
		if e and (-me.basis.z).dot(e.off) > MEANT and (e.high < 0.6 or ran > RUN_UP):
			goes(e, "dodge")
		elif e and e.high > 0.1 and ran > 0.2 and not stopped:
			holds_you(e)
	elif arena.lean.far > SLOPE and arena.lean.grip == null and arena.lean.pours_out() and me.is_on_floor(): # the floor drops, and you had nothing to hold on to
		var e := find(me.position, arena.lean.way)
		if e and not arena.ray(e.foot - e.off * 0.5 + Vector3.UP * 0.8, e.foot + Vector3.UP * 0.8, Arena.SOLID): # nor a railing
			goes(e, "slide")
	elif jumped and me.velocity.dot(me.velocity_was) > 0 and (me.velocity * FLAT).length() > 1.6 and me.in_air > 0.05:
		meets(me.velocity, "jump")

# Call `yours` after code has changed `me.velocity` without a blow: a step after an enemy the player has pushed, a lunge.
func yours() -> void:
	left_at = me.velocity

func meets(way: Vector3, what: String) -> void:
	var e := find(me.position, way, REACH + way.length() / 60)
	if e:
		goes(e, what)

# The player went for the edge without looking, and the stone is in the way. That close.
func holds_you(e: Dictionary) -> void:
	stopped = true
	me.dodging = minf(me.dodging, 0.06)
	var into: Vector3 = me.basis.inverse() * e.off
	me.body.speed += into * 3.4 + Vector3.DOWN * 0.8
	me.neck.speed += Vector3(into.z * 3.6, 0, -into.x * 3.2)
	me.arms.speed += Vector3(-into.x * 1.2, 2.4, 0.8)
	me.wrist.speed += Vector3(3.0, randf_range(-2, 2), -into.x * 4.0)
	me.rattle(0.9)
	arena.play("hip_stone")
	crumbs(e.foot + e.off * e.deep + Vector3.UP * e.high, 34, e.off, 3.2)

# Which way you mean to go, by the keys you hold.
func wish() -> Vector3:
	var keys := Input.get_vector("left", "right", "forward", "back")
	return (me.basis * Vector3(keys.x, 0, keys.y)).normalized() if keys.length() > 0.4 else Vector3.ZERO

# The player pushes against the parapet, or zombies push the player, and there's one way left.
func leans_on(delta: float) -> void:
	var way := wish()
	if way == Vector3.ZERO or not me.is_on_floor() or me.dodging > 0 or (me.velocity * FLAT).length() > 2.5:
		pinned = 0.0
	elif Engine.get_physics_frames() % 6 == 0:
		var e := find(me.position, way, REACH + 0.12)
		pinned = maxf(pinned, delta) if e and way.dot(e.off) > 0.7 else 0.0
	if pinned > 0:
		pinned += delta

# Space, while the player pushes towards the edge: over the edge the player goes, also from a standstill, and also backwards. True if the player went over.
func vault() -> bool:
	if how or me.suit or spaced > 0.03: # only when the player presses Space, not while the player holds Space down
		return false
	var way := wish()
	var e := find(me.position, way, REACH + 0.2)
	if not e or way.dot(e.off) < 0.6 or not goes(e, "jump"):
		return false
	arena.hud.learn.call("vault")
	return true

# What the tag says before the vault: when zombies have the player's back against the edge, or the player has looked over the edge for a while and stays there. Never above
# a zombie who hangs on that wall: the game sent the player there to look at the zombie, and a player who does what a tag says would jump off the tower.
func offers() -> String:
	if pinned < PINNED or how or arena.hud.learnt("vault") >= TEACHES or not me.holds.can_you(me.Holds.JUMP) or arena.debt.climbing.any(func(r: Dictionary) -> bool: return r.by == arena.debt.me()):
		return ""
	var after_you: bool = arena.near(me.position, CORNERED).any(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0 and not e.parts and not e.upset)
	return "[SPACE] Over the edge, and hang there by one hand" if after_you or pinned > STAYS else ""

# A blow hits the player near an edge: a blast, the wind of a KABOOM, a friend. Returns whether the blow takes the player over the edge.
func shoved(way: Vector3, what := "blow", near := 1.5) -> bool:
	if me.suit and what == "blow":
		return me.suit.over.shoved(way, true)
	if how or me.suit or me.down or me.arena.over or steady > 0:
		return false
	var e := find(me.position, way, near)
	return not e.is_empty() and goes(e, what)

# An explosion, if the player can see the explosion from where the player is. Small explosions only make the player sway, or the player's own gun would throw the player over.
func blast(at: Vector3, reach: float, big := false) -> void:
	var from_blast: Vector3 = (me.position - at) * FLAT
	if how or from_blast.length() > reach * 0.85 or absf(me.position.y + 0.9 - at.y) > reach or me.arena.ray(at, me.position + Vector3.UP * 1.1, Arena.WORLD):
		return
	var way: Vector3 = from_blast if from_blast.length() > 0.1 else -me.basis.z
	if not (big or reach >= BIG) or not shoved(way):
		var into: Vector3 = me.basis.inverse() * way.normalized()
		me.body.speed += into * 1.2
		me.neck.speed += Vector3(into.z * 1.3, 0, -into.x * 1.3)

# The player walks up to an edge with no parapet: the player's foot finds where the floor ends, the arms come up and the player sways back.
func sways(way: Vector3) -> void:
	if swayed < SWAYS or not me.is_on_floor() or how:
		return
	var e := find(me.position, way, 0.56)
	if not e or e.high > 0.1:
		return
	swayed = 0.0
	var into: Vector3 = me.basis.inverse() * e.off
	var falls: float = [-1.0, 1.0].pick_random()
	me.body.speed += into * 1.5 + Vector3.DOWN * 0.7
	me.neck.speed += Vector3(into.z * 1.9, 0, -into.x * 1.6 + falls * 0.9)
	me.arms.speed += Vector3(falls * 0.8, 1.9, 0.5)
	me.wrist.speed += Vector3(3.4, falls * 2.2, falls * 3.2)
	me.velocity -= e.off * 1.6
	arena.play("heel_check")
	crumbs(e.foot, 12, e.off)

# --- Over ---

func goes(e: Dictionary, what: String) -> bool:
	var held_zombie: Node3D = me.flight.throat_you_had() # the zombie held by the throat comes along
	if not me.holds.take("edge", self):
		return false
	foot = e.foot
	off = e.off
	side = e.side
	along = Vector3.UP.cross(off)
	under_at = Vector3.INF
	chosen = false
	lands = false
	high = e.high
	deep = e.deep
	floor_no = e.no
	level = arena.level
	why = what
	how = "over"
	t = 0.0
	s = 0.0
	hop = Vector2.ZERO
	hopped = 9.0
	wants_up = 0.0
	flung_for = 0.0
	pinned = 0.0
	stopped = false
	looks = 0.0
	scene = -1.0
	since_scene = 9.0
	looked = false
	quiet = 0.0
	asked = -1
	grip = maxf(grip, 0.4)
	seen_grip = grip
	shot = 9.0
	from = me.camera.global_position
	eyes = from
	eyes_was = from
	swing.at = Vector3.ZERO
	swing.speed = Vector3.ZERO
	drop.at = Vector3.ZERO
	drop.speed = Vector3.ZERO
	above.clear()
	below.clear()
	taken = null
	by = -1
	me.position = Vector3(foot.x, me.position.y, foot.z) - off * 0.46
	me.collision_layer = 0
	me.collision_mask = 0
	me.dodging = 0
	me.velocity = Vector3.ZERO
	me.sprinting = false
	me.feet = me.rotation.y
	# Your arm turns you to the wall, and to your hand.
	var wants := atan2(off.x, off.z)
	yaw_left = angle_difference(me.rotation.y, wants)
	turned = 0.0
	spins = signf(yaw_left) if absf(yaw_left) > 0.1 else [-1.0, 1.0].pick_random()
	hand = Transform3D(me.camera.global_basis, me.camera.global_transform * Vector3(-0.25, -0.3, -0.35))
	hand_was = hand
	me.limbs.hold_on(glove, "open")
	if not patch:
		patch = Arena.mesh_box(Vector3(0.07, 0.012, 0.075), Arena.matte(Color("7a5634")), Vector3(0, 0.02, -0.018))
		me.limbs.palm.get_child(0).add_child(patch)
		skin = Arena.mesh_box(Vector3(0.05, 0.046, 0.14), Arena.matte(Color("b98a6c")))
		me.limbs.add_child(skin)
		glow = Arena.lamp_of(Color("ffa45c"), 2.6, 1.7)
		glow.omni_attenuation = 0.8
		glow.light_specular = 0.0
		me.limbs.add_child(glow)
	glow.omni_range = 2.6 if not me.last.together else 5.5 # and the face of the friend who falls beside the player
	glow.light_energy = 1.7 if not me.last.together else 2.4
	glow.show()
	patch.show()
	for f: Dictionary in me.limbs.feet:
		f.down = false
	if e.pane >= 0:
		arena.shell.break_pane(e.pane, off)
	me.rattle(0.5)
	arena.play("drop_breath")
	arena.play_for_all("feet_out", foot + Vector3.UP)
	arena.hud.learn.call("edge")
	if arena.coop and not me.last.together: # nobody is left up there to take your hand
		arena.coop.net.tell("hangs", [arena.wave])
	me.flight.takes_along(held_zombie)
	return true

# The player's hand is on the stone. On the way over the edge the hand slides first, and then the hand holds.
func catches() -> void:
	var at := top(s) - off * (0.1 if how != "over" else SKIDS)
	if how == "over":
		arena.play("rim_grind")
	arena.play_for_all("rim_slap", at)
	crumbs(at, 26, off, 3.0)
	me.rattle(0.7)

# And all of you is on that hand.
func jerks(much := 1.0) -> void:
	drop.speed.y -= 3.6 * much
	swing.speed += (off * 0.5 + along * spins * 0.5) * much
	me.neck.speed += Vector3(1.6, 0, -spins * 1.2) * much
	me.arms.speed += Vector3(0.4, -2.2, 0.3) * much
	me.wrist.speed += Vector3(-3.0, 1.4 * spins, 2.4) * much
	me.rattle(1.0 * much)
	for l in legs:
		l.speed += (off * randf_range(0.6, 1.4) + Vector3.UP * 1.1) * much
	struggles = 1.0
	arena.play("arm_catch", null, 1.0, 3 * (much - 1))

# --- Sixty times a second, instead of moving you ---

func step(delta: float) -> void:
	t += delta
	wants_up = UP_WAITS if Input.is_action_just_pressed("jump") else maxf(wants_up - delta, 0)
	shot += delta
	hopped += delta
	kicked += delta
	grunt -= delta
	if arena.level != level: # you were taken along to another floor
		ends()
		return
	if how == "hangs" and not arena.over:
		if not is_instance_valid(draught):
			draught = arena.sounds.play_on("ledge_wind")
		if is_instance_valid(draught):
			draught.pitch_scale = 0.92 + 0.19 * (1 - grip) + minf(0.14, swing.speed.length() * 0.09)
	elif is_instance_valid(draught):
		arena.hush(draught)
		draught = null
	if arena.over and how != "falls":
		return
	quiet -= delta
	since_scene += delta
	if scene >= 0:
		since_scene = 0.0
		quiet = maxf(quiet, 0.25) # no enemy stamps on the hand or grabs a leg while the player can't look
		me.safe = maxf(me.safe, 0.1)
		if how != "hangs" or by >= 0 or nudged > 0.05 or ["shoot", "aim", "jump", "melee", "use", "dodge", "reload", "left", "right"].any(Input.is_action_just_pressed):
			scene = -1.0
			looks = 0.0
	if me.recoil.max() > 0.9 and shot > 0.05: # a shot costs the player as much grip as the shot kicks
		shot = 0.0
		var hard: float = me.shots.KICK.get(me.weapon().id, 0.5)
		if hangs() and by < 0:
			grip = maxf(grip - hard * lerpf(KICKS[0], KICKS[1], me.heft ** 2), 0)
		swing.speed += me.camera.global_basis.z * hard * 0.4
		drop.speed.y -= hard * 0.12
	if not me.smith.haul:
		swing.speed += (me.velocity * FLAT).limit_length(4) * 0.3 # whatever else pushes you
	me.velocity = Vector3.ZERO
	left_at = Vector3.ZERO
	eyes_was = eyes
	hand_was = hand
	if taken and not taken.still():
		taken = null
	swing.step(Vector3.ZERO, delta)
	swing.at = swing.at.limit_length(0.5)
	drop.step(Vector3.ZERO, delta)
	struggles = move_toward(struggles, 0, delta * 0.7)
	match how:
		"over": fly(delta)
		"hangs": hang(delta)
		"up": rise(delta)
		"falls": fall(delta)
	if how == "":
		return
	hand = reach_for(delta)
	if eyes.distance_to(eyes_was) > 3:
		eyes_was = eyes

# Over the edge, past the stone, and down as far as the player's arm is long. The hand hits the stone while the player still falls, and slides.
func fly(delta: float) -> void:
	me.safe = maxf(me.safe, 0.35)
	var u := clampf(t / TIMES.catches, 0, 1)
	var past := top(s) + off * 0.33 + along * 0.17 + Vector3.UP * 0.19 # your elbow is still bent
	var low := hangs_at() + Vector3.DOWN * 0.14
	if u < 1:
		eyes = from.bezier_interpolate(from + off * (past - from).dot(off) * 0.55 + Vector3.UP * 0.62, past + off * 0.55 + Vector3.UP * 0.62, past, u)
	else:
		eyes = past.lerp(low, clampf((t - TIMES.catches) / (TIMES.over - TIMES.catches), 0, 1))
		crumbs(top(s) - off * skids(), 4, off, 2.4)
	var arc := sin(minf(u * 1.05, 1) * PI)
	roll = arc * 0.55 * spins
	nod = arc * (0.45 if absf(yaw_left) < 1.6 else -0.62) # backwards you see the sky, and forwards the street
	if t >= TIMES.catches and t - delta < TIMES.catches:
		catches()
	if t >= TIMES.over:
		how = "hangs"
		t = 0.0
		roll = 0.0
		nod = 0.0
		looks = 0.55
		if asked < 0 and below.is_empty() and not me.last.together and not arena.collapse and arena.hud.movement.value > 0.05:
			scene = 0.0
			nudged = 0.0
			scenes += 1
		drop.at.y = -0.14
		jerks()
		arena.play("air_punched")
		if asked >= 0:
			wrist(asked, 1)

# How far the player's hand still is from where the hand will hold.
func skids() -> float:
	return SKIDS * (1 - smoothstep(TIMES.catches, TIMES.over, t)) if how == "over" else 0.0

# From the shoulder to the eyes. With the wall on the right the hanging arm went right through the player's head, and the player looked through the arm (the user, 2026-12-31): so the player
# ducks under the arm there.
func from_shoulder() -> Vector3:
	return EYES + DUCKS * smoothstep(0.1, 0.6, -me.basis.x.dot(off))

# From the player's hand down to the shoulder, and from there to the eyes. The eyes go round that shoulder when the player looks about, so the arm
# always keeps the same length.
func hangs_at() -> Vector3:
	var to_eyes: Vector3 = me.basis * from_shoulder()
	var e := smoothstep(0, 1, seen_grip)
	var in_by := lerpf(DEEP[0], DEEP[1], e) - 0.055 # your wrist is nearer
	var out := maxf(0.24, lerpf(CLEAR[0], CLEAR[1], e) - to_eyes.dot(off))
	var down := sqrt(maxf(lerpf(LONG[0], LONG[1], e) ** 2 - (out + in_by) ** 2, 0.05))
	return top(s_now()) + off * out + Vector3.DOWN * (down + 0.11 * spent()) + to_eyes

# 0 as long as the player can still hold on, and 1 when the grip is over: the hand turns, the wrist comes out of the sleeve, and all that
# still holds you is the edge of a glove.
func spent() -> float:
	return clampf(1 - seen_grip / LAST, 0, 1) if how in ["hangs", "over"] and by < 0 else 0.0

func s_now() -> float:
	return lerpf(hop.x, hop.y, smoothstep(0.15, 1.2, hopped / TIMES.shuffle)) if hopped < TIMES.shuffle * 1.25 else s

# Where the player's hand is while the hand is on the way.
func hand_now() -> float:
	return lerpf(hop.x, hop.y, smoothstep(0.1, 0.8, hopped / TIMES.shuffle)) if hopped < TIMES.shuffle else s

func hang(delta: float) -> void:
	if grip <= 0:
		lets_go()
		return
	if me.smith.haul and pull_up(): # a rope has you
		return
	if away():
		sent_off()
	tire(delta)
	if me.last.in_the_cradle(delta):
		return
	eyes = hangs_at() + swing.at * arena.hud.movement.value + Vector3.UP * drop.at.y * lerpf(0.4, 1, arena.hud.movement.value)
	eyes += off * 0.2 * smoothstep(0.4, 1.2, -me.camera.rotation.x) # you shove yourself off the wall to look down
	var clear := (eyes - top(s)).dot(off)
	eyes += off * maxf(0.24 - clear, 0)
	if by >= 0:
		eyes += (off * 0.2 + Vector3.UP * 0.06) * smoothstep(0, 0.5, by_for) # the player hangs from the friend's hand now, out over the street
		helped(delta)
		return
	if swung >= 0:
		winds(delta)
		return
	var free: bool = hopped > TIMES.shuffle and not taken
	var way := Input.get_axis("left", "right") * (1.0 if me.basis.x.dot(along) > -0.2 else -1.0)
	if wants_up <= 0:
		if free and absf(way) > 0.5:
			shuffle(signf(way))
	elif free or taken: # Space counts whatever other keys the player holds, and also while the hand is still on the way to the next hold (the user)
		wants_up = 0.0
		if not expected():
			pull_up()
		elif not swings_up():
			jerks(0.4)
	if t > 0.3 and by < 0 and Input.is_action_just_pressed("dodge") and below_hand() != "":
		drops()
		return
	if arena.collapse and Input.is_action_just_pressed("dodge"): # on the way down letting go is a way as well (collapse.gd)
		lets_go()
		return
	hunt(delta)

# Your hand slides over the stone, a little at a time.
func tire(delta: float) -> void:
	var fast := (1 + below.size() + float(me.leech != null)) / LASTS
	if by >= 0 or away() or scene >= 0: # a friend has you
		fast = 0.0
	if me.god:
		grip = maxf(grip, 0.3)
	grip = maxf(grip - fast * delta, 0)
	var worn_by := seen_grip - grip
	if slides or worn_by > (lerpf(0.035, 0.075, grip) if grip > LAST else 0.1) or grip <= 0:
		slides = true
		seen_grip = move_toward(seen_grip, grip, delta * 1.4)
		if worn_by > 0.02 and randf() < 0.4:
			crumbs(top(s) + along * randf_range(-0.08, 0.08), 2, off)
		if seen_grip == grip:
			slides = false
			slips(0.35 + (1 - grip) * 0.5 if grip > LAST else 1.7)
	if grip < LOOKS and not looked:
		looked = true
		looks = 0.55 * arena.hud.movement.value
	if grunt <= 0:
		grunt = lerpf(1.6, 3.4, grip) * randf_range(0.8, 1.2)
		arena.play("arm_tight" if grip > 0.45 else "arm_shaking", null, randf_range(0.9, 1.1), lerpf(2, -5, grip))
		struggles = maxf(struggles, 0.25 + 0.6 * (1 - grip))

func slips(much: float) -> void:
	arena.play("hand_skids" if much >= 1 else "hand_creep", null, randf_range(0.87, 1.12), 4 * minf(much, 1))
	drop.speed.y -= 1.1 * much
	me.arms.speed.y -= 0.8 * much
	crumbs(top(s), int(5 + 14 * much), off)

# In the menu, while the others play on: nobody hunts you there, and nothing takes your grip.
func away() -> bool:
	return arena.coop != null and arena.coop.busy

func sent_off() -> void:
	for w: Tread in above + below:
		w.leaves()
	above.clear()
	below.clear()
	taken = null

# Something costs you some of your grip at once.
func loses(much: float) -> void:
	if away() or by >= 0:
		return
	grip = maxf(grip - much, 0.0)
	seen_grip = maxf(seen_grip - much, grip)
	slips(clampf(much * 5, 0.3, 1))

# Grit from the edge, into your eyes.
func crumbs(at: Vector3, many: int, way := Vector3.ZERO, fast := 1.1) -> void:
	var grit = arena.burst(at, Color("8d8578").darkened(randf() * 0.4), many, 0.026)
	grit.shine = 0
	grit.direction = way + Vector3.DOWN * 0.4
	grit.spread = 60
	grit.slowest = 0.2
	grit.fastest = fast
	grit.smallest = 0.3
	grit.life = 1.1

# --- Along the edge ---

func shuffle(way: float) -> void:
	if below.size() > 1 or not holds_at(s + HEAVE * way) or stood_on():
		if hopped > 0.7:
			hopped = 0.0 # the hand can't move along
			hop = Vector2(s, s)
			swing.speed += along * way * 0.7
			arena.play("rim_block")
		return
	hop = Vector2(s, s + HEAVE * way)
	s = hop.y
	hopped = 0.0
	grip = maxf(grip - COSTS.shuffle, 0)
	swing.speed -= along * way * 0.9
	struggles = 0.8
	for l in legs:
		l.speed += along * way * randf_range(0.6, 1.4) + Vector3.UP * 0.5
	me.cooldown = maxf(me.cooldown, TIMES.shuffle * 0.8)
	var c := cell_at(s)
	if stands(c, floor_no):
		me.position = Vector3(foot.x, me.position.y, foot.z) + along * s - off * 0.46
	arena.play("reach_wide")
	me.soon(TIMES.shuffle * 0.75, func() -> void:
		if hangs():
			crumbs(top(s), 8, off)
			drop.speed.y -= 0.8
			arena.play("next_hold"))

# --- Up ---

# Whether a zombie is on the player's hand, or would push the player back down.
func stood_on() -> bool:
	return above.any(func(w: Tread) -> bool: return w.treads_on())

func blocked() -> bool:
	return not below.is_empty() or above.any(func(w: Tread) -> bool: return w.in_the_way())

func pull_up(quick := 1.0) -> bool:
	var at := room() if by < 0 else room(2.0)
	if at == Vector3.INF:
		return false
	if by < 0 and blocked(): # the zombies don't let the player up
		if hopped > 0.6:
			hopped = 0.0
			hop = Vector2(s, s)
			drop.speed.y += 2.2
			struggles = 1.0
			grip = maxf(grip - 0.03, 0)
			arena.play("arm_shaking", null, 1.1)
		return false
	how = "up"
	t = 0.0
	from = eyes
	to = at
	pace_up = quick
	yaw_left = 0.0
	pitch_left = -0.3 - me.camera.rotation.x # onto the stone, and over the stone
	turned = 0.0
	turns_in = 0.62
	drop.speed = Vector3.ZERO
	if by >= 0:
		arena.coop.net.tell("wrist", [by, 3])
	else:
		arena.hud.learn.call("climb")
	arena.play("elbow_up")
	return true

# Whether a zombie waits for the player up there, or won't let the player up: a climbing player would be right in the middle of the zombies (the user).
func expected() -> bool:
	return by < 0 and (blocked() or arena.near(inside(s), SWINGS.far).any(func(e: Node3D) -> bool: return e.health > 0 and e.rising <= 0.6 and e.below <= 0 and not e.lurks and e.frozen <= 0 and not e.parts))

# Both boots against the wall, and off the wall. Whatever the zombies do meanwhile, the player comes up.
func swings_up() -> bool:
	if by >= 0 or room() == Vector3.INF:
		return false
	swung = 0.0
	taken = null
	hopped = 9.0
	grip = maxf(grip - SWINGS.costs, 0.05)
	struggles = 1.0
	for l in legs:
		l.speed += off * 3.6 + Vector3.UP * 1.4
	me.body.speed += Vector3(0, -0.8, 0.6)
	arena.play("vault_push")
	crumbs(eyes - off * 0.3 + Vector3.DOWN * 0.8, 16, off, 3.0)
	return true

# Out over the street on a straight arm, and back, faster.
func winds(delta: float) -> void:
	swung += delta
	grip = maxf(grip, 0.05)
	var u: float = clampf(swung / SWINGS.winds, 0, 1)
	var angle: float = (SWINGS.angle * sin(clampf((u - 0.16) / 0.84, 0, 1) * PI) - 0.14 * sin(clampf(u / 0.3, 0, 1) * PI)) * lerpf(0.55, 1, arena.hud.movement.value)
	eyes = top(s) + (eyes - top(s)).rotated(Vector3.DOWN.cross(off).normalized(), angle)
	if swung - delta < SWINGS.winds * 0.5 and swung >= SWINGS.winds * 0.5: # and now the player's whole weight goes back in
		arena.play("vault_air")
		yaw_left = 0.0 # you look where you like, and nothing turns you (the user). Only not straight up or down any more
		pitch_left = clampf(me.camera.rotation.x, -0.35, 0.2) - me.camera.rotation.x
		turned = 0.0
		turns_in = SWINGS.winds * 0.5 + SWINGS.over * 0.8
	if u >= 1:
		goes_over_enemies()
	else:
		hunt(delta)

# A zombie who stands or lies there gets the player's boots in the face, and goes down past the player. A zombie who hung on the player's leg does as well.
func goes_over_enemies() -> void:
	swung = -1.0
	var at := room()
	if at == Vector3.INF:
		return
	for w: Tread in above.duplicate():
		if absf(w.x - s) < SWINGS.wide and not w.heavy:
			w.booted()
			arena.play("vault_boots", w.pivot)
		else:
			w.struck(0.6)
	for w: Tread in below.duplicate():
		w.drops(off * 3.0 + Vector3.DOWN * 5.0)
	below.clear()
	how = "up"
	vaults = true
	t = 0.0
	from = eyes
	to = at
	pace_up = 1.0
	drop.speed = Vector3.ZERO
	me.rattle(0.6)
	arena.hud.learn.call("swung")
	arena.play("vault_clear")
	crumbs(top(s), 26, off, 2.4)

# Over the stone, legs first, and high enough to see which zombies wait there. From there the player falls among the zombies (flight.gd).
func vault_over(delta: float) -> void:
	var u: float = clampf(t / SWINGS.over, 0, 1)
	var above_you: Dictionary = arena.ray(to + Vector3.UP * 1.5, to + Vector3.UP * (me.EYES + SWINGS.lifts + higher + 0.4), Arena.SOLID | Arena.ROOF)
	var lifts: float = SWINGS.lifts + higher if not above_you else 0.3 # through a window
	var home: Vector3 = to + Vector3.UP * (me.EYES + lifts)
	eyes = from.bezier_interpolate(top(s) + off * 0.8 + Vector3.UP * 0.35, top(s) + off * 0.25 + Vector3.UP * minf(1.3, lifts + 0.4), home, u)
	roll = sin(u * PI) * 0.2 * arena.hud.movement.value
	struggles = 0.0
	for l in legs:
		l.speed += (Vector3.UP * 34 - off * 40) * delta
	if u > 0.6 and me.limbs.place.is_valid():
		me.limbs.lets_go()
	if u < 1:
		return
	vaults = false
	var there := to
	var far: float = 0.6
	var way := -off
	var sight := (-me.basis.z * Vector3(1, 0, 1)).normalized()
	for to_there: Vector3 in [sight, -off] if sight.dot(-off) > 0.35 else [-off]: # where the player looks, as far as the look points back in
		for d: float in SWINGS.into:
			if far == 0.6 and range(1, int(d / 0.4) + 2).all(func(k: int) -> bool: return stands(Vector2i(floori((there.x + to_there.x * k * 0.4) / Arena.CELL), floori((there.z + to_there.z * k * 0.4) / Arena.CELL)), floor_no)):
				far = d
				way = to_there
	me.position = there + Vector3.UP * lifts
	ends()
	steady = STEADY
	if not me.flight.begins("leaps"):
		me.position = there + Vector3.UP * 0.02
		return
	me.flight.by = -1
	me.flight.clears = true
	var up: float = SWINGS.up if lifts > 0.5 else 1.4
	me.velocity = way * far / ((up + sqrt(up * up + 2 * me.flight.GRAVITY * lifts)) / me.flight.GRAVITY) + Vector3.UP * up
	me.safe = maxf(me.safe, 1.0)
	me.flight.keeps_looking()

# An elbow over the edge, a knee, and you roll onto the roof.
func rise(delta: float) -> void:
	if vaults:
		vault_over(delta)
		return
	t += delta * (pace_up - 1)
	var u := clampf(t / TIMES.up, 0, 1)
	for w: Tread in above.duplicate():
		if by < 0 and u < 0.45 and w.in_the_way():
			how = "hangs"
			t = 0.0
			jerks(0.6)
			return
	var e := lerpf(0, 0.4, smoothstep(0, 0.34, u)) + 0.06 * smoothstep(0.34, 0.5, u) + 0.54 * smoothstep(0.5, 1, u)
	var home: Vector3 = to + Vector3.UP * me.EYES
	var rail := 0.8 if high < 0.6 else 0.0 # and you go over that
	eyes = from.bezier_interpolate(top(s) + off * 0.42 + Vector3.UP * (0.5 + rail), top(s) - off * 0.25 + Vector3.UP * (0.62 + rail), home, e)
	roll = sin(u * PI) * -0.12
	struggles = 1.0 - u
	for when: Array in [[0.34, "knee_over"], [0.52, "arm_tight"], [0.94, "safe_boots"]]:
		if t / TIMES.up >= when[0] and (t - delta * pace_up) / TIMES.up < when[0]:
			arena.play(when[1], null, 1.05)
			crumbs(top(s), 10, off)
			me.body.speed.y -= 0.7
	if u > 0.7 and me.limbs.place.is_valid():
		me.limbs.lets_go()
	if u >= 1:
		me.position = to + Vector3.UP * 0.02
		ends()
		steady = STEADY
		me.body.speed.y -= 1.2
		me.safe = maxf(me.safe, 1.6)
		if arena.near(me.position, SWINGS.far).any(func(e: Node3D) -> bool: return e.health > 0): # the zombies came while the player climbed, or a friend pulled the player up among the zombies
			me.flight.gives_way(me.position)

# You're on your feet, or somewhere else altogether.
func ends() -> void:
	if is_instance_valid(draught):
		arena.hush(draught)
		draught = null
	how = ""
	higher = 0.0
	if me.hook.mood:
		me.hook.gone()
	swung = -1.0
	vaults = false
	me.last.sunk = 0.0 # wherever you are now, that rope isn't there
	me.last.sinks_at = 0.0
	me.last.pullers.clear()
	roll = 0.0
	nod = 0.0
	yaw_left = 0.0
	leave_enemies()
	me.collision_layer = Arena.PLAYER
	me.collision_mask = me.MEETS
	me.velocity = Vector3.ZERO
	left_at = Vector3.ZERO
	me.limbs.lets_go()
	if patch:
		patch.hide()
		skin.hide()
		glow.hide()
	me.holds.end("edge")
	me.head.position = Vector3.UP * me.EYES
	me.in_air = 0.0
	jumped = false
	paid()

# What the zombies who went past the player were worth, now that the player can count the money.
func paid() -> void:
	var much := owed
	owed = 0
	if much:
		arena.earn(much)

func leave_enemies() -> void:
	sent_off()
	by = -1
	asked = -1

# For holds.gd: something stronger has the player, or the game is over.
func let_go() -> void:
	if how in ["", "falls"]:
		return
	var at := room(3.0)
	if arena.level == level:
		me.position = (at if at != Vector3.INF else arena.cell_center(cell_at(s).x, cell_at(s).y) + Vector3.UP * inside(s).y) + Vector3.UP * 0.02
	ends()

# --- Down ---

# What is under the player's hand: a walkway of this floor, the floor below at the bottom of a shaft, or only the street. The user: inside
# the tower the player must be able to let go and fall, on the outside never. With friends only onto a walkway, because floors change for
# everybody together.
func below_hand() -> String:
	if under_at.is_finite() and under_at.distance_to(top(s)) < 0.3:
		return under
	under_at = top(s)
	under = ""
	if arena.collapse or arena.crane or arena.over:
		return under
	if arena.rig and arena.rig.is_well(cell_at(s) + side): # the drill goes down through the whole tower
		under = "" if arena.coop else "well"
		return under
	if not in_shaft(cell_at(s) + side):
		return under
	if arena.ray(top(s) + off * 0.6, top(s) + off * 0.6 + Vector3.DOWN * (Arena.Rig.HIGH * 2 + 1), Arena.SOLID):
		under = "deck"
	elif arena.wave > 1 and not arena.coop:
		under = "floor"
	return under

# Whether that empty cell is a hole with floor all around, and not the air beside the tower.
func in_shaft(from_cell: Vector2i) -> bool:
	if arena.rig and arena.rig.is_well(from_cell):
		return false
	var seen := {from_cell: true}
	var next: Array[Vector2i] = [from_cell]
	while next:
		var c: Vector2i = next.pop_back()
		var what: String = arena.map.get(c, " ")
		if what == Arena.Goals.Bridge.ON or what == " " and not arena.area.has_point(c): # under the bridge of offices is the street
			return false
		if what != " ":
			continue
		for way: Vector2i in Arena.Floors.WAYS:
			if c + way not in seen:
				seen[c + way] = true
				next.append(c + way)
	return true

# The player lets go on purpose.
func drops() -> void:
	if me.last.adrift(): # there's no floor below to land on
		lets_go()
		return
	crumbs(top(s), 14, off, 2.0)
	arena.play("palm_free")
	if below_hand() in ["floor", "well"]:
		arena.play("well_fall" if below_hand() == "well" else "shaft_draft")
		chosen = true
		me.last.falls_from(self)
		leave_enemies()
		how = "falls"
		t = 0.0
		from = eyes
		pitch_left = clampf(-0.9 - me.camera.rotation.x, -1.2, 0.4) # down, where the player is going
		yaw_left = 0.0
		turned = 0.0
		return
	var at: Vector3 = eyes - Vector3.UP * me.EYES
	var out := off
	ends()
	me.position = at
	me.velocity = out * 0.6 + Vector3.DOWN * 1.5
	yours()
	lands = true

# The player's hand comes off the stone. The long fall belongs to last.gd (`falls_from`). Only when last.gd doesn't take the fall, the fall is short and dark, and
# the player comes to by the stairs, badly hurt.
func lets_go() -> void:
	if me.last.catches_rope(self):
		return
	var last: bool = me.last.falls_from(self)
	leave_enemies()
	how = "falls"
	t = 0.0
	from = eyes
	pitch_left = clampf(1.15 - me.camera.rotation.x, -0.2, 2.0)
	yaw_left = 0.0
	turned = 0.0
	falls_long = TIMES.falls
	me.hook.spare = 0.0
	me.hook.begins()
	crumbs(top(s), 30, off, 2.5)
	if me.last.doomed and why == "heaved":
		arena.play("coat_release")
	else:
		arena.play("glove_off", null, 1.15)
	arena.play_for_all("air_lost", eyes)
	if last:
		return
	if not friends() and me.health <= FELL and not me.god and not arena.collapse: # what becomes of you there is up to the tower (collapse.gd)
		me.health = 0
		me.done_for(inside(s)) # and you fall on, all the way (grave.gd)

# Out of the iron coffin, which falls past that edge (overboard.gd): the player falls on alone, from there and that fast. Only the hook saves the player now.
func comes_out(e: Dictionary, here: Vector3, fast: Vector3) -> void:
	goes(e, "coffin")
	var long: bool = me.last.falls_from(self)
	how = "falls"
	t = 0.0
	eyes = here
	eyes_was = here
	from = here
	pitch_left = clampf(0.5 - me.camera.rotation.x, -1.0, 1.0)
	yaw_left = 0.0
	turned = 0.0
	falls_long = TIMES.falls + 1.6 # time for two chances, with friends too
	if long:
		me.last.speed = fast
	me.hook.begins()

# The wings carry the player no longer, out there past that edge (wings.gd): the player falls on from there, that fast. near: with friends, whether the window cleaner's cradle
# still catches the player.
func comes_down(e: Dictionary, here: Vector3, fast: Vector3, near: bool) -> void:
	if not goes(e, "wings"):
		return
	if near and me.last.catches_rope(self):
		me.last.sunk = clampf(top(s).y - here.y, 0.01, me.last.CRADLE * 0.9)
		return
	var long: bool = me.last.falls_from(self)
	me.last.spent = friends() # nobody up there can reach the player any more
	leave_enemies()
	how = "falls"
	t = 0.0
	eyes = here
	eyes_was = here
	from = here
	yaw_left = 0.0
	pitch_left = 0.0
	turned = 0.0
	falls_long = TIMES.falls
	me.hook.spare = 0.0
	me.hook.begins()
	arena.play_for_all("air_lost", eyes)
	if long:
		me.last.speed = fast

func friends() -> bool:
	return arena.coop != null and not arena.coop.net.others().is_empty()

func fall(delta: float) -> void:
	if arena.ropes.line.step(delta) or me.hook.step(delta):
		return
	if me.last.how == "falls":
		me.last.fall(delta)
		return
	me.safe = maxf(me.safe, 0.5)
	var gone := smoothstep(0, 1.4, t)
	eyes = from + off * (0.9 * gone + 1.1 * t) + Vector3.DOWN * (minf(8.5 * t * t, 29) + 18 * maxf(t - TIMES.falls, 0))
	roll = 0.4 * gone * spins
	struggles = 1.0
	if t > 0.5 and t - delta <= 0.5: # the hand gets smaller, and then the player turns over and sees the street coming
		yaw_left = angle_difference(me.rotation.y, atan2(-off.x, -off.z)) + spins * 0.4
		pitch_left = -1.12 - me.camera.rotation.x
		turned = 0.0
	me.fall.lids = 1 - smoothstep(falls_long - 0.35, falls_long - 0.08, t) if not arena.over else 1.0
	if t < falls_long or arena.over:
		return
	wakes(me.health if me.god else 0 if me.last.cast_off else me.health - FELL)

# The fall is over, and the player comes to by the stairs.
func wakes(left: int) -> void:
	if me.last.how == "falls":
		me.last.hauled_out()
	me.last.cast_off = false
	var over: Vector3 = inside(s) # where the player went over
	ends()
	me.position = arena.by_stairs(0, 1.5) + Vector3.UP * (arena.level.position.y + 0.05) if not (arena.lift and arena.lift.rides()) else arena.lift.catches()
	me.fall.comes_to()
	if left <= 0 or me.last.spent:
		me.health = 0
		if me.last.friends() and arena.is_roof(over): # an iron coffin takes the edge along
			me.position = over # the gun lies there (soul.gd)
		me.last.lies_there(true)
	else:
		me.health = left
		arena.play("wake_stone")

# --- Where all of that puts you ---

# After the player's head and gun have moved, so everything else about head and gun stays unchanged.
func pose() -> void:
	if helping:
		helping.pose()
	if how == "":
		return
	var much: float = arena.hud.movement.value
	me.head.position = me.basis.inverse() * (eyes - me.position)
	me.head.rotation.z += roll * much
	me.head.rotation.x = clampf(me.head.rotation.x + nod * lerpf(0.35, 1, much), -1.5 - me.camera.rotation.x, 1.5 - me.camera.rotation.x)
	var hooks := sin(clampf(hopped / TIMES.shuffle, 0, 1) * PI) if hop.x != hop.y else 0.0 # your other arm holds you meanwhile
	if how == "up":
		hooks = maxf(hooks, sin(clampf(t / TIMES.up, 0, 1) * PI) * 0.8)
	if hooks > 0:
		me.gun.position += Vector3(-0.02, 0.05, 0.06) * hooks
		me.gun.rotate_object_local(Vector3.RIGHT, 0.7 * hooks)
		me.gun.rotate_object_local(Vector3.BACK, 0.4 * hooks)
	if how in ["hangs", "up"]:
		clear_of_wall()
		if scene > SCENE.hand: # the player's stomach drops
			me.camera.fov += 13 * sin(clampf((scene - SCENE.hand) / (SCENE.up - SCENE.hand), 0, 1) * PI) * much
	else: # your stomach
		me.camera.fov += 11 * (sin(clampf(t / TIMES.over, 0, 1) * PI) if how == "over" else smoothstep(0, 1.2, t)) * much

# The stone is right before the player, so the player's gun can't point at the stone: the gun goes up along the wall, and out of the wall.
func clear_of_wall() -> void:
	var view: Basis = me.basis * Basis.from_euler(me.head.rotation) * me.camera.basis
	var grip_at: Vector3 = eyes + view * me.gun.position
	var rim := top(s)
	if grip_at.y > rim.y + 0.05:
		return
	var gap := (grip_at - rim).dot(off)
	grip_at += off * maxf(0.13 - gap, 0)
	gap = maxf(gap, 0.13)
	var long: float = 0.65 * absf(me.weapon().stats.muzzle) + 0.06
	var way: Vector3 = -(view * me.gun.basis).z.normalized()
	if -way.dot(off) * long > gap and grip_at.y + way.y * long < rim.y + 0.04 and me.weapon().stats.get("mode") != "swing":
		var aside := clampf(way.dot(along), -0.8, 0.8)
		var up := -off * gap / long + along * aside
		up += Vector3.UP * sqrt(maxf(1 - up.length_squared(), 0.0))
		me.gun.basis = view.inverse() * Basis(Quaternion(way, up.normalized())) * view * me.gun.basis
	me.gun.position = view.inverse() * (grip_at - eyes)

# The player's eyes are on the hand and the stone, whether the player wants that or not. much: how far the eyes go there now, 0-1.
# higher: and how far above the hand the player looks, in radians.
func faces_hand(much: float, higher := 0.08) -> void:
	var to: Vector3 = glove().origin - me.camera.global_position
	me.camera.rotation.x = clampf(lerpf(me.camera.rotation.x, atan2(to.y, maxf(-to.dot(off), 0.12)) + higher, much), -1.5, 1.5)

func looks_up(delta: float) -> void:
	levels -= delta
	me.camera.rotation.x = move_toward(me.camera.rotation.x, maxf(me.camera.rotation.x, -0.1), delta * 2.2)

# Every frame: the arm turns the player, and the player's eyes are on the way.
func show(part: float, delta: float) -> void:
	if how == "over":
		if t > TIMES.turns and turned < 1:
			var was := smoothstep(0, 1, turned)
			turned = minf(turned + delta / (TIMES.catches - TIMES.turns), 1)
			var turn := smoothstep(0, 1, turned) - was
			me.rotate_y(yaw_left * turn)
			faces_hand(turn / maxf(1 - was, 0.001))
		elif turned >= 1:
			faces_hand(1 - exp(-delta * 16))
	elif scene >= 0 and how == "hangs":
		scene += delta * (1.0 if scenes < 2 else SCENE.again)
		if scene < SCENE.hand:
			faces_hand(1 - exp(-delta * 18))
		elif scene < SCENE.down: # past the boots, all the way down to the street
			me.camera.rotation.x = lerpf(me.camera.rotation.x, lerpf(0.0, SCENE.pitch, arena.hud.movement.value) - me.head.rotation.x, 1 - exp(-delta * (11.0 if scenes < 2 else 17.0)))
		elif scene < SCENE.up: # and up again, to where the enemies come from
			faces_hand(1 - exp(-delta * (11.0 if scenes < 2 else 17.0)), 0.3)
		else:
			scene = -1.0
			looks = 0.0
	elif looks > 0 and how == "hangs":
		looks -= delta
		var much := 1 - exp(-delta * (14.0 if not looked else 8.0))
		if looked:
			me.rotate_y(angle_difference(me.rotation.y, atan2(off.x, off.z)) * much)
		if by < 0:
			faces_hand(much, 0.08 if looked else 0.32 * smoothstep(0.4, 0.1, looks)) # then to who comes
		else: # and to the friend who has the player by the hand
			var face: Vector3 = arena.coop.mates[by].parts[-1].global_position - me.camera.global_position if arena.coop.mates.has(by) else Vector3.UP
			me.camera.rotation.x = lerpf(me.camera.rotation.x, clampf(asin(clampf(face.normalized().y, -1, 1)), -0.2, 1.2), much)
	elif turned < 1:
		var before := smoothstep(0, 1, turned)
		turned = minf(turned + delta / turns_in, 1)
		if how == "up" and not vaults and turned == 1 and pitch_left < 0: # and up again
			pitch_left = 0.25
			turned = 0.0
		var now := smoothstep(0, 1, turned) - before
		me.rotate_y(yaw_left * now)
		me.camera.rotation.x = clampf(me.camera.rotation.x + pitch_left * now, -1.5, 1.5)
	me.head.position = me.basis.inverse() * (eyes_was.lerp(eyes, part) - me.position)
	glow.global_position = eyes + off * 0.3 + Vector3.DOWN * 0.45

# --- Your hand ---

func glove() -> Transform3D:
	return hand_was.interpolate_with(hand, clampf(Engine.get_physics_interpolation_fraction(), 0, 1)) if not Engine.is_in_physics_frame() else hand

# Round the rim of the stone, deep at first, and only just hooked over the rim when the hand has nearly slid off: then the hand is turned sideways, with
# half of the hand over nothing. The arm trembles, not what the player sees. in_by: how far in the hand is while the hand still slides.
func on_stone(at: float, in_by := 0.0) -> Transform3D:
	var e := smoothstep(0, 1, seen_grip)
	var last := spent()
	var load := (0.25 + 0.75 * (1 - grip)) * (1.6 if shot < 0.4 else 1.0) + 0.5 * below.size() + 1.4 * last
	var shaking := sin(t * 61) * 0.6 + sin(t * 47 + 1) * 0.5 + randfn(0, 0.3)
	var up := lerpf(lerpf(1.2, 0.5, e), 0.1, smoothstep(0, 0.08, in_by)) # how steeply the hand points
	var way := -off * cos(up) + Vector3.UP * sin(up)
	var out := off * sin(up) + Vector3.UP * cos(up) # the back of the hand
	var on: Transform3D = me.limbs.facing_point(top(at) + way * lerpf(-0.05, 0.035, e) + out * 0.02 - off * in_by + (off * 0.025 + Vector3.DOWN * 0.05) * last + along * shaking * 0.0028 * load, -out, way)
	on.basis = Basis(off, 0.16 + shaking * 0.035 * load) * Basis(out, -1.1 * last) * on.basis
	return on

# Your wrist comes out of your sleeve when your hand hardly holds any more.
func show_wrist(sleeve: MeshInstance3D, wrist: Vector3) -> void:
	var by := 0.075 * smoothstep(0.05, 0.75, spent())
	skin.visible = by > 0.002
	var way := sleeve.global_basis.z.normalized()
	skin.global_transform = Transform3D(sleeve.global_basis.orthonormalized(), wrist - way * 0.05)
	sleeve.global_position -= way * by

func reach_for(delta: float) -> Transform3D:
	if me.last.sunk > 0:
		return me.last.on_the_rope()
	var on := on_stone(s)
	match how:
		"over": # the hand gropes about in front of the player, and then the hand comes down on the stone
			var u := smoothstep(0.26, TIMES.catches, t)
			var open: Transform3D = me.camera.global_transform * Transform3D(Basis.from_euler(Vector3(0.9 + sin(t * 19) * 0.25, 0.25, 0.3)), Vector3(-0.17 + sin(t * 13) * 0.05, 0.03 + sin(t * 17) * 0.04, -0.46))
			var there := on_stone(s, skids())
			there = open.interpolate_with(there, u)
			there.origin += Vector3.UP * 0.12 * sin(u * PI)
			return there
		"falls": # the hand reaches for the player
			if me.last.how == "falls":
				return me.last.palm()
			return me.camera.global_transform * Transform3D(Basis.from_euler(Vector3(0.9, 0.1, 0.1 + sin(t * 9) * 0.1)), Vector3(-0.14, 0.06 + sin(t * 7) * 0.02, -0.5))
	me.limbs.grips = by >= 0 or taken != null and taken.t > 0.06 and taken.t < Tread.PULL.sits # a fist round whatever that is
	if taken and is_instance_valid(taken.e): # the player sees the hand before the next step, and the zombie may have gone in the last step
		return taken.where_my_hand_is(on)
	if by >= 0:
		return hand.interpolate_with(clasp(), 1 - exp(-delta * 16))
	if hop.x != hop.y and hopped < TIMES.shuffle:
		var u := clampf(hopped / TIMES.shuffle, 0, 1)
		var there := on_stone(hand_now())
		there.origin += Vector3.UP * sin(clampf(inverse_lerp(0.05, 0.85, u), 0, 1) * PI) * 0.13
		return there
	return on

# --- The player's legs, with 120 metres under the legs ---

func hips() -> Vector3:
	return eyes + me.basis * Vector3(0, 0, 0.17 + 0.2 * smoothstep(0.3, 1.2, -me.camera.rotation.x)) + Vector3.DOWN * HIPS

# feet: from limbs.gd. The feet hang behind whatever the rest of the player does, and climb the air when the player pulls.
func dangle(feet: Array[Dictionary], delta: float) -> void:
	var moved := (eyes - eyes_was) / delta
	var turn: Basis = Basis(Vector3.UP, me.limbs.facing)
	for i in 2:
		var f := feet[i]
		var l = legs[i]
		l.speed -= (moved * 0.55).limit_length(4) * delta * 9
		l.step(Vector3.ZERO, delta)
		l.at = l.at.limit_length(0.42)
		var one := 1.0 - i * 2
		var climbs := sin(t * 7.3 + i * PI) * struggles
		var rest := Vector3(one * 0.1, -0.83 + 0.2 * maxf(climbs, 0) + 0.03 * i, -0.12 + 0.16 * i - 0.2 * maxf(climbs, 0))
		rest += Vector3(sin(t * 1.1 + i) * 0.03, 0, sin(t * 1.4 + i * 2) * 0.05)
		if below and i == 1: # the zombie hangs on that leg
			rest = Vector3(-0.07, -0.845, -0.02)
			l.at *= 0.5
		if i == 0 and kicked < 0.42: # up, and down on the zombie who hangs there
			var up := sin(clampf(kicked / 0.16, 0, 1) * PI * 0.5) * (1 - smoothstep(0.16, 0.23, kicked))
			rest = rest.lerp(Vector3(-0.02, -0.42, -0.24), up).lerp(Vector3(-0.09, -0.86, -0.1), smoothstep(0.15, 0.23, kicked) * (1 - smoothstep(0.3, 0.42, kicked)))
		f.was = f.at
		f.at = hips() + turn * rest + l.at + Vector3.DOWN * 0.08
		f.down = false
		f.t = 1.0
		f.from = f.at - me.position
		f.tip = lerpf(f.tip, -0.65 + 0.3 * climbs, 1 - exp(-delta * 9))
		f.yaw = me.limbs.facing - one * 0.1

# --- The zombies ---

# Zombies come to the player: at most two up on the stone and two bent over the stone, so the player can still see which zombie does what.
func hunt(delta: float) -> void:
	for all in [above, below]:
		for w: Tread in all.duplicate():
			if not w.still():
				all.erase(w)
	from_below()
	look_again -= delta
	if look_again > 0 or quiet > 0 or by >= 0 or away():
		return
	look_again = 0.15
	var near: Array = arena.near(me.position, 2.2).filter(func(e: Node3D) -> bool: return Tread.can(e, self))
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(me.position) < b.position.distance_squared_to(me.position))
	for e: Node3D in near:
		var spot := Tread.spot_for(e, self)
		if spot:
			above.append(Tread.new(self, e, spot.x, spot.stands))
			return # one at a time

# Zombies who climb up the outside of the tower while the player is there (`below` in enemy.gd) find the player too: some come right up at the player's boots.
func from_below() -> void:
	if below.size() > 1 or by >= 0 or away() or Engine.get_physics_frames() % 3:
		return
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		if e.below > 0 and e.below < 2.7 and e.health > 0 and e.lives_here() and not e.clutch and not e.crawling and not (e.armless(3) or e.armless(5)) and e.vaults.dot(off) > 0.5 and absf((e.position - foot).dot(along) - eyes_along()) < 0.8:
			var w := Tread.new(self, e, s, false)
			below.append(w)
			w.takes_your_leg()
			return

# Where a climbing zombie begins: [where the zombie would come down on the roof, which way is out].
func way_up() -> Array:
	return [inside(s + randf_range(-0.1, 0.4)) + off * 0.1, off]

# The zombie F would bring down: the zombie on one leg or off balance, nearest the player's hand, or else a zombie who hangs over the stone.
# sure: false for zombies who stand too firmly for that.
func in_reach(sure := true) -> Tread:
	if me.last.sunk > 0:
		return null
	var best: Tread
	var least := INF
	for w: Tread in above:
		var far := absf(w.x - s) + (0.0 if w.stands else 0.5)
		if (w.can_be_pulled() if sure else w.is_near()) and far < least:
			best = w
			least = far
	return best

# F. If the zombie stands on both feet, F only makes the zombie sway, and the player's hand has been off the stone for nothing.
func use() -> void:
	if not hangs() or me.leech or taken or by >= 0 or hopped < TIMES.shuffle:
		return
	var w := in_reach()
	var comes := w != null
	if not comes:
		w = in_reach(false)
	if not w:
		return
	taken = w
	if comes:
		above.erase(w)
		grip = maxf(grip - (COSTS.ankle if w.stands else COSTS.arm), 0.02)
		w.pulled()
		arena.hud.learn.call("ankle" if w.stands else "arm")
	else:
		grip = maxf(grip - COSTS.tug, 0.02)
		w.tugs()

# V: the player's boot, into the zombie who hangs on the player's leg, or the player's gun, against the shins of the zombie who stands over the player.
func hit() -> bool:
	if me.last.how == "falls":
		me.last.kicks()
		return true
	if not hangs() or kicked < 0.45 or me.leech:
		return true
	if below:
		kicked = 0.0
		struggles = 0.6
		arena.hud.learn.call("boots off")
		arena.play("boot_arc", null, 0.64)
		me.soon(0.2, func() -> void:
			if hangs() and below:
				below[0].kicked())
		return true
	if me.weapon().has("away") or me.blow < me.blows.MELEE.delay:
		return true
	kicked = 0.43 # nothing for your boot to do
	me.reloading = 0
	me.blow = 0
	me.swing = 1.0
	me.cooldown = maxf(me.cooldown, me.blows.MELEE.delay * 0.8)
	swing.speed += off * 0.5
	arena.play("stock_arc")
	me.soon(me.blows.MELEE.lands, func() -> void:
		if not hangs():
			return
		var w := in_reach(false)
		if w:
			w.struck(0.55 if not w.heavy else 0.3)
			arena.play("steel_shin", w.pivot)
			me.kick.speed += Vector3(-1.5, 0.6, 1.2)
		drop.speed.y -= 0.6)
	return true

# Where along the edge your face is.
func eyes_along() -> float:
	return (eyes - foot).dot(along)

# An enemy hits the player. Returns what's left of the damage.
func takes(damage: int, at: Vector3) -> int:
	if how in ["over", "falls"]:
		return damage if how == "over" and t < 0.03 else 0 # what threw you over hurts as well
	if me.last.sunk > 0:
		return 0
	if own:
		return damage
	var attackers: Array = arena.near(at, 0.6)
	var inside_edge := (at - top(s)).dot(off) < 0.1
	if attackers.any(func(e: Node3D) -> bool: return e.slams) or not attackers and inside_edge and damage > 20: # the stone jumps under the player's hand, but the player can't see which enemy hit the stone, so the blow doesn't hurt
		loses(COSTS.blow)
		jerks(0.6)
		return 0
	if inside_edge and (attackers and not attackers[0].kind in ["crow", "gargoyle"] or not attackers): # the zombies hit where the player stood
		return 0
	loses(COSTS.claw)
	return damage

# A zombie over the player has hit the player. where: the hand the zombie stamped on, or the player's face.
func hit_by(w: Tread, damage: int, costs: float) -> void:
	if away():
		return
	own = true
	me.hurt(damage, w.e.position)
	own = false
	if hangs():
		loses(costs)

# The fire of a KABOOM goes over the player's head, and takes everybody up there along.
func rolls_over(way: Vector3) -> void:
	me.shake = 2.0
	swing.speed += way * FLAT * 1.5
	drop.speed.y -= 2.0
	me.neck.speed += Vector3(1.5, randf_range(-1, 1), randf_range(-1.5, 1.5))
	struggles = 1.0
	crumbs(top(s), 40, off, 4.0)
	loses(0.06)

# A parasite, with the only hand the player has left: the player rips the parasite off and the parasite is gone.
func tears_off(leech: Node3D) -> void:
	leech.slip()
	var aside: Vector3 = me.camera.global_basis.x * [-1.0, 1.0].pick_random()
	leech.position = me.camera.global_position - me.camera.global_basis.z * 0.45 + aside * 0.15 + Vector3.DOWN * 0.3
	leech.velocity = aside * 3.4 + off * 2.4 + Vector3.UP * 3.4 # the player sees the parasite go, turning over
	leech.collision_mask = 0
	arena.play("leech_cast", leech.position, 1.0, 0, leech)
	swing.speed -= off * 0.4

# --- For holds.gd ---

# Only until the player has done the action a few times: down there the player needs to see. And never what the player can't do right now.
func says() -> String:
	if how == "falls" and arena.ropes.line.mood:
		return arena.ropes.line.says()
	if how == "falls" and me.hook.busy():
		return me.hook.says()
	if me.last.how == "falls":
		return me.last.says()
	if not hangs() or me.leech or taken or looks > 0 and not looked or scene >= 0 and scene < SCENE.down:
		return ""
	if by >= 0:
		return arena.coop.name_of(by) + " has you"
	if arena.collapse and arena.wave > 1:
		return "[C] Let go: there's a floor under you"
	if me.last.sunk > 0:
		return "Hold on. A friend has to haul you up"
	if swung >= 0:
		return ""
	if untold("swung") and expected() and room() != Vector3.INF:
		return "[SPACE] Swing up over the enemies"
	if below:
		return "[V] Kick the enemy off" if untold("boots off") else ""
	var w := in_reach()
	if w and untold("ankle" if w.stands else "arm"):
		return w.offer()
	for one: Tread in above:
		if one.warns() and untold(one.warns()):
			return {boot = "[A / D] Move your hand", acid = "[A / D] Get out from under the enemy"}[one.warns()]
	if not w and since_scene < SCENE.prompt and expected() and room() != Vector3.INF: # nothing is more urgent, so say the way up again
		return "[SPACE] Swing up over the enemies"
	if blocked() or w or not untold("climb") and since_scene > SCENE.prompt:
		return down_there()
	return "[SPACE] Pull yourself up" if room() != Vector3.INF else "[A / D] There's no way up here"

func untold(what: String) -> bool:
	return arena.hud.learnt(what) < TEACHES

# The same way out for the paper tag.
func down_there() -> String:
	return {deck = "[C] Let go: a walkway is under you", floor = "[C] Let go: the next floor is under you", well = "[C] Let go: the shaft has no bottom"}.get(below_hand(), "")

func more() -> Array:
	if below_hand() != "" and says() != down_there():
		return [down_there()]
	return ["Or shoot the enemy who stands there"] if above.any(func(w: Tread) -> bool: return w.warns() == "boot") and not in_reach() else []

# --- A friend's hand ---

# The player's hand is off the stone, and up to the friend's hand: out over the street, so the friend sees the player's face, and the player sees the friend's face.
func clasp() -> Transform3D:
	var at := top(s) + Vector3.UP * 0.08 + off * 0.2
	return Transform3D(Basis.looking_at((Vector3.UP - off * 0.25).normalized(), -off), at)

# Where the wrist is, for the friend who has the player by the wrist.
func wrist_for(m: Node3D) -> Variant:
	if me.last.sunk > 0 or by < 0 or not arena.coop or arena.coop.mates.get(by) != m or by_for < 0.12:
		return null
	return me.limbs.arms[1][1].global_transform.orthonormalized() * Vector3(0, 0, me.limbs.FORE * 0.3)

# what: 1 the friend reaches for the wrist, 0 the friend lets go of the player, 2 something tore the friend away, 5 the friend's hand is opening. While the player is still on the way the friend has to wait,
# and the friend is told (4) that the player's game knows about the friend, or the friend would stand there holding a hand that isn't there.
func wrist(who: int, what: int) -> void:
	if what == 5:
		if by == who and hangs():
			jerks(0.7)
			arena.play("grip_opens")
			arena.play("arm_shaking", null, 1.1)
		return
	if what == 1 and by < 0 and how in ["over", "hangs", "up"]:
		arena.coop.net.tell("wrist", [who, 4])
	elif what != 1 and asked == who:
		asked = -1
	match what:
		1:
			if how == "over":
				asked = who
			elif by < 0 and how in ["hangs", "up"]:
				asked = -1
				by = who
				by_for = 0.0
				if how == "up":
					pace_up = maxf(pace_up, 2.2)
					arena.coop.net.tell("wrist", [by, 3])
					return
				for w: Tread in above: # the zombies turn on the friend who has the player
					w.leaves()
				above.clear()
				taken = null
				looks = 0.6
				looked = true
				arena.play("wrist_lock")
				jerks(0.35)
		0:
			if by == who and how in ["hangs", "up"]:
				arena.hud.announce("%s LET GO\nof you" % arena.coop.name_of(who))
				lets_go()
		2:
			if by == who and hangs():
				by = -1
				grip = maxf(grip, 0.35)
				seen_grip = grip
				catches()
				jerks(0.8)

func helped(delta: float) -> void:
	by_for += delta
	var m = arena.coop.mates.get(by) if arena.coop else null
	if not m or m.down or not m.visible:
		wrist(by, 2)
	elif by_for > HOLDS and me.is_physics_processing():
		pull_up(3.0)
