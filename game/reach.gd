extends RefCounted
# The player's left arm in the mystery box, up to the shoulder, while the right hand shoots and the player looks anywhere. Hold F and the arm goes
# deeper. Let go and the hand comes out, with whatever is against the hand at that moment (dark.gd), or with nothing. There's no more to learn
# (the user didn't understand two ways out): so with something alive against the hand the player doesn't let go until the creature has moved on, and when
# the creature holds a breath the player lets go, at once. S and a dodge get the player out empty as well, whatever is there, but the player isn't told.
# You never see what's in there: `feel` moves your arm, always the same way for the same thing.
#
# how: "" nothing, "in" the hole, "out" again with whatever you have, "bitten": something in there has your hand, and you tear yourself
# loose as from a parasite, or "tug": the creature has the other end of the gun the player is dragging out. What the player drags out hangs on the left hand for
# a second (`got`), and then belongs to the player. A zombie's arm that came out with the player's arm stays there until the player shoots or knocks the zombie's arm off, and climbs
# towards your throat.
#
# The deeper the player is, the longer the player's arm takes to come out (`takes`), and the creature only holds a breath for so long (dark.gd).
#
# Your shoulder is where your arm is, and your head goes round that: `lay` says where your eyes are then, for every frame. When you look
# along the wall you lean back, so that your arm is in the picture (`seat`), and whatever is against your hand moves all of you
# (`moves`, `tips`): with both eyes on the enemies who come, the player knows from the movement what is against the hand.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const Guns := preload("res://game/guns.gd")
const Kit := preload("res://game/kit.gd")
const Bodies := preload("res://game/bodies.gd")
const Hole := preload("res://game/hole.gd")
const Dark := preload("res://game/dark.gd")
const Club := preload("res://game/club.gd")
const KNEELS := 0.3 # seconds until you're down there
const FINDS := 0.42 # and until your hand has found the hole
const FULL := 4.6 # until you're in up to the shoulder, if nothing stops you
const WAY_OUT := [0.2, 0.62] # seconds until the player's arm is out again, from the rim and from as deep as the arm goes
const SHALLOW := 0.05 # that deep the arm isn't in there yet
const SOCKET := Vector3(-0.19, -0.25, 0.12) # the player's left shoulder, as the player's eyes see the shoulder (limbs.gd)
const BESIDE := Vector3(-0.23, -0.2, -0.45) # and there the shoulder is when the player looks along the wall: in front of the player, or the player would never see the arm
const NEAR := 0.2 # the player's eyes never come nearer to the wood than that, unless something slams the player against the wood
const TURNS := {middle = -1.3, wide = 1.95} # which way the player can look, in radians, from facing the box: the whole floor and a bit of the wall
const RIP := 0.17 # of the way, each time you press F
const SLIPS := 0.28 # a second
const CHEWS := {damage = 5, every = 0.72}
const NIPS := 10 # health the bite costs the player when the hand is still in there
const TUG := {grip = 0.36, slips = 0.24, tires = 0.05, jerks = 0.07} # the player has the gun by one end, and the creature has the other end
const CLOSES := 0.13 # seconds: your fist closes
const SHOWN := 0.32 # and once the find is out, the find is in front of the player's eyes
const KEEPS := {steel = 1.4, rounds = 1.4, rag = 1.25, hair = 1.55, wet = 1.05} # and until the find belongs to the player, or is gone
const SWAPS := 3.0 # when the gun would take the place of a gun the player has, so the player can still throw the new gun away
const ASKS := 5.0 # and when that one is better
const HEADS := 2 # times the player can pull a head out of there
const HOT := 40 # cartridges that burn, at most, in each gun. Otherwise two magazines
const BANDAGE := 25 # more health than you ever had
const MOST := 75 # and how much more that can get
const WHOLE := 0.3 # how often a whole zombie comes out after the player's arm, not only a zombie's arm
const ARM := {heave = 0.85, climbs = 0.105, chokes = 0.8, damage = 6, blows = 2, falls_back = 0.4} # what one on your sleeve does
const TEACHES := 5 # times the player has done the action right, until the tags no longer say what to do
const DARES: Array[String] = ["rag", "rounds", "steel", "wonder", "machine", "lure", "hair", "wet", "warm", "breath", "whole", "tug"] # for the console

var me: CharacterBody3D
var arena: Node3D
var shop: Node3D
var hole: Hole
var dark: Dark
var how := ""
var t := 0.0 # seconds since that began
var deep := 0.0 # how far in you are, 0-1
var held := 0.0 # seconds you've held F
var much := 0.0 # how far you've knelt down, 0-1
var was := [0.0, 0.0, Vector3.ZERO, 0.0] # much, deep, moves and slam, one step ago
var stir := Arena.Player.Spring.new(130, 12) # the player's arm, as what's in there moves the arm: aside, up, and into the box
var moves := Arena.Player.Spring.new(90, 9) # and the rest of the player: along the box, up, and away from the box
var tips := Arena.Player.Spring.new(100, 9) # and the player's head: towards the hole, turned to the hole, and over to one side
var moves_to := Vector3.ZERO
var tips_to := Vector3.ZERO
var slam := 0.0 # how hard your face is against the boards, 0-1
var roll := 0.0
var beat := 0 # how often what's against your hand has moved (hole.gd)
var felt := 0.0 # seconds the find has been there
var grip := 0.0 # how close you are to tearing loose, 0-1
var chew := 0.0
var shot_on := 0 # the step in which you last shot into the hole
var helped := 0.0 # seconds a friend goes on pulling you
var quick := 1.0 # and how much faster that is
var got := {} # what the player has in the fist, or what has the fist
var given := false # the find belongs to the player already
var prop: Node3D # what you see of that
var takes := 0.4 # seconds until your arm is out, this time
var flees := false # and the creature is holding a breath meanwhile
var swaps := false # you said yes to that gun
var shows := 0.0 # and the player holds the find up for a look, 0-1
var tore := 9.0 # seconds since the player last hit the arm with a bare fist
var away := 0.0 # seconds since your arm was out
var from := Transform3D() # where your hand was then
var swing := Arena.Player.Spring.new(70, 5) # what hangs from the hand
var bug: Node3D # the parasite, on your hand
var climbs := 0.0 # how far an arm has come up yours: 1 is your throat
var heave := 0.0
var choke := 0.0
var blows := 0
var against := 0.0 # how far the player's gun is on the arm, 0-1
var clock := randf() * 9
var collar: Collar # the player, pulling a friend out
var stepped := 0 # when you last had your arm in there
var dare := "" # what the console wants to come next

func _init(player: CharacterBody3D) -> void:
	me = player

# --- Beginning ---

func begin(at: Node3D) -> void:
	arena = me.arena
	if not me.holds.take("box", self):
		return
	shop = at
	hole = at.hole
	if not at.dark:
		at.dark = Dark.new(arena)
	dark = at.dark
	how = "in"
	t = 0.0
	deep = 0.0
	held = 0.0
	grip = 0.0
	helped = 0.0
	quick = 1.0
	got = {}
	given = false
	flees = false
	swaps = false
	shows = 0.0
	away = 0.0
	stir.at = Vector3.ZERO
	stir.speed = Vector3.ZERO
	me.limbs.hold_on(hand)
	me.body.speed += Vector3(0, -0.7, -0.4)
	me.neck.speed += Vector3(-0.4, 0, 0.5)
	arena.play("reach_in")

# The rim's place in there, as everybody sees the rim.
func rim() -> Vector3:
	return shop.global_transform * Hole.RIM

func in_there() -> bool:
	return how in ["in", "bitten", "tug"]

# --- For holds.gd ---

func still() -> bool:
	if me.holds.has("haul"):
		return true
	return is_instance_valid(shop) and shop.is_inside_tree() and ((rim() - me.position).length() < 2.6 or how == "in" and t < 1.2) # you're still on your way there

func pace() -> float: # with your arm in there you kneel, and with something in your fist you're only slower
	return 0.0 if how != "out" or away <= 0 else 0.8

func use() -> void:
	if how in ["bitten", "tug"]:
		pull_at_find()
	elif offers():
		swaps = true
	elif got.get("what", "") == "arm" and climbs > 0.05: # the player shakes the arm
		climbs = maxf(climbs - 0.05, 0.0)
		me.arms.speed += Vector3(randf_range(-0.8, 0.8), 0.6, 0)
		swing.speed += Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		arena.play("arm_yank", null, 1.13, -2)

# V. The scythe and everything else the player can swing hit the arm without this function (`knocked`).
func hit() -> bool:
	if offers():
		throw_find()
		return true
	if clings() and me.weapon().has("away"): # with nothing but your fist
		if tore > 0.45:
			tore = 0.0
			me.body.speed += Vector3(0.2, 0.1, -0.7)
			me.torso.speed.y += 1.2
			knocked()
		return true
	return false

func says() -> String:
	if clings():
		return "[V] %s the hand off your arm" % ("Tear" if me.weapon().has("away") else "Cut" if me.weapon().stats.get("mode") == "swing" else "Knock") if away > 0.4 else ""
	if offers():
		var prize := name_of(got)
		return "[F] Take the %s for your %s" % [prize, name_of(loses())] if worse() else "[V] Throw the %s away" % prize
	if how != "in":
		return ""
	var what: String = dark.thing.get("what", "")
	if dark.breath > 0:
		return "[F] Let go, now!" if arena.hud.learnt("got out") < TEACHES else ""
	if is_alive(what) or what == "hair":
		return "[F] Hold on until the hand is empty" if arena.hud.learnt("held out") < TEACHES else ""
	if arena.hud.learnt("took") >= TEACHES:
		return ""
	return "[F] Let go, and keep the find" if what else "[F] Hold on: deeper"

func more() -> Array[String]:
	if clings():
		if me.weapon().has("away") or me.weapon().stats.get("mode") == "swing":
			return []
		return ["or stab the dead arm with your arrow" if me.weapon().id == "bow" else "or hold the right mouse button, and shoot the dead arm off"]
	if offers():
		return ["or throw the gun at enemies with V" if worse() else "or the gun takes the place of your %s" % name_of(loses())]
	if how != "in":
		return []
	if dark.breath > 0:
		return ["the box is about to bite"]
	match dark.thing.get("what", ""):
		"": return ["let go, and your hand comes out"]
		"lure": return ["a light, but no knock: the light is alive"]
		"wet", "warm": return ["your hand is on something alive"]
		"hair": return ["only a head with hair"]
	return ["you feel what your hand is on"]

# Whether the find bites if the player closes the hand.
static func is_alive(what: String) -> bool:
	return what in ["wet", "warm", "lure"]

static func name_of(g: Dictionary) -> String:
	return Guns.make(g.id, g.level).stats.name

# --- A gun, and no room for the gun ---

# The one that would go.
func loses() -> Dictionary:
	return me.guns[1 - me.slot] if me.weapon().has("away") else me.weapon()

# Whether what hangs from your fist would take the place of another, and you can still say no.
func offers() -> bool:
	return how == "out" and away > 0.25 and not given and got.get("what", "") == "steel" and me.guns.size() >= me.loadout.SLOTS

# And whether the player would be mad to swap: then the swap only happens if the player says so.
func worse() -> bool:
	return Dark.worth(loses().id, loses().level) > Dark.worth(got.id, got.level)

# At the enemies.
func throw_find() -> void:
	given = true
	var way: Vector3 = me.aim_way()
	var speed: Vector3 = me.velocity + way * 15 + Vector3.UP * 1.6
	me.torso.speed.y -= 1.8
	me.body.speed += Vector3(0.1, 0.1, -0.9)
	arena.play("gun_spin")
	if arena.coop:
		arena.coop.net.tell("falls", ["steel", Arena.Coop.Mate.out_of_the_box(got), speed])
	gun_flies(arena, prop, speed)
	var shot: Dictionary = me.shots.trace(way, 0, me.camera.global_position, 9.0)
	if shot.hits: # the gun gets there a moment later
		var id: int = shot.hits[0].collider.get_instance_id()
		me.get_tree().create_timer(me.camera.global_position.distance_to(shot.end) / 15, false).timeout.connect(func() -> void:
			var e: Variant = instance_from_id(id)
			if e and e.health > 0:
				e.stagger(way * Vector3(1, 0, 1), 9.0)
				e.hurt(int(me.blows.MELEE.damage * sqrt(e.toughness(arena.wave))))
				arena.hud.hit_marker(false)
				arena.play("gun_blunt", e.middle()))
	over()

static func gun_flies(arena: Node3D, what: Node3D, speed: Vector3) -> void:
	var b := RigidBody3D.new()
	b.collision_layer = Arena.DEAD
	b.collision_mask = Arena.SOLID
	b.mass = 4
	b.continuous_cd = true
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.62, 0.14, 0.08)
	b.add_child(shape)
	b.transform = what.global_transform.orthonormalized()
	var m: Node3D = what.get_child(0)
	what.remove_child(m)
	m.position.x -= 0.2 # the gun was held by one end
	b.add_child(m)
	b.linear_velocity = speed
	b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(8, 14), randf_range(-9, 9))
	b.contact_monitor = true
	b.max_contacts_reported = 1
	b.body_entered.connect(func(_on: Node) -> void: arena.play("gun_lands", b.position), CONNECT_ONE_SHOT)
	b.add_to_group("gibs")
	arena.game.add_child(b)
	b.create_tween().tween_callback(b.queue_free).set_delay(Arena.GIB_TIME)

# Something stronger has you, or you're dead. What you had in your fist already is yours all the same.
func let_go() -> void:
	if how == "":
		return
	if not me.leech:
		arena.city.dim = 1.0
	if in_there() and is_instance_valid(hole):
		hole.says("lets_go" if how != "in" else "")
	if how == "tug": # so the creature keeps the gun
		got = {}
	if how == "in" and dark:
		dark.out()
	if is_instance_valid(hole) and (flees or how == "in" and dark.breath > 0):
		escaped(true)
	settle()
	if offers() and worse() and is_instance_valid(prop): # the player never agreed to take the gun
		given = true
		gun_flies(arena, prop, me.velocity + Vector3.UP)
	give()
	if is_instance_valid(bug) and bug.in_hand:
		bug.slip()
	if got.get("what", "") == "arm" and is_instance_valid(prop) and away > 0:
		drop_arm(me.velocity + Vector3.UP)
	over()

func over() -> void:
	how = ""
	got = {}
	flees = false
	bug = null
	if is_instance_valid(prop):
		prop.queue_free()
	prop = null
	me.limbs.lets_go()
	me.holds.end("box")
	me.holds.end("jaws")
	me.holds.end("haul")

# --- Sixty times a second ---

# Before you move.
func step(delta: float) -> void:
	arena = me.arena
	clock += delta
	tore += delta
	was = [much, deep, moves.at, slam]
	if collar and not collar.step(delta):
		collar = null
	if not raw: # made before the torn sleeve is needed
		bleeds()
		raw.hide()
	elif raw.visible and arena.is_cleared(): # the arm has stopped bleeding
		raw.hide()
	much = move_toward(much, float(in_there() or how == "out" and away <= 0), delta / KNEELS)
	against = move_toward(against, float(clings() and Input.is_action_pressed("aim") and me.reloading <= 0 and me.drawn > me.DRAW * 0.7 and me.weapon().stats.get("mode") != "swing" and not me.one.arrow() and not me.weapon().has("away")), delta / 0.15)
	slam = move_toward(slam, float(how == "bitten"), delta / (0.07 if how == "bitten" else 0.3))
	moves_to = Vector3.ZERO
	tips_to = Vector3.ZERO
	if how == "":
		stir.step(Vector3.ZERO, delta)
	else:
		t += delta
		helped = maxf(helped - delta, 0)
		if much > 0 and in_there() or how == "out" and away <= 0:
			stand_there()
			turns(0.15) # the player may have had the back to the box, or the wrong side
		match how:
			"in": reaching(delta)
			"bitten": chewed(delta)
			"tug": tugged(delta)
			"out": comes_out(delta)
	if how == "in" and dark.breath > 0: # not a hair moves
		return
	moves.step(moves_to, delta)
	tips.step(tips_to, delta)

# You can't move, and whatever hits you doesn't push you away.
func stand_there() -> void:
	var see: Vector3 = shop.to_local(eyes(deep, Vector3.ZERO, 0.0, me.position)) # your knees go where your head goes, or you'd lean over backwards
	var to: Vector3 = (shop.to_global(Vector3(lerpf(Hole.RIM.x + 0.1, see.x, 0.75), 0, maxf(see.z + 0.08, Hole.RIM.z + 0.46))) - me.position) * Vector3(1, 0, 1)
	me.dragged = (to * 9).limit_length(2.8) + Vector3.DOWN if to.length() > 0.02 else Vector3.ZERO

func reaching(delta: float) -> void:
	var holds := Input.is_action_pressed("use")
	var slept := Engine.get_physics_frames() - stepped > 2 # the game stood still, and a player who let go of F meanwhile didn't want to grab anything
	stepped = Engine.get_physics_frames()
	if Input.is_action_just_pressed("back") and t > 0.15 or (slept or me.deaf) and t > 0.1 and not holds or arena.is_cleared() and not shop.paid: # with friends the game goes on while you're in the menu, where no key does anything
		take_out()
		return
	if arena.is_cleared(): # the enemies are all dead, and so is whatever was in there. The player gets the nearest find
		dark.breath = 0
		dark.thing = dark.remains(deep)
		close_hand()
		return
	if not holds: # a tap doesn't take anything, and costs nothing
		if deep >= SHALLOW:
			close_hand()
		else:
			take_out()
		return
	held += delta
	if t > FINDS:
		if not shop.paid and (arena.coop and arena.coop.arm_in(shop.global_position, true) or not shop.opens()): # now the player's arm is in there, and the box knows
			take_out()
			return
		var before := deep
		var rough := 0.5 + 0.95 * absf(sin(clock * 1.3 + 0.7) * sin(clock * 0.53)) # roots, boards, earth
		if dark.thing:
			rough *= 0.0 if dark.thing.what == "steel" and felt < 0.35 else 0.35
		deep = minf(deep + delta / FULL * rough * 1.25, 1.0)
		if int(before * 6) != int(deep * 6): # the wood creaks, and you're a little further in
			arena.play("rim_creak", rim(), randf_range(0.7, 1.09))
			arena.play("reach_in", null, randf_range(0.79, 0.96), -4)
			me.body.speed += toward() * 0.35 + Vector3(0, -0.2, 0)
			me.neck.speed.z += randf_range(-0.3, 0.3)
	if t < FINDS or deep < SHALLOW:
		feel(delta)
		return
	if dare and deep > 0.15 and not dark.thing:
		dark.brings(dare)
		dare = "" if dare not in ["whole", "tug"] else dare
	var there: String = dark.thing.get("what", "")
	match dark.step(delta, deep, dark.EARLY if arena.hud.learnt("got out") < 3 else 0.0):
		"touch":
			felt = 0.0
			beat = hole.beat_no
			hole.says(dark.thing.what, dark.glow(dark.thing))
			if dark.thing.what == "steel" and dark.glow(dark.thing) != Color.BLACK:
				arena.hud.learn.call("light")
			if dare == "tug" and dark.thing.what == "steel":
				dare = ""
				dark.wakes = dark.stirs + dark.rate(deep) * 0.7 # that many seconds from now
				dark.holds_on = true
		"gone":
			if is_alive(there):
				arena.hud.learn.call("held out")
			hole.says("")
			stir.speed.z += 0.5
		"rustle":
			hole.says("rustle")
			stir.speed += Vector3(randf_range(-0.35, 0.35), randf_range(-0.3, 0.3), randf_range(-0.3, 0.2))
		"holds":
			if not dark.thing:
				hole.says("")
			hole.says("holds")
		"bites":
			bitten(dark.lives)
			return
	feel(delta)

# Towards the box, as the player's eyes see the box.
func toward() -> Vector3:
	return me.basis.inverse() * -shop.global_basis.z

# The box drinks the light while the creature is holding a breath, whichever way the player looks. Where there's hardly any light the player still sees which enemies come.
func darkens(delta: float, now := true) -> void:
	arena.city.dim = lerpf(arena.city.dim, lerpf(0.42, 0.78, gloom(arena)) if now else 1.0, 1 - exp(-delta * (16 if now else 7)))

# How dark the place is here anyway, 0-1.
static func gloom(arena: Node3D) -> float:
	var cut: bool = arena.goal and arena.goal.kind == "power" and not arena.goal.done
	return clampf(arena.cover * 0.55 + float(arena.unlit or cut), 0, 1)

# What's against the player's hand moves the arm, and the arm moves the player. Each find always moves the arm the same way.
func feel(delta: float) -> void:
	felt += delta
	var to := Vector3(sin(clock * 0.9) * 0.008, sin(clock * 1.3) * 0.006, 0)
	var turn := 0.0
	var again: bool = beat != hole.beat_no # with every sound the find makes
	beat = hole.beat_no
	darkens(delta, dark.breath > 0)
	if dark.breath > 0: # not a hair moves
		stir.speed *= exp(-delta * 14)
		me.body.speed *= exp(-delta * 9)
		me.neck.speed *= exp(-delta * 9)
		return
	match dark.thing.get("what", ""):
		"rag": # slides along the player's arm, slowly, and gives: the player sways with the rag
			to = Vector3(sin(felt * 2.5) * 0.085, -0.02 + sin(felt * 1.4) * 0.02, 0.025)
			turn = sin(felt * 1.9) * 0.5
			moves_to = Vector3(sin(felt * 2.5) * 0.085, 0, 0)
			tips_to = Vector3(0, 0, sin(felt * 2.5 + 0.5) * 0.09)
		"rounds": # hundreds of little knocks
			if again:
				stir.speed += Vector3(randf_range(-1.1, 1.1), randf_range(-0.8, 0.8), randf_range(-0.4, 0.2))
				turn = randf_range(-0.3, 0.3)
				moves.speed += Vector3(randf_range(-0.4, 0.4), randf_range(-0.35, 0.35), randf_range(-0.2, 0.2))
				tips.speed += Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.6, 0.6))
		"steel": # yanks the player down once, stops the player dead, and weighs the player down for as long as the gun is there
			to = Vector3(0.01, -0.075, -0.01)
			moves_to = Vector3(0, -0.065, -0.03)
			tips_to = Vector3(0.09, 0, 0)
			if again:
				var hard := 1.0 if felt < 0.12 else 0.22
				stir.speed += Vector3(randf_range(-0.3, 0.3), -0.8, -2.4) * hard
				moves.speed += Vector3(0, -2.1, -0.9) * hard
				tips.speed += Vector3(2.6, 0, randf_range(-0.5, 0.5)) * hard
				me.wrist.speed += Vector3(-1.6, 0.4, 0.8) * hard
				me.shake = maxf(me.shake, 0.5 * hard)
		"hair": # pulls, and pulls again, and turns the player's shoulder to the hair
			to = Vector3(sin(felt * 3.1) * 0.03, 0.02, 0.03)
			turn = 0.9 * smoothstep(0, 0.8, felt)
			tips_to = Vector3(0, 0.07 * smoothstep(0, 1.0, felt), 0)
			if again:
				stir.speed += Vector3(randf_range(-0.4, 0.4), 0.3, 1.9)
				moves.speed += Vector3(randf_range(-0.4, 0.4), 0, -1.3)
				tips.speed += Vector3(0.3, 1.5, randf_range(0.3, 0.8))
		"wet": # closes, and draws you in, down to the wood
			to = Vector3(sin(felt * 9) * 0.006, 0.025, 0.075 * smoothstep(0, 0.9, felt))
			turn = -0.5 * smoothstep(0, 1.0, felt)
			moves_to = Vector3(0, -0.07, -0.13) * smoothstep(0, 1.1, felt)
			tips_to = Vector3(0.2 * smoothstep(0, 1.1, felt), 0, sin(felt * 9) * 0.006)
		"lure": # the same, but softer, and the lure lets go of the player with each swell of the light. No knock, no weight
			var swell := 0.5 - 0.5 * cos(felt * TAU / hole.SWELL)
			to = Vector3(sin(felt * 1.7) * 0.012, 0.02, 0.05 * swell)
			moves_to = Vector3(0, 0.012, -0.075 * swell)
			tips_to = Vector3(0.07 * swell, 0, 0)
		"warm": # out, and in
			var air := sin(felt * TAU / 1.25)
			to = Vector3(0, 0.02 * air, -0.045 * air)
			moves_to = Vector3(0, 0.025 * air, 0.1 * air)
			tips_to = Vector3(-0.09 * air, 0, 0)
	stir.step(to, delta)
	roll = lerpf(roll, turn, 1 - exp(-delta * 7))

# --- Out again ---

# With nothing.
func take_out() -> void:
	hole.says("")
	got = {}
	dark.out()
	leave()

# You've let go of F: with whatever is there.
func close_hand() -> void:
	var prize: Dictionary = dark.thing
	var alive := is_alive(prize.get("what", ""))
	if not prize or alive and dark.breath > 0: # all you want now is your arm
		take_out()
		return
	if alive:
		bitten(prize.what if prize.what != "lure" else dark.lives)
		return
	got = prize
	if prize.what == "hair":
		dark.heads += 1
	else:
		arena.hud.learn.call("took")
	dark.out()
	hole.says("")
	leave()

# What the player paid for: the find is out.
func settle() -> void:
	if got and not given and is_instance_valid(shop) and dark and (got.what != "hair" or dark.heads >= HEADS):
		shop.paid = false
		shop.dark = null

# The box snaps shut behind the player's hand. More zombies hear the box each time, and the creature sleeps less and less deeply. The fourth time the creature has had enough of
# the player: the creature doesn't stay in there, and what the player paid is gone. Without the fourth time a clever player could go on like that for ever.
func escaped(busy := false) -> void:
	flees = false
	arena.hud.learn.call("got out")
	dark.missed()
	if dark.snaps > dark.PATIENCE and not arena.is_cleared() and not arena.over and not hole.wrecked:
		shop.paid = false
		shop.dark = null
		if busy or got or not me.holds.free_for("throat"): # you've got your hands full
			var e := breaks_out()
			e.position = shop.to_global(Vector3(1.5 if randf() < 0.5 else -1.5, 0, 0.9))
			arena.hud.announce("THE BOX HAS HAD ENOUGH OF YOU")
		else:
			climbs_out()
		return
	if not arena.is_cleared():
		arena.wake(dark.snaps)
	hole.says("breathes")
	me.shake = maxf(me.shake, 0.55)
	me.neck.speed += Vector3(0.8, 0, randf_range(-0.8, 0.8))

func leave() -> void:
	how = "out"
	t = 0.0
	away = 0.0
	flees = dark.breath > 0
	takes = lerpf(WAY_OUT[0], WAY_OUT[1], deep) * (1.3 if got.get("what", "") == "steel" else 1.0)
	from = me.limbs.held
	stir.speed.z += 0.6 if got else 0.0
	moves.speed.z += 0.4 if got else 0.9
	if not flees:
		arena.city.dim = 1.0
	if got:
		show_arm()
		arena.play("arm_yank", null, 0.78)

# You weren't quick enough, and your hand is still in there.
func caught() -> void:
	flees = false
	arena.city.dim = 1.0
	dark.missed()
	if got.get("what", "") == "steel":
		tug()
		return
	hole.says("nips")
	bleeds()
	me.shake = maxf(me.shake, 0.9)
	moves.speed += Vector3(0, -0.6, -1.6)
	me.neck.speed += Vector3(-1.4, 0, 1.6)
	if not arena.over and not me.god:
		me.hurt(mini(NIPS, me.health - 1), rim(), true)
	if how == "out": # so the player gets the arm back at the price of a bite
		t = maxf(t, takes * 0.6)
		arena.wake(1)

# A friend has you by the collar.
func pulled() -> void:
	if how == "in":
		quick = 2.0
		me.shake = maxf(me.shake, 0.5)
		if dark.thing and not is_alive(dark.thing.what):
			close_hand()
		else:
			take_out()
	elif how in ["bitten", "tug"]:
		helped = 1.3
		me.body.speed += -toward() * 1.6
		me.neck.speed += Vector3(1.0, 0, randf_range(-1, 1))
		arena.play("arm_yank", null, 0.96)

func comes_out(delta: float) -> void:
	var before := t
	t += delta * (quick - 1)
	var closes: float = CLOSES if got else 0.0
	stir.step(Vector3.ZERO, delta)
	swing.step(Vector3.ZERO, delta)
	if flees: # and the creature only holds a breath for so long
		darkens(delta)
		dark.breath -= delta
		if dark.breath <= 0 and t < closes + takes - 0.05:
			caught()
			return
	if away <= 0 and t >= closes + takes: # the find is out
		away = 0.001
		from = me.limbs.held
		me.holds.end("box")
		me.holds.end("jaws")
		arena.city.dim = 1.0
		if flees:
			escaped()
			if how == "":
				return
		settle()
		if not got or not me.holds.take("haul", self):
			give()
			over()
			return
		me.velocity += shop.global_basis.z * 1.6
		moves.speed.z += 1.0
		me.body.speed += Vector3(0, 0.5, 0)
		me.neck.speed += Vector3(0.8, 0, -0.6)
		me.torso.speed.y += 1.0
		me.shake = maxf(me.shake, 0.4)
		swing.speed = Vector3(randf_range(-3, 3), 0, 7)
		into_the_light()
	elif away <= 0:
		if is_instance_valid(bug):
			keep_inside()
		if got and before < closes and t >= closes: # the find sticks, and then the find comes
			moves.speed.z -= 0.6
			hole.says("rustle")
		return
	away += delta
	shows = move_toward(shows, float(offers()), delta * 5)
	match got.what:
		"arm": on_my_arm(delta)
		"wet":
			if not is_instance_valid(bug) or not bug.in_hand:
				over()
				return
			var eyes: Transform3D = me.camera.global_transform.affine_inverse()
			bug.dangle(eyes * (me.limbs.held.origin + Vector3.UP * 0.03), Vector3(sin(clock * 9) * 0.3, sin(clock * 7) * 0.5, 0), 1.5, 0.0, delta)
			if away >= KEEPS.wet:
				bug.slip()
				bug = null
				me.torso.speed.y -= 1.2
				arena.play("slick_escape", null, 0.82)
				over()
		_:
			crumbles(delta)
			if got.what == "steel" and not given and offers():
				if swaps or not worse() and away >= SWAPS or arena.is_cleared() and not worse(): # yes
					away = maxf(away, KEEPS.steel - 0.3)
				elif worse() and away >= ASKS:
					throw_find()
					return
				else:
					return
			if away >= KEEPS[got.what] - 0.3:
				if not given:
					away = KEEPS[got.what] - 0.3 # and from there the find goes over to the player's other hand
				give()
			if away >= KEEPS[got.what]:
				lets_fall()
				over()

# What the find is, for everybody to see: dirt, splinters, and the find in full.
func into_the_light() -> void:
	var at := rim()
	var n: Vector3 = shop.global_basis.z
	for k in 2:
		var dirt = arena.burst(at, Color("4a3826") if k else Color("2c2016"), 22, 0.034 - k * 0.012)
		dirt.shine = 0
		dirt.direction = n + Vector3.UP * 0.5
		dirt.spread = 42
		dirt.slowest = 1.0
		dirt.fastest = 4.2
		dirt.life = 0.8
	for i in 3:
		var chip := Hole.chip(i)
		hole.look.add_child(chip)
		chip.position = Hole.RIM + Vector3(randf_range(-0.15, 0.15), randf_range(-0.15, 0.15), 0.04)
		arena.toss(chip, n * randf_range(1.5, 3.5) + Vector3.UP * randf_range(1, 3), "").remove_from_group("gibs")
		chip.free()
	arena.play_for_all("haul_wet" if got.what in ["arm", "wet", "hair"] else "haul_out", at, 1.1)
	match got.what:
		"steel":
			var light := Dark.glow(got)
			arena.play_for_all("jackpot" if light != Color.BLACK else "prize", at)
			if light != Color.BLACK:
				arena.hud.announce(Guns.make(got.id, got.level).stats.name)
				var sparks = arena.burst(rim(), light, 40, 0.022)
				sparks.direction = n
				sparks.spread = 70
				sparks.shine = 1.2
		"rounds":
			arena.play_for_all("hot_links", at)
		"rag": arena.play_for_all("unpack", at, 0.9)
		"hair": arena.play_for_all("head_in_hand", at)
		"wet": arena.play_for_all("slick_escape", at)
		"arm": arena.play_for_all("climb_sleeve", at, 0.86)

# Earth falls off the find.
func crumbles(delta: float) -> void:
	if randf() > delta * 26 * maxf(1.2 - away, 0):
		return
	var hot: bool = got.what == "rounds"
	var bits = arena.burst(me.limbs.held.origin + Vector3(randfn(0, 0.05), -0.03 - randf() * 0.3 * float(hot), randfn(0, 0.05)), Color("ff7a20") if hot else Color("3a2b1e"), 5, 0.014 if hot else 0.02)
	bits.shine = 1.5 if hot else 0.0
	bits.direction = Vector3.DOWN
	bits.spread = 30
	bits.slowest = 0.1
	bits.fastest = 0.7

# The find belongs to the player now.
func give() -> void:
	if given or not got or arena.over:
		return
	given = true
	match got.what:
		"steel":
			me.loadout.take(got.id, got.level)
			arena.play("claim")
		"rounds":
			for g: Dictionary in me.guns:
				me.loadout.fill(g)
				if g.stats.mag:
					g.hot = mini(g.stats.mag * 2, HOT)
			arena.play("bandolier")
			arena.hud.announce("YOUR SHOTS BURN\nwhat's in your guns now sets enemies on fire")
		"rag":
			if got.id:
				me.kit.add(got.id)
				arena.play("case_latch")
				arena.hud.announce(Kit.ALL[got.id].name)
			else:
				me.max_health = maxi(me.max_health, mini(me.max_health + BANDAGE, me.BASE_HEALTH + MOST))
				me.health = me.max_health
				arena.play("heal")
				arena.hud.announce("PATCHED UP\nyou can take more than before")

# What nobody wants.
func lets_fall() -> void:
	if not is_instance_valid(prop):
		return
	if got.what == "hair": # the head goes on looking at the player
		drop_find(me.velocity - me.camera.global_basis.z * 4.5 + Vector3.UP * 1.6)
		arena.play("toss", null, 0.8)
		me.torso.speed.y -= 1.0

# --- The creature has the player's hand ---

func bitten(by: String) -> void:
	if shop.paid:
		arena.cash += shop.BOX_PRICE
	shop.paid = false
	shop.dark = null
	dark.lives = by
	hole.says("")
	hole.says("bites")
	how = "bitten"
	flees = false
	arena.city.dim = 1.0
	t = 0.0
	grip = 0.0
	chew = CHEWS.every
	me.holds.end("box")
	if not me.holds.take("jaws", self):
		let_go()
		return
	deep = maxf(deep, 0.75)
	arena.hud.announce("THE BOX BITES", true)
	stir.speed += Vector3(randf_range(-1, 1), 0.5, 3.4)
	moves.speed += Vector3(0, -1.4, -3.4) # face first
	tips.speed += Vector3(4.5, 1.0, 1.5)
	me.neck.speed += Vector3(-1.6, randf_range(-1, 1), 2.6)
	bleeds()
	me.wrist.speed += Vector3(4, 2, -3)
	me.arms.speed += Vector3(0.5, 1.0, 0.6)
	me.shake = maxf(me.shake, 1.2)
	hurt()

func hurt() -> void:
	if not arena.over and not me.god:
		me.hurt(mini(CHEWS.damage, me.health - 1), rim(), true) # the biting wears the player down, but never kills the player

# F, again and again.
func pull_at_find() -> void:
	grip += RIP
	stir.speed += Vector3(randf_range(-0.8, 0.8), randf_range(-0.4, 0.8), -1.9)
	moves.speed += Vector3(randf_range(-0.3, 0.3), 0.3, 1.5)
	tips.speed.x -= 1.2
	me.neck.speed += Vector3(randf_range(0.2, 1.0), randf_range(-1, 1), randf_range(-1.4, 1.4))
	me.shake = maxf(me.shake, 0.35)
	arena.play("arm_yank", null, 0.8 + grip * 0.4)

# The player shoots into the hole, right beside the player's own arm. The creature doesn't like the shot.
func shot_at(at: Vector3) -> void:
	if how not in ["bitten", "tug"] or at.distance_to(rim()) > 0.42:
		return
	if Engine.get_physics_frames() != shot_on:
		shot_on = Engine.get_physics_frames()
		grip += 0.2
		hole.says("shot")
		stir.speed += Vector3(randf_range(-2, 2), randf_range(-1, 1), 1.2)
		me.shake = maxf(me.shake, 0.6)
	else: # one of many pellets
		grip += 0.03

func chewed(delta: float) -> void:
	deep = move_toward(deep, 1.0, delta * 3)
	grip = maxf(grip + (0.75 if helped > 0 else -SLIPS) * delta, 0)
	chew -= delta
	if chew <= 0: # the creature draws the player in, and bites again
		chew = CHEWS.every * randf_range(0.85, 1.2)
		hole.says("chews")
		stir.speed += Vector3(randf_range(-1.8, 1.8), randf_range(-0.8, 0.8), 2.2)
		moves.speed += Vector3(randf_range(-0.8, 0.8), randf_range(-1.2, -0.3), -2.4) # against the boards again
		tips.speed += Vector3(randf_range(1.5, 3.0), randf_range(-1, 1), randf_range(-1.6, 1.6))
		me.neck.speed += Vector3(randf_range(-1.6, 0.4), randf_range(-1.5, 1.5), randf_range(-0.6, 2.0))
		me.shake = maxf(me.shake, 0.85)
		hurt()
	var fights := sin(clock * 23) * 0.012 + sin(clock * 17) * 0.01
	stir.step(Vector3(fights, 0.02, 0.05 - grip * 0.09), delta)
	moves_to = Vector3(fights * 1.5, -0.05, -0.05 + grip * 0.16)
	tips_to = Vector3(0.12 - grip * 0.2, sin(clock * 3.7) * 0.03, sin(clock * 5.3) * 0.05)
	roll = lerpf(roll, sin(clock * 6.1) * 0.6, 1 - exp(-delta * 9))
	if grip >= 1 or arena.is_cleared():
		tears_loose()

# And the parasite comes with the player's arm.
func tears_loose() -> void:
	hole.says("lets_go")
	me.shake = maxf(me.shake, 0.8)
	arena.play_for_all("gum_tear", rim())
	gore(arena, rim(), shop.global_basis.z + Vector3.UP * 0.3, 2.4)
	got = {} if arena.is_cleared() else {what = "wet"} if dark.lives == "wet" else {what = "arm"}
	if got.get("what", "") == "wet":
		bug = arena.hatch(shop)
		if bug:
			bug.rising = 0.0
			bug.ground = shop.global_position.y
			bug.host = null
			bug.show()
			bug.collision_layer = 0
			bug.in_hand = true
			bug.on = false
			bug.body.reparent(me.camera, false)
			keep_inside()
		else:
			got = {}
	elif got and (arena.wave >= 3 and randf() < WHOLE or dare == "whole"):
		dare = ""
		climbs_out()
		return
	climbs = 0.0
	heave = ARM.heave
	choke = 0.0
	blows = 0
	leave()

# The parasite hangs on the camera already, and is still in there: one link behind the other.
func keep_inside() -> void:
	bug.cord.clear()
	for k in bug.links.size():
		bug.cord.append(rim() - shop.global_basis.z * (0.13 + 0.1 * k))
		bug.links[k].global_position = bug.cord[k]
	bug.cord_was = bug.cord.duplicate()

# The creature has the other end of what the player was dragging out. F, again and again, or S, and the creature is rid of the player.
func tug() -> void:
	me.holds.end("box")
	how = "tug"
	t = 0.0
	grip = TUG.grip
	chew = 0.4
	if not me.holds.take("jaws", self):
		let_go()
		return
	hole.says("tugs")
	arena.hud.announce("THE BOX WANTS THE GUN BACK", true)
	arena.play("arm_yank", null, 0.81, 1)
	me.shake = maxf(me.shake, 0.9)
	stir.speed.z += 2.6
	moves.speed += Vector3(0, -0.8, -2.6)
	tips.speed.x += 2.5

func tugged(delta: float) -> void:
	grip += (0.75 if helped > 0 else -(TUG.slips + TUG.tires * t)) * delta
	chew -= delta
	if chew <= 0: # the creature pulls as well
		chew = randf_range(0.5, 0.95)
		grip -= TUG.jerks
		hole.says("tugs")
		stir.speed.z += 2.2
		moves.speed += Vector3(randf_range(-0.6, 0.6), -0.5, -1.9)
		tips.speed += Vector3(1.8, randf_range(-0.6, 0.6), 0)
		me.shake = maxf(me.shake, 0.5)
	moves_to = Vector3(sin(clock * 19) * 0.012, -0.05, -0.04 + grip * 0.16)
	deep = move_toward(deep, 0.45 - grip * 0.35, delta * 2.5) # your arm is out already, and you lean back with all your weight
	stir.step(Vector3(sin(clock * 21) * 0.02, sin(clock * 16) * 0.012, 0), delta)
	if arena.is_cleared() or grip >= 1: # and there the gun comes, with the player
		hole.says("lets_go")
		arena.play_for_all("gum_tear", rim())
		how = "out"
		t = CLOSES + takes - 0.1
		me.velocity += shop.global_basis.z * 2.0
	elif grip <= 0 or Input.is_action_just_pressed("back"):
		hole.says("gulps")
		if is_instance_valid(prop):
			prop.queue_free()
		prop = null
		got = {}
		leave()
		moves.speed.z += 2.4 # and you fall over backwards

# The player wasn't holding on to a find in there but to a zombie, by the throat. The zombie comes out through the lid, nose to nose with the player.
func climbs_out() -> void:
	var e := breaks_out()
	over()
	me.shake = maxf(me.shake, 1.4)
	me.neck.speed += Vector3(2.0, 0.8, -1.4)
	gore(arena, me.camera.global_position - me.camera.global_basis.z * 0.5, Vector3.UP, 1.6)
	me.grabs.take_throat(e)
	if e.clutch: # nearer than you'd ever let one
		e.clutch.press.speed.x += 3.0
		e.clutch.next_snap = 0.35
		e.clutch.hushes = 1.8 # nothing in front of that face
		arena.hud.announce("YOU'VE GOT A LIVE ONE")
	else:
		e.position = shop.global_position + shop.global_basis.z * 1.15

func breaks_out() -> Node3D:
	hole.says("breaks")
	var e = arena.make_enemy(["walker", "runner", "walker"].pick_random())
	e.position = shop.global_position + Vector3.UP * 0.55
	e.rotation.y = shop.global_rotation.y
	arena.game.add_child(e)
	e.rising = 0.0
	e.ground = shop.global_position.y
	arena.alive += 1
	if arena.coop:
		arena.coop.born(e, arena.coop.net.me, -1)
	arena.play_for_all("box_escape", rim() + Vector3.UP * 0.5, e.throat)
	return e

# --- An arm on your sleeve ---

func clings() -> bool:
	return how == "out" and away > 0 and got.get("what", "") == "arm"

# The zombie's arm climbs, hand over nothing, towards the player's throat. The climb shows the player how much time is left.
func on_my_arm(delta: float) -> void:
	heave -= delta
	if heave <= 0 and climbs < 1:
		heave = ARM.heave * randf_range(0.8, 1.25)
		climbs = minf(climbs + ARM.climbs, 1)
		swing.speed += Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-7, 7))
		me.arms.speed += Vector3(randf_range(-0.3, 0.3), -0.5, 0.2)
		me.body.speed += Vector3(-0.2, -0.2, 0.1)
		arena.play("climb_sleeve", null, 1.14 - climbs * 0.33, -3 + climbs * 5)
	if climbs >= 1:
		choke -= delta
		if choke <= 0:
			choke = ARM.chokes
			me.neck.speed += Vector3(1.4, randf_range(-1, 1), randf_range(-1.6, 1.6))
			me.body.speed += Vector3(0, -0.5, 0.5)
			me.shake = maxf(me.shake, 0.5)
			arena.play("windpipe")
			if not me.god and not arena.over:
				me.hurt(mini(ARM.damage, me.health - 1), me.position - me.basis.z, true)
	if arena.is_cleared(): # everybody's dead, and so is this
		drop_arm(me.velocity)
		over()

# The player's gun came down on the arm.
func knocked() -> void:
	blows += 1
	gore(arena, held_end(), me.basis.z * -1 + Vector3.UP * 0.4, 1.0)
	arena.play("gun_blunt", null, 1.11)
	me.shake = maxf(me.shake, 0.5)
	climbs = maxf(climbs - ARM.falls_back, 0)
	swing.speed += Vector3(randf_range(-12, 12), 6, -14)
	if blows >= ARM.blows: # the arm lets go, and the player doesn't: now the arm belongs to the player (club.gd)
		var at: Transform3D = prop.global_transform
		over()
		arena.play("club_free")
		Club.new(me, "arm0", (Bodies.LOOKS * Club.KINDS.find("walker") + 2) * 2 * (Club.WORN + 1), at)

# The arm's elbow, which is what the player hits.
func held_end() -> Vector3:
	return prop.global_transform * Vector3(0, 0.27, 0)

# Blood right in front of your eyes: in small blocks, or there'd be nothing else to see.
static func gore(arena: Node3D, at: Vector3, way: Vector3, power: float) -> void:
	for k in 3:
		var b = arena.burst(at, [Arena.BLOOD, Color("8a1010"), Color("b8746a")][k], int([26, 16, 7][k] * minf(power, 2)), [0.014, 0.026, 0.02][k])
		b.shine = 0
		b.direction = way
		b.spread = 42
		b.slowest = 0.6
		b.fastest = 1.6 + power * 1.3
		b.smallest = 0.35
		b.life = 0.7
	if at.distance_to(arena.player.camera.global_position) < 1.5: # not when the arm is a friend's, over there
		arena.hud.eyes.spatter(Vector2(randf_range(0.2, 0.6), randf_range(0.5, 0.9)), power * 0.4)

# The player's sleeve is torn, and so is what's in the sleeve.
var raw: Node3D
func bleeds() -> void:
	if not raw:
		raw = Node3D.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 15:
			var side := Vector3([1, -1, 0, 0][i % 4], [0, 0, 1, -1][i % 4], 0)
			var size := Vector3(rng.randf_range(0.02, 0.05), rng.randf_range(0.02, 0.05), rng.randf_range(0.02, 0.055))
			size[0 if side.x else 1] = 0.012
			raw.add_child(Arena.mesh_box(size, Arena.matte(Color(["6a0c0a", "8a1410", "b8745c", "4a0806"][rng.randi() % 4])), side * 0.035 + Vector3(rng.randf_range(-0.014, 0.014) * absf(side.y), rng.randf_range(-0.014, 0.014) * absf(side.x), rng.randf_range(-0.09, 0.09))))
		Arena.merge(raw).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		me.limbs.arms[1][1].add_child(raw)
	raw.show()

func ready() -> bool:
	return clings() and against > 0.75

# With the scythe, or an arrow.
func cut(sound: String) -> void:
	if not clings():
		return
	var way: Vector3 = -me.camera.global_basis.z
	gore(arena, held_end(), way + Vector3.UP * 0.5, 2.6)
	arena.play(sound, null, 0.95, 2)
	arena.hud.hit_marker(false)
	me.shake = maxf(me.shake, 0.5)
	drop_arm(me.velocity + way * 5 + Vector3.UP * 2.5)
	over()

# Right through the arm, and the arm is off.
func shoots_into_box() -> void:
	var out: Vector3 = -me.gun.global_basis.z.normalized()
	gore(arena, held_end(), out, 3.0)
	arena.spray(held_end() + out * 1.1, out, 1.8)
	arena.play("rip", null, 0.9)
	arena.hud.hit_marker(false)
	me.arms.speed += Vector3(-0.8, 0.9, 0.8)
	me.shake = maxf(me.shake, 0.6)
	drop_arm(me.velocity + out * 6 + Vector3.UP * 2.5)
	over()

func drop_arm(speed: Vector3) -> void:
	drop_find(speed)
	arena.play("club_free", null, 1.16, -3)
	prop.queue_free()
	prop = null

# The arm or the head lies about like any other, for friends too.
func drop_find(speed: Vector3) -> void:
	to_pieces(arena, prop, speed)
	if arena.coop:
		arena.coop.net.tell("falls", [got.what, 0, speed])

static func to_pieces(arena: Node3D, what: Node3D, speed: Vector3) -> void:
	for n: String in ["skull", "hand", "elbow/arm"]:
		var part: MeshInstance3D = what.get_node_or_null(n)
		if part:
			var m := MeshInstance3D.new()
			m.mesh = part.mesh
			for eye in part.get_children():
				m.add_child(eye.duplicate())
			arena.gib_body(m, part.global_transform, part.get_aabb(), speed + Vector3(randfn(0, 0.8), 0, randfn(0, 0.8)))

# From where the player's gun would be to where the gun is then: on that arm.
func aims_into_box(hip: Transform3D) -> Transform3D:
	if against <= 0 or not clings() or not is_instance_valid(prop):
		return hip
	var eyes: Transform3D = me.camera.global_transform.affine_inverse()
	var at: Vector3 = eyes * held_end()
	var way := (at - Vector3(0.3, -0.26, -0.18)).normalized()
	var turn := Basis.looking_at(way) * Basis.from_euler(Vector3(me.kick.at.x * 0.5, 0, 0.35))
	var there := Transform3D(turn, at - turn * Vector3(0, 0.01, me.weapon().stats.muzzle * 0.65 - 0.07) + me.shove.at * 0.6)
	return hip.interpolate_with(there, smoothstep(0, 1, against))

# --- Where you are ---

# Your shoulder, in the world: as near to the hole as your arm is deep.
func shoulder(d: float) -> Vector3:
	return rim() + shop.global_basis.z * lerpf(0.5, 0.07, d) + Vector3.UP * lerpf(0.2, 0.12, d)

# How much you look along the wall, with your arm on the side of the box, 0-1.
func beside(by: float) -> float:
	return smoothstep(0.25, 0.95, sin(by))

# Where the player's shoulder is as the player's eyes see the shoulder. When the player looks at the hole the player holds the head back, and comes nearer the deeper the arm is.
func seat(by: float, d: float) -> Vector3:
	return SOCKET.lerp(BESIDE, beside(by)) - Vector3(0, 0, 0.17 * maxf(cos(by), 0) * (1 - d))

# The same for limbs.gd, which usually has the shoulder right behind the player's eyes.
func root(usual: Vector3) -> Vector3:
	if much <= 0 or not is_instance_valid(shop):
		return usual
	return usual.lerp(me.camera.global_transform.affine_inverse() * shoulder(deep), much * beside(angle_difference(me.rotation.y, facing())))

# Your eyes, in the world. moved: by what's in there. pressed: how hard your face is against the wood.
func eyes(d: float, moved: Vector3, pressed: float, base: Vector3) -> Vector3:
	var n: Vector3 = shop.global_basis.z
	var by := angle_difference(me.rotation.y, facing())
	var at := shoulder(d) - Basis(Vector3.UP, me.rotation.y) * seat(by, d)
	var clear := lerpf(NEAR + 0.07 * maxf(cos(by), 0), 0.13, pressed) # looking at the hole you keep a little further away, or you'd only see wood
	at += n * maxf(clear - (at - rim()).dot(n), 0)
	at += shop.global_basis * moved * arena.hud.movement.value
	at += n * maxf(0.12 - (at - rim()).dot(n), 0)
	return Vector3(at.x, maxf(at.y, base.y + 0.95), at.z)

# Puts your head there, on top of what your body does anyway.
func lay(base: Vector3, k: float, d: float, moved: Vector3, pressed: float) -> void:
	if k <= 0 or not is_instance_valid(shop):
		return
	var to: Vector3 = me.basis.inverse() * (eyes(d, moved, pressed, base) - base) + me.swayed * arena.hud.movement.value * Vector3(1, 0.6, 1)
	var off := Vector2(to.x, to.z).limit_length(0.8) # when the player is thrown away from the box the player's head goes along
	me.head.position = me.head.position.lerp(Vector3(off.x, to.y, off.y), smoothstep(0, 1, k))

# After your head has been moved, sixty times a second.
func pose() -> void:
	if much <= 0 or not is_instance_valid(shop):
		return
	lay(me.position, much, deep, moves.at, slam)
	var by := angle_difference(me.rotation.y, facing())
	var side := sin(by) # 1 with the box on your left
	var front := cos(by) # and with the box in front of the player
	var k: float = much * arena.hud.movement.value
	me.head.rotation.x -= maxf(front, 0) * lerpf(0.16, 0.42, deep) * k * smoothstep(-1.0, -0.5, me.camera.rotation.x) # you look at what your arm is doing
	me.head.rotation += Vector3(-tips.at.x * front, tips.at.y * signf(side) * minf(absf(side) * 2, 1), side * (0.05 + 0.13 * deep + tips.at.x) + tips.at.z + maxf(front, 0) * (0.05 * deep + 0.3 * slam)) * k # and your cheek goes to the wood

# And for every frame in between.
func shown_at(base: Vector3, between: float) -> void:
	if much > 0 or was[0] > 0:
		lay(base, lerpf(was[0], much, between), lerpf(was[1], deep, between), was[2].lerp(moves.at, between), lerpf(was[3], slam, between))

func facing() -> float:
	return atan2(shop.global_basis.z.x, shop.global_basis.z.z)

# You can't look through your own shoulder.
func turns(hard := 1.0) -> void:
	if not in_there():
		return
	var middle: float = facing() + TURNS.middle
	var off := angle_difference(middle, me.rotation.y)
	if absf(off) > TURNS.wide:
		me.rotation.y = lerp_angle(me.rotation.y, middle + clampf(off, -TURNS.wide, TURNS.wide), hard if t > 0.6 else minf(hard, 0.15))

# --- Your hand ---

# Where the hand is right now, for limbs.gd.
func hand() -> Transform3D:
	var see: Transform3D = me.camera.global_transform
	if how == "out" and away > 0:
		var e := smoothstep(0, SHOWN, away)
		var to := see * spot()
		var at := from.origin.lerp(to.origin, e) + Vector3.UP * sin(e * PI) * 0.06
		return Transform3D(Basis(from.basis.orthonormalized().get_rotation_quaternion().slerp(to.basis.orthonormalized().get_rotation_quaternion(), e)), at)
	if not is_instance_valid(shop):
		return me.limbs.held
	var n: Vector3 = shop.global_basis.z
	var at := rim() + shop.global_basis * Vector3(stir.at.x, stir.at.y, 0) * 0.8
	var shoulder: Vector3 = see * me.limbs.socket(-1, see.affine_inverse() * at)
	var way := (at - shoulder).normalized()
	way = way.lerp(-n, smoothstep(0.75, 0.2, way.dot(-n))).normalized() # never through the boards beside the hole
	var far: float = maxf(me.limbs.ARM * 0.97 + 0.085 - shoulder.distance_to(at), 0.09 + 0.1 * deep) + stir.at.z * 0.5
	var into := lerpf(-0.24, far, smoothstep(0.0, FINDS, t)) if how == "in" else far
	if how == "tug": # the player's fist is out, and the gun held by one end isn't
		into = lerpf(-0.02, -0.3, grip) + stir.at.z * 0.6
		at += Vector3.UP * 0.07
	elif how == "out":
		var u := clampf((t - (CLOSES if got else 0.0)) / takes, 0, 1)
		into = lerpf(far, -0.1, u * u * (3 - 2 * u) if not got else pow(u, 2.2))
	return Transform3D(Basis.looking_at(way, Vector3.UP.rotated(n, roll)), at + way * into)

# Where the player holds the find up, as the player's eyes see the find.
func spot() -> Transform3D:
	var tired: Vector3 = Vector3(sin(clock * 5.1) * 0.004, sin(clock * 7.3) * 0.004 + me.heave * 0.01, 0) + me.arms.at * 0.5
	match got.get("what", ""):
		"arm": return Transform3D(Basis.from_euler(Vector3(0.65, -0.3, 0.4)), Vector3(-0.13, -0.03, -0.5) + tired * 2.5)
		"wet": return Transform3D(Basis.from_euler(Vector3(0.6, -0.1, 0.3)), Vector3(-0.17, -0.09, -0.5) + tired * 3)
		"hair": return Transform3D(Basis.from_euler(Vector3(0.9, -0.15, 0.2)), Vector3(-0.13, 0.1, -0.52) + tired)
		"rounds": return Transform3D(Basis.from_euler(Vector3(0.7, -0.15, 0.3)), Vector3(-0.17, 0.02, -0.48) + tired)
		"steel": return Transform3D(Basis.from_euler(Vector3(0.6, -0.5, 0.35)), Vector3(-0.27, -0.14 + 0.09 * smoothstep(0, 1, shows), -0.5) + tired)
	return Transform3D(Basis.from_euler(Vector3(0.7, -0.2, 0.3)), Vector3(-0.15, -0.14, -0.46) + tired)

# --- What's in the box ---

func show_arm() -> void:
	prop = thing(got)
	if not prop:
		return
	prop.top_level = true
	prop.hide()
	me.add_child(prop)

# What's visible of the find, for the player and for friends (mate.gd).
static func thing(prize: Dictionary) -> Node3D:
	var root := Node3D.new()
	match prize.what:
		"steel":
			var gun := Guns.displayed(prize.id, prize.level, 0.66)
			gun.position.x = 0.2 # the player has the gun by the end of the barrel
			root.add_child(gun)
		"rounds":
			for i in 11:
				var one := Node3D.new()
				one.position = Vector3(sin(i * 0.9) * 0.012, 0.02 - i * 0.034, 0)
				one.rotation.z = sin(i * 1.7) * 0.12
				for part: Array in [[Vector3(0.024, 0.024, 0.062), "c89a3c", 0.0], [Vector3(0.018, 0.018, 0.03), "", -0.044], [Vector3(0.03, 0.013, 0.02), "3a3c3e", 0.012]]:
					one.add_child(Arena.mesh_box(part[0], Arena.matte(Color(part[1])) if part[1] else Arena.glow(Color("ff6a1a"), 1.6), Vector3(0, 0, part[2])))
				root.add_child(one)
		"rag":
			if prize.id:
				var toy := Kit.model(prize.id) if prize.id not in ["apache", "mech"] else Kit.Gunship.flare_model()
				toy.position = Vector3(0.08, 0.09, 0)
				toy.scale *= 0.75
				if prize.id == "drone":
					Kit.Quad.fold(toy, 0)
				root.add_child(toy)
			else:
				for part: Array in [[Vector3(0.13, 0.13, 0.12), Vector3(0.03, 0.09, 0), "e8e0c8"], [Vector3(0.15, 0.09, 0.124), Vector3(0.03, 0.09, 0), "d8ceb0"], [Vector3(0.05, 0.17, 0.02), Vector3(-0.045, -0.02, 0), "e0d6ba"], [Vector3(0.05, 0.05, 0.126), Vector3(0.03, 0.09, 0), "a81818"]]:
					root.add_child(Arena.mesh_box(part[0], Arena.matte(Color(part[2])), part[1]))
			for k in 4: # what the rounds were wrapped in
				var strip := Arena.mesh_box(Vector3(0.07 - k * 0.006, 0.075, 0.012), Arena.matte(Color("8a7f6c") if k % 2 else Color("776c5a")), Vector3(-0.03 + k * 0.012, -0.05 - k * 0.068, 0.03))
				strip.rotation = Vector3(0.15 * k, 0.2 * k, 0.1)
				root.add_child(strip)
		"hair":
			var skull := MeshInstance3D.new()
			skull.name = "skull"
			skull.mesh = Bodies.model("walker", prize.get("look", 1), "head").mesh
			skull.material_override = Arena.flesh
			skull.position = Vector3(0, -0.34, 0.02)
			skull.scale = Vector3.ONE * 0.8
			for at: Vector3 in Bodies.model("walker", prize.get("look", 1), "head").eyes:
				skull.add_child(Arena.mesh_box(Bodies.Faces.EYE, Arena.glow(Color("ffd23a"), 3), at))
			root.add_child(skull)
			for i in 7:
				var lock := Arena.mesh_box(Vector3(0.022, 0.19, 0.02), Arena.matte(Color("0e0a08") if i % 2 else Color("1c120c")), Vector3(sin(i * 2.4) * 0.05, -0.1, cos(i * 2.4) * 0.05))
				lock.rotation = Vector3(cos(i * 2.4) * -0.28, 0, sin(i * 2.4) * 0.28)
				root.add_child(lock)
		"arm": # the arm's hand is at the origin, and the rest of the arm hangs up from there
			for n: String in ["hand", "arm"]:
				var m := MeshInstance3D.new()
				m.name = n
				m.mesh = Bodies.model("walker", 2, n + "0").mesh
				m.material_override = Arena.flesh
				if n == "hand":
					m.position.y = 0.17
					root.add_child(m)
				else:
					var elbow := Node3D.new()
					elbow.name = "elbow"
					elbow.position.y = 0.36
					m.position.y = 0.14
					elbow.add_child(m)
					root.add_child(elbow)
			root.get_node("elbow").add_child(Arena.mesh_box(Vector3(0.05, 0.06, 0.05), Arena.matte(Color("d8cdb0")), Vector3(0, 0.33, 0)))
			root.get_node("elbow").add_child(Arena.mesh_box(Vector3(0.13, 0.03, 0.13), Arena.matte(Color("7a1010")), Vector3(0, 0.305, 0)))
		_:
			root.free()
			return null
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root

# After the player's arms have been drawn: the find is in the player's fist, wherever the fist is.
func show_held() -> void:
	if not is_instance_valid(prop) or how not in ["out", "tug"]:
		return
	var fist: Transform3D = me.limbs.palm.global_transform.orthonormalized()
	var see: Transform3D = me.camera.global_transform
	var u := clampf((t - CLOSES) / takes, 0, 1)
	prop.visible = u > 0.45 or how == "tug"
	var e := smoothstep(0.05, SHOWN + 0.08, away) if how == "out" else 0.0
	var n: Vector3 = shop.global_basis.z if is_instance_valid(shop) else -me.basis.z
	var up: Basis
	var at := fist.origin
	match got.what:
		"steel": # the rest of the gun comes after, out of the hole
			var trails := Basis(-n, Vector3.UP, (-n).cross(Vector3.UP)).orthonormalized()
			var shown_as := see.basis * Basis.from_euler(Vector3(0.12, -0.1, -0.14 + swing.at.x * 0.05))
			up = Basis(trails.get_rotation_quaternion().slerp(shown_as.orthonormalized().get_rotation_quaternion(), e))
			var goes := smoothstep(KEEPS.steel - 0.32, KEEPS.steel, away) * float(given) # over to your other hand
			at += see.basis * Vector3(0.35, -0.4, 0.1) * goes
		"arm":
			var fore: Transform3D = me.limbs.arms[1][1].global_transform.orthonormalized()
			var grips := fore * Vector3(0.02, 0.03, lerpf(0.1, -0.12, clampf(climbs * 1.6, 0, 1)))
			at = grips.lerp(see * Vector3(-0.05, -0.17, -0.27), smoothstep(0.6, 1.0, climbs))
			var hangs: Vector3 = Vector3.DOWN + see.basis * Vector3(swing.at.x * 0.09 + 0.35, 0.12 * sin(clock * 3.1), swing.at.z * 0.08 - 0.45)
			hangs = hangs.lerp(see.basis * Vector3(0.35 + sin(clock * 9) * 0.2, 0.1, -1), smoothstep(0.5, 1.0, climbs)).normalized()
			var x := hangs.cross(see.basis.z).normalized()
			up = Basis(x, hangs, x.cross(hangs)).orthonormalized()
			prop.get_node("elbow").rotation = Vector3(-0.5 + sin(clock * 7.3) * 0.35 + swing.at.y * 0.06, 0, sin(clock * 5.9) * 0.3)
		"hair":
			var swings := swing.at * 0.05
			up = Basis(Vector3.UP, atan2(see.basis.z.x, see.basis.z.z) + PI + sin(clock * 2.3) * 0.25) * Basis.from_euler(Vector3(swings.z + sin(clock * 11) * 0.06, 0, swings.x + sin(clock * 3.1) * 0.08))
		"rounds":
			up = Basis(Vector3.UP, atan2(see.basis.z.x, see.basis.z.z)) * Basis.from_euler(Vector3(swing.at.z * 0.06, sin(clock * 3) * 0.1, swing.at.x * 0.07 + sin(clock * 4.1) * 0.06))
		_:
			up = Basis(Vector3.UP, atan2(see.basis.z.x, see.basis.z.z)) * Basis.from_euler(Vector3(swing.at.z * 0.02, 0.2, swing.at.x * 0.03))
	prop.global_transform = Transform3D(up, at)

# --- A friend, by the collar ---

# The player's left hand on the friend, for as long as the player pulls.
class Collar extends RefCounted:
	var me: CharacterBody3D
	var mate: Node3D
	var t := 0.0
	var over := false

	func _init(player: CharacterBody3D, id: int) -> void:
		me = player
		mate = me.arena.coop.mates[id]
		if not me.holds.take("collar", self):
			over = true
			return
		me.limbs.hold_on(fist)
		me.arena.coop.net.tell("collar", [id])
		me.body.speed += Vector3(-0.2, -0.1, -0.8)
		me.arena.play("collar_pull", null, 1.2, -4)

	func still() -> bool:
		return is_instance_valid(mate)

	func let_go() -> void:
		over = true
		me.limbs.lets_go()
		me.holds.end("collar")

	func fist() -> Transform3D:
		if not is_instance_valid(mate):
			return me.limbs.held
		var at: Vector3 = mate.parts[-2].global_position + Vector3.UP * 0.08 # between the friend's shoulders
		var see: Vector3 = me.camera.global_position
		var way := (at - see).normalized()
		return Transform3D(Basis.looking_at(way), at - way * (0.05 + 0.22 * smoothstep(0.16, 0.3, t)))

	func step(delta: float) -> bool:
		if over:
			return false
		var before := t
		t += delta
		if before < 0.16 and t >= 0.16: # and you throw yourself back
			me.body.speed += Vector3(0.2, -0.3, 1.8)
			me.neck.speed += Vector3(1.0, 0, 0.5)
			me.velocity += me.basis.z * 1.8
			me.arena.play("collar_pull", null, 0.9, 1)
		if t > 0.62:
			let_go()
			return false
		return true
