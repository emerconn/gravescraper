extends RefCounted
# Every gun in one hand, badly and gloriously, whenever something has your left one (holds.gd). The gun hangs from your fist, kicks as
# far as the gun likes and comes back slowly, and shots go where the barrel points, so every swing counts.
# There's no reloading, except a pistol: the magazine drops out, the player jams the pistol down onto a fresh magazine at the belt, and racks the slide on whatever
# is there. A pair is one pistol then, the left pistol is in the holster. The bow is on the player's back, and the player stabs with an arrow.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const TAKES := 0.2 # seconds until the player's hand has let go of the gun, or has the gun again
const AWAY := 0.17 # and until the left pistol of a pair is in the holster
const HALF := 0.5 # from here on the gun counts as held in one hand
const ELBOW := Vector3(0.05, -0.13, 0.24) # what the player's forearm turns around when the gun kicks, seen from the player's fist
# hangs: how far the muzzle drops, in radians. at: where the gun is then, and roll: how the gun lies in the player's hand.
# stiff and damp: how hard the player holds on. up, pull, side: what a shot does to the gun (up, to one side, to either side), in radians a second.
# twist: turns the gun over in the player's hand. back: into the player's shoulder. wild: more spread. weaves: how far the gun wanders while firing.
# push: throws the player back, in m/s. slow: times as long until the next shot. sights: whether the player can still look down the sights.
const GUNS := {
	pistol = {hangs = 0.0, at = Vector3(0.0, 0.01, -0.02), roll = -0.1, stiff = 130, damp = 14, up = 1.6, side = 0.5, back = 0.3, wild = 0.006, sights = true},
	revolver = {hangs = 0.0, at = Vector3(0.01, 0.01, -0.01), roll = -0.12, stiff = 46, damp = 8.6, up = 8.6, pull = -0.8, side = 1.0, twist = -2.0, back = 0.9, slow = 1.25, sights = true},
	sawed_off = {hangs = -0.05, at = Vector3(0.02, -0.01, 0.0), roll = -0.2, stiff = 38, damp = 7.6, up = 7.4, pull = -5.2, side = 1.2, twist = -9.0, back = 2.6, push = 3.4, slow = 1.6, sights = true},
	smg = {hangs = -0.04, at = Vector3(0.01, 0.0, 0.02), roll = -0.16, stiff = 60, damp = 8, up = 1.0, side = 2.6, twist = -0.5, back = 0.25, wild = 0.045, weaves = 0.05, sights = true},
	rifle = {hangs = -0.16, at = Vector3(0.05, -0.03, 0.06), roll = -0.3, stiff = 30, damp = 7, up = 1.9, pull = -0.3, side = 1.4, twist = -0.5, back = 0.5, wild = 0.014, weaves = 0.12},
	nail_gun = {hangs = -0.2, at = Vector3(0.03, -0.02, 0.03), roll = -0.2, stiff = 90, damp = 3.4, up = 3.0, side = 0.9, back = 0.7, wild = 0.01},
	minigun = {hangs = -0.66, at = Vector3(0.04, 0.02, 0.06), roll = -0.22, stiff = 13, damp = 10, up = 0.62, pull = -0.02, side = 0.7, back = 0.16, wild = 0.02, weaves = 0.05},
	crossbow = {hangs = -0.14, at = Vector3(0.04, -0.03, 0.05), roll = -0.35, stiff = 46, damp = 8, up = 4.6, pull = -1.5, side = 1.0, twist = -3.0, back = 1.0},
	hangman = {hangs = -0.18, at = Vector3(0.04, -0.03, 0.05), roll = -0.3, stiff = 34, damp = 7, up = 5.2, pull = -2.0, side = 1.2, twist = -2.0, back = 1.4, slow = 1.2},
	tesla = {hangs = -0.3, at = Vector3(0.03, 0.0, 0.04), roll = -0.2, stiff = 17, damp = 5.4, up = 3.4, pull = -4.6, side = 1.0, twist = 2.0, back = 1.6, push = 1.2, slow = 1.3},
	gravity = {hangs = -0.24, at = Vector3(0.03, 0.0, 0.04), roll = -0.2, stiff = 20, damp = 6, up = 4.6, pull = -1.0, side = 1.6, twist = -3.0, back = 2.0, push = 2.4, slow = 1.3},
	glutton = {hangs = -0.22, at = Vector3(0.03, -0.01, 0.04), roll = -0.25, stiff = 30, damp = 6.5, up = 5.4, pull = -2.4, side = 1.8, twist = -3.0, back = 1.5, push = 1.0, slow = 1.2},
	bone = {hangs = -0.08, at = Vector3(0.02, -0.01, 0.02), roll = -0.2, stiff = 48, damp = 8, up = 4.2, pull = -0.6, side = 1.4, twist = -2.0, back = 0.8, wild = 0.01, slow = 1.15},
	freeze = {hangs = -0.2, at = Vector3(0.03, 0.0, 0.04), roll = -0.2, stiff = 22, damp = 5, up = 0.42, side = 0.5, back = 0.05, weaves = 0.26},
	scythe = {hangs = 0.0, at = Vector3.ZERO, roll = 0.0, stiff = 60, damp = 10, slow = 1.7},
	bow = {hangs = 0.0, at = Vector3.ZERO, roll = 0.0, stiff = 60, damp = 10},
}
# A pistol's reload, for one hand: [when, moved by, turned by], as in armory.gd. Down on the belt, up, and the slide over the edge of
# something: the player's belt again, or the teeth of the zombie the player has by the throat.
const LONGER := 1.35 # times the usual one
const BELT := {
	gun = [[0, Vector3.ZERO, Vector3.ZERO], [0.12, Vector3(0.02, 0.05, 0.0), Vector3(0.3, -0.15, -0.5)], [0.34, Vector3(-0.06, -0.06, 0.06), Vector3(0.5, 0.25, -0.1)], [0.46, Vector3(-0.07, -0.19, 0.08), Vector3(0.36, 0.25, -0.06)],
		[0.56, Vector3(-0.06, -0.05, 0.04), Vector3(0.4, 0.2, -0.1)], [0.7, Vector3(-0.1, -0.02, -0.06), Vector3(0.1, 0.45, -0.95)], [0.79, Vector3(-0.13, -0.03, -0.14), Vector3(-0.05, 0.4, -1.05)], [0.86, Vector3(-0.06, 0.0, 0.0), Vector3(0.12, 0.2, -0.5)], [1, Vector3.ZERO, Vector3.ZERO]],
	mag = [[0, Vector3.ZERO, Vector3.ZERO], [0.13, Vector3.ZERO, Vector3.ZERO], [0.14, Vector3(0.0, -0.6, 0.1), Vector3.ZERO], [0.34, Vector3(0.0, -0.32, 0.05), Vector3.ZERO], [0.46, Vector3.ZERO, Vector3.ZERO]],
	slide = [[0, Vector3(0, 0, 0.06), Vector3.ZERO], [0.71, Vector3(0, 0, 0.06), Vector3.ZERO], [0.79, Vector3(0, 0, 0.09), Vector3.ZERO], [0.82, Vector3.ZERO, Vector3.ZERO]]}
const EVENTS := [[0.13, "drop", "belt_drop", 1.1], [0.46, "seat", "belt_seat", 1.0, 2], [0.71, "", "slide_back", 0.89], [0.8, "teeth", "belt_rack", 1.05, 2]]
# Stabbing with an arrow: [when, where the player's fist is, which way the arrow points], as the player's eyes see the fist.
const STAB := [[0.0, Vector3(0.25, -0.24, -0.38), Vector3(-0.2, 0.42, -0.88)], [0.11, Vector3(0.34, -0.06, -0.2), Vector3(-0.22, 0.02, -0.97)], [0.17, Vector3(0.05, -0.1, -0.66), Vector3(-0.08, -0.06, -1)], [0.27, Vector3(0.03, -0.13, -0.68), Vector3(-0.06, -0.12, -1)], [0.5, Vector3(0.25, -0.24, -0.38), Vector3(-0.2, 0.42, -0.88)]]
const STABS := {lands = 0.16, again = 0.46, reach = 2.5, share = 0.45} # of what an arrow does when the arrow is shot
const BY := Vector3(-0.026, 0.022, -0.52) # where on the arrow your fist is

var me: CharacterBody3D
var arena: Node3D
var much := 0.0 # 0 with both hands on the gun, 1 with one
var away := 0.0 # and how far the left pistol of a pair is in the holster
var arm := Arena.Player.Spring.new(60, 8) # your arm, which the gun hangs from and throws about: pitch, yaw, roll
var stabbed := 9.0 # seconds since you last stabbed with an arrow
var clock := 0.0
var next_chew := 0.0
var again := 0.0 # seconds in which the gun is reloaded as soon as the player's other hand is back

func _init(player: CharacterBody3D) -> void:
	me = player

func alone() -> bool:
	return much > HALF

func pair() -> bool: # still
	return me.hands.size() > 1 and away < HALF

func about() -> Dictionary:
	return GUNS[me.weapon().id]

func step(delta: float) -> void:
	arena = me.arena
	clock += delta
	stabbed += delta
	next_chew -= delta
	again -= delta
	var one: bool = me.holds.one_hand()
	var two_guns: bool = me.hands.size() > 1
	away = move_toward(away, float(one and two_guns), delta / AWAY)
	var was := much
	much = move_toward(much, float(one and (not two_guns or away >= 1)), delta / TAKES)
	if was <= HALF and much > HALF:
		if me.reloading > 0 and me.heat < 1: # that takes two
			me.reloading = 0
		me.draw = 0
		arm.speed.x += about().hangs * 5 # the gun's whole weight
	if much <= 0 and not one:
		arm.at = arm.at.lerp(Vector3.ZERO, 1 - exp(-delta * 16))
		arm.speed = Vector3.ZERO
		return
	var g := about()
	var firing: bool = me.held_for > 0 and me.weapon().ammo > 0
	var to := Vector3(g.hangs * (0.45 if firing and me.weapon().id != "minigun" else 1.0), 0, 0)
	if not g.has("sights") and me.holds.has("throat"): # past the zombie's ear, and hands
		to.y = -0.13
	if g.has("weaves") and firing:
		var far: float = g.weaves * smoothstep(0, 0.5, me.held_for)
		to += Vector3(sin(clock * 3.1) * 0.55, sin(clock * 1.9 + 0.6), 0) * far
	arm.stiff = g.stiff
	arm.damp = g.damp
	arm.step(to * much, delta)
	arm.at = arm.at.clamp(Vector3(-0.8, -0.95, -1.4), Vector3(1.15, 0.7 if not me.holds.has("throat") else 0.06, 1.4)) # and never through the zombie the player is holding

# Where the gun goes in one hand. The muzzle drops or climbs, and the player's fist with the gun, because the player's elbow stays in place.
func hold(hip: Transform3D) -> Transform3D:
	if much <= 0 and arm.at == Vector3.ZERO:
		return hip
	var e := smoothstep(0, 1, much)
	var g := about()
	var elbow: Vector3 = Armory.MODELS[me.weapon().id].grip * 0.65 + ELBOW
	var by := elbow - Basis.from_euler(Vector3(arm.at.x, arm.at.y, 0)) * elbow
	return Transform3D(hip.basis * Basis(Vector3.BACK, g.roll * e + arm.at.z), hip.origin + by + g.at * e)

# The left pistol of a pair goes into the holster, and comes out again.
func holster() -> void:
	if me.hands.size() < 2 or away <= 0:
		return
	var left: Node3D = me.hands[1]
	var u := smoothstep(0, 1, away)
	left.position += Vector3(0.1, -0.85 * u - 0.05 * sin(u * PI), 0.45 * u)
	left.rotation.x -= 1.3 * u

# What a shot does to your arm, on top of what the gun always does.
func kicks() -> void:
	if not alone():
		return
	var g := about()
	var hard: float = me.weapon().stats.get("kick", 1.0)
	var pulls: float = g.get("pull", 0.0)
	arm.speed += Vector3(g.get("up", 0.0) * randf_range(0.85, 1.15), pulls * randf_range(0.7, 1.3) + randf_range(-1, 1) * g.get("side", 0.0), g.get("twist", 0.0) * randf_range(0.6, 1.2)) * hard
	me.shove.speed += Vector3(0, 0.2, 1) * g.get("back", 0.0) * hard
	if g.has("push"): # the gun is stronger than the player
		me.velocity += me.basis * Vector3(-0.25, 0, 1) * g.push
		me.body.speed += Vector3(0.3, 0.2, 0.55) * g.push * 0.5
		me.neck.speed += Vector3(0.5, -0.3, -0.5) * g.push * 0.6
		me.torso.speed.y -= g.push * 0.8
		me.rattle(0.25 * g.push)
	if me.weapon().id in ["revolver", "sawed_off"]:
		arena.play("wrist_kick", null, 1.2 if me.weapon().id == "revolver" else 0.9, -5)

# How much further from the barrel a bullet may go.
func scatter() -> float:
	return about().get("wild", 0.0) * much

# Whether the player can reload the gun with one hand.
func reloads(g: Dictionary) -> bool:
	return me.graft.cradles() or g.id == "pistol" and not (me.holds.has("throat") and me.holds.on.throat.chin > 0)

# R, with no hand for the reload. An arm isn't worth keeping instead of a reload.
func fumbles() -> void:
	if me.holds.has("staff") and me.holds.on.staff.lifting < 0:
		me.holds.drop("staff")
		again = 0.6
		return
	for small: String in ["club", "doll"]:
		if me.holds.has(small):
			me.holds.drop(small)
			again = 0.6
			return
	arena.play("no_hand", null, 1.25, -6)
	me.wrist.speed += Vector3(1.6, 0.6, -1.8)
	me.arms.speed += Vector3(-0.3, -0.4, 0.4)

# The slide goes back over the edge of something.
func racks() -> void:
	me.kick.speed += Vector3(0.6, 1.0, 1.6)
	me.shove.speed += Vector3(0.3, 0.2, 0.8)
	if me.holds.has("throat"):
		me.holds.on.throat.bites_captive()

# The minigun hangs down and tears up what's in front of you.
func chews(at: Vector3, out: Vector3) -> void:
	if not alone() or out.y < 0.7 or next_chew > 0 or at.distance_to(me.position) > 9:
		return
	next_chew = 0.04
	var lumps = arena.burst(at, Color("6a645a").darkened(randf() * 0.4), 7, 0.085)
	lumps.shine = 0
	lumps.direction = Vector3.UP + me.basis.z * 0.35
	lumps.spread = 32
	lumps.slowest = 2.0
	lumps.fastest = 6.5
	lumps.gravity = -14
	lumps.life = 0.8
	var dust = arena.burst(at, Color("8a8278"), 3, 0.22)
	dust.shine = 0
	dust.direction = Vector3.UP
	dust.fastest = 1.8
	dust.life = 0.8
	dust.shrinks = true
	arena.mark(at + Vector3.UP * 0.01, Vector3.UP, randf_range(0.18, 0.4), Color("15130f"))
	me.rattle(0.32)
	if randf() < 0.3:
		arena.play("rake_deck", at, randf_range(1.1, 1.5), -8)

# --- The bow, which is on your back: an arrow in your fist ---

func arrow() -> bool:
	return me.weapon().id == "bow" and much > 0.35

# Only the arrow and the hand on the arrow are still there.
func show_arrow(g: Node3D) -> void:
	for n: Node3D in g.get_children():
		if n.name not in ["mag", "right", "left"]:
			n.visible = not arrow() and n.name not in ["fan0", "fan1", "links"]
	if arrow():
		g.get_node("mag").show()
		g.get_node("mag").transform = Transform3D(Basis.IDENTITY, g.get_node("mag").get_meta("rest"))
		g.get_node("right").position = BY + Vector3(-0.004, -0.004, -0.02)
		g.get_node("right").rotation = Vector3.ZERO
		Armory.grasp(g.get_node("right"), false)

func arrow_pose() -> Transform3D:
	var i := 1
	while i < STAB.size() - 1 and stabbed > STAB[i][0]:
		i += 1
	var t := clampf(inverse_lerp(STAB[i - 1][0], STAB[i][0], stabbed), 0, 1)
	t = t * t if i == 2 else smoothstep(0, 1, t)
	var fist: Vector3 = STAB[i - 1][1].lerp(STAB[i][1], t) + me.arms.at + Vector3(-me.wrist.at.y, me.wrist.at.x, 0) * 0.4 + me.shove.at
	var way: Vector3 = STAB[i - 1][2].lerp(STAB[i][2], t)
	if me.holds.has("throat"): # with the arrow's point under a zombie's chin
		var near: float = smoothstep(0, 1, me.holds.on.throat.chin) * (0.6 if stabbed < STABS.again else 1.0)
		fist = fist.lerp(Vector3(0.05, -0.36, -0.46), near)
		way = way.normalized().lerp(Vector3(-0.42, 0.75, -0.5), near)
	var turned := Basis.looking_at(way) * Basis.from_euler(me.wrist.at * 0.7 + me.kick.at)
	return Transform3D(turned.scaled_local(Vector3.ONE * 0.65), fist - turned * BY * 0.65)

func stab(g: Dictionary) -> void:
	if stabbed < STABS.again:
		return
	stabbed = 0
	me.body.speed += Vector3(0.1, 0.15, 0.5)
	me.torso.speed.y -= 1.0
	arena.play("shaft_thrust", null, 1.2)
	me.soon(STABS.lands, func() -> void:
		if arena.over or not arrow():
			return
		me.body.speed.z -= 1.4
		me.neck.speed += Vector3(-0.9, 0.3, -0.4)
		var way: Vector3 = -me.camera.global_basis.z
		var s: Dictionary = g.stats.duplicate()
		s.damage = int(s.damage * STABS.share)
		if me.holds.has("throat") and me.holds.on.throat.ready():
			me.holds.on.throat.point_blank(s)
			return
		if me.reach.clings(): # right through the hand in the box
			me.reach.cut("impale")
			return
		for off: float in [0.0, -0.16, 0.16, -0.32, 0.32]: # you hardly miss at that distance
			var shot: Dictionary = me.shots.trace(way.rotated(Vector3.UP, off), 0, me.camera.global_position, STABS.reach)
			if shot.hits:
				me.shots.arrow_hits(shot.hits[0], g, s, way)
				me.kick.speed += Vector3(-0.8, 0.5, 1.2)
				me.rattle(0.45)
				arena.play("shaft_stick")
				return
			if shot.wall and arena.worm.shot(shot.what, shot.end, s.damage, way):
				return
			if off == 0 and shot.wall:
				arena.wears_down(shot.what, shot.end, s.damage)
			me.shots.maul(shot.dead, s, way))
