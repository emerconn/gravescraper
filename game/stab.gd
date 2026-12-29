extends RefCounted
# A parasite on the player's face: the player rips the parasite off with F (`struggle`), and then finishes the parasite off by hand. The player holds the
# parasite by the neck, the parasite snaps at the player, and the player's other hand comes up with a knife. Then the parasite rears up and opens a wide
# mouth at the sky for a moment: at that moment the player has to tap F, once. Everything after that goes without a key, one way or the other (`ENDS`), half and half:
#   mouth: down the parasite's throat with the whole blade. The parasite goes stiff, the player twists the knife three times and every leg wriggles, and the parasite is dead.
#   belly: the player lays the parasite across one hand and stabs five times, fast. Every stab leaves a cut, and the parasite flinches less and less.
# Then the parasite hangs there like a rag, and the player tosses the body onto the floor ahead.
# Tap too early or too late and the parasite twists out of the player's hand, a little weaker (the user's idea). Nobody else can hurt the player meanwhile.
# Nobody ever sees a "too early" for mashing F a moment longer after ripping the parasite off: see `press`.
# player.gd calls all of this, leech.gd moves the parasite (dangle, cradle), and limbs.gd draws your arms to wherever the hands are.

const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
const RIP := 0.17 # how much closer the player is to ripping the parasite off, each time the player presses F
const SLIDES := 0.28 # and how much of that is lost in a second
const DEAF := 0.33 # seconds in which nothing counts, because you were still mashing F
const OPENS := [0.52, 0.98] # when the parasite shows the player the throat, somewhere in between
const TELLS := 0.17 # the parasite begins to rear up this much earlier
const LASTS := 0.42 # and holds still this long
# Seconds after the player taps: the blade is in, or each time the blade is in. hangs: the parasite is dead. out: the blade comes out. drops: the player tosses the parasite, and
# over: the gun is back. Half a second from the parasite's death to the toss: the pause was over twice that, and too slow for the user.
const ENDS := {
	mouth = {ins = [0.15], hangs = 1.16, out = 1.28, drops = 1.66, over = 2.1},
	belly = {ins = [0.34, 0.53, 0.71, 0.91, 1.17], hangs = 1.38, out = 1.24, drops = 1.86, over = 2.3},
}
# How the player tosses the parasite: underhand, the hand down and back with the parasite, up and forward, and on after the parasite is gone (the user asked). Seconds
# before and after the player lets go, and where to from where the player held the parasite.
const TOSS := [[-0.4, Vector3.ZERO, Vector3.ZERO], [-0.17, Vector3(-0.06, -0.26, 0.2), Vector3.ZERO], [-0.12, Vector3(-0.06, -0.27, 0.19), Vector3.ZERO], [0.0, Vector3(0, 0.05, -0.09), Vector3.ZERO], [0.13, Vector3(0.03, 0.27, -0.03), Vector3.ZERO], [0.24, Vector3(0.02, 0.24, 0.02), Vector3.ZERO]]
const TWISTS := [0.5, 0.72, 0.92] # when the blade turns, a third each time
const FEELS := [1.0, 1.0, 0.9, 0.5, 0.18] # how much each stab in the belly still hurts the parasite
const CUTS := [[2, 0.02], [4, -0.01], [1, -0.02], [3, 0.03], [2, -0.03]] # where each one goes: which link, and how far to the side
const STILL := 0.3 # you haven't stopped mashing before you've let go of F for this long
const SLIPS := 0.55 # how long the player needs when the parasite slipped out
const NECK := Vector3(-0.07, -0.2, -0.6) # where the player holds the parasite, as the player's eyes see the neck
const REARS := Vector3(0.8, 0.62, 0) # how the parasite's head is turned then: up, and a little to the player's right, where the knife is
const LAP := Vector3(-0.03, -0.13, -0.52) # the middle of the parasite, when the parasite lies across the player's hand
const LONG := 0.31 # the blade
const EDGE := Vector3(0, 0.5, -0.87) # which way the blade points in the player's fist
const DOWN := Vector3(-0.3, -0.72, -0.62) # into the parasite's belly
const READY := Vector3(0.24, -0.2, -0.46)
const RAISED := Vector3(0.23, 0.1, -0.36)
const BELT := Vector3(0.32, -0.62, -0.2) # where the knife comes from

static var made := {} # built once

var me: CharacterBody3D
var arena: Node3D:
	get: return me.arena
var slid := [0.0, 0.0] # how far each hand has slipped off the parasite, 0-1
var parasite: Node3D
var how := "" # hold, stab or slip; empty when your hands are free
var end := "mouth" # or belly
var t := 0.0 # seconds since that began
var opens := 0.8
var early := false # you missed because you pressed too soon
var let_be := 0.0 # seconds since you last pressed F
var hangs := 0.0 # the parasite is never held quite the same way
var arm := Arena.Player.Spring.new(150, 13) # the player's left arm, which the parasite throws about
var head := Arena.Player.Spring.new(130, 11) # and the parasite's head
var at := Vector3.ZERO # the player's right hand, which way the blade points, and how far the blade has turned
var way := Vector3.FORWARD
var turned := 0.0
var knife: Node3D
var happened := {}
var next_bite := 0.0
var bites := 0.3

func _init(player: CharacterBody3D) -> void:
	me = player

# A parasite has jumped onto the player's face.
func seize(by: Node3D) -> void:
	me.holds.take("face")
	me.leech = by
	me.grip = 0
	me.reloading = 0
	me.held_for = 0
	me.neck.speed += Vector3(4, randf_range(-1, 1), 2)
	me.body.speed += Vector3(0, 0.3, 1.2)
	me.shake = maxf(me.shake, 0.9)
	for side: int in [1, -1]:
		var h := Node3D.new()
		Armory.shape(h, "fist", side, Vector2(0.03, 0))
		h.position = Vector3(side * 0.4, -0.7, -0.3)
		me.camera.add_child(h)
		me.grabbing.append(h)
		h.visible = side > 0 or not me.edge.how # that one can't leave the stone

# The player can't do anything else until the parasite is off, and the parasite slips back when the player rests.
func struggle(delta: float) -> void:
	me.held_for = 0
	if me.kit.how or not me.leech and not how: # the gunsmith's bench takes both hands, too, and F there once pulled at a parasite that wasn't there
		return
	if how:
		if Input.is_action_just_pressed("use"):
			press()
		return
	me.grip = maxf(me.grip - SLIDES * delta, 0)
	if Input.is_action_just_pressed("use"):
		me.grip += RIP
		slid[int(slid[1] > slid[0])] = 0.0 # the hand that slipped most takes hold again
		me.neck.speed += Vector3(randf_range(-1.6, -0.6), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5))
		me.shake = maxf(me.shake, 0.35)
		arena.play("squirm", null, 1.2)
	if me.grip >= 1:
		me.grip = 0
		me.neck.speed += Vector3(-3, 0, 1)
		me.body.speed.z -= 1.2
		if me.edge.how:
			me.edge.tears_off(me.leech)
			return
		take(me.leech)

# The player's hands on the parasite, which is slippery.
func hold_on(delta: float) -> void:
	if not me.leech:
		for h in me.grabbing: # the parasite died on the player
			h.queue_free()
		me.grabbing.clear()
	for i: int in me.grabbing.size():
		var side := 1.0 - i * 2
		slid[i] = minf(slid[i] + delta * 1.7, 1) # the parasite is slippery
		var to: Vector3 = me.leech.handle(side) + Vector3(side * 0.03, -0.08, 0.02) * slid[i] * slid[i] + Vector3(0, randfn(0, 0.007), 0) * me.grip
		me.grabbing[i].position = me.grabbing[i].position.lerp(to, 1 - exp(-20 * delta))
		me.grabbing[i].rotation = Vector3(0.5 - slid[i] * 0.4, side * (0.15 - me.grip * 0.3), side * (0.6 - slid[i] * 0.5))

# The parasite is off. grabbing: the player's hands are still where the hands pulled.
func take(leech: Node3D) -> void:
	parasite = leech
	how = "hold"
	t = 0.0
	opens = randf_range(OPENS[0], OPENS[1])
	end = ["mouth", "belly"].pick_random()
	let_be = 0.0
	hangs = randf_range(-0.25, 0.25)
	arm.at = Vector3(0, 0, 0.2) # the parasite comes away from the player's face
	arm.speed = Vector3(-0.3, 0, -1.6)
	head.at = Vector3.ZERO
	head.speed = Vector3(3, randf_range(-3, 3), randf_range(-3, 3))
	turned = 0.0
	happened.clear()
	next_bite = 0.2
	at = me.grabbing[0].position
	way = Vector3(-0.3, 0.5, -0.8).normalized()
	knife = blade()
	knife.hide()
	me.grabbing[0].get_child(0).add_child(knife)
	parasite.taken()

# Whether now is the moment.
func ready() -> bool:
	return how == "hold" and t >= opens and t <= opens + LASTS

func press() -> void:
	var mashing := let_be < STILL
	let_be = 0.0
	if how != "hold" or t < DEAF:
		return
	if not ready():
		if not mashing:
			miss(true)
		return
	how = "stab"
	t = 0.0

func miss(too_early: bool) -> void:
	early = too_early
	how = "slip"
	t = 0.0
	arena.play("slip", null, 1.2 if early else 0.88)
	if is_instance_valid(parasite) and parasite.in_hand:
		parasite.slip()
	parasite = null
	var side: float = [-1.0, 1.0].pick_random() # the parasite pulled the player off balance
	me.neck.speed += Vector3(-2.2, side * 1.4, side * 2.6)
	me.body.speed += Vector3(side * 1.1, -0.7, -0.9)
	me.velocity += me.basis * Vector3(side * 1.6, 0, -1.2)

# Something that happens once, at that time.
func once(when: float) -> bool:
	if t < when or when in happened:
		return false
	happened[when] = true
	return true

func step(delta: float) -> void:
	if how == "":
		return
	t += delta
	let_be += delta
	var gone: bool = not is_instance_valid(parasite) or not parasite.in_hand
	if gone and (how == "hold" or how == "stab" and t < ENDS[end].drops): # something else got the parasite
		lose()
	match how:
		"hold": hold(delta)
		"stab": call(end, delta)
		"slip":
			var out := early and t < 0.16 # you stab the air
			move(Vector3(-0.02, -0.06, -0.62) if out else BELT, Vector3(-0.6, 0.3, -0.7) if out else Vector3(0, 0.6, -0.8), delta, 26 if out else 9)
			let_go(delta)
			if t > SLIPS:
				finish()

# Something got the player, or the parasite: the player loses hold of the parasite.
func lose() -> void:
	if how == "slip":
		return
	if is_instance_valid(parasite) and parasite.in_hand:
		if parasite.health > 0:
			parasite.slip()
		else:
			parasite.drop_dead(Vector3.ZERO)
	how = "slip"
	early = false
	parasite = null
	t = 0.0

# Your left hand opens, and goes down out of sight.
# After a toss the hand goes on up first.
func let_go(delta: float) -> void:
	if how == "stab" and t < ENDS[end].drops + 0.24:
		var held: Vector3 = NECK + Vector3(-0.13, -0.02, 0.035) if end == "mouth" else LAP + Vector3(0, -0.075, -0.035)
		me.grabbing[1].position = me.grabbing[1].position.lerp(held + swing(), 1 - exp(-delta * 34))
		me.grabbing[1].rotation = me.grabbing[1].rotation.lerp(Vector3(1.5, -0.2, -0.3), 1 - exp(-delta * 16)) # open, the back of the hand to the floor
		return
	var h: Node3D = me.grabbing[1]
	h.position = h.position.lerp(Vector3(-0.36, -0.7, -0.25), 1 - exp(-delta * 8))

func hold(delta: float) -> void:
	var up := smoothstep(opens - TELLS, opens, t) * (1 - smoothstep(opens + LASTS, opens + LASTS + 0.08, t))
	next_bite -= delta
	bites = maxf(bites - delta / 0.3, 0)
	if next_bite <= 0 and up <= 0: # at your face
		next_bite = randf_range(0.24, 0.42)
		bites = 1.0
		arm.speed += Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.6), randf_range(0.7, 1.3))
		head.speed += Vector3(randf_range(-4, 2), randf_range(-5, 5), randf_range(-5, 5))
		me.neck.speed += Vector3(randf_range(-0.2, 0.5), randf_range(-0.4, 0.4), randf_range(-0.5, 0.5))
		arena.play("clench", null, randf_range(0.91, 1.14))
	if once(0.2):
		knife.show()
		arena.play("unsheathe", null, 1.0)
	if up > 0 and "rears" not in happened:
		happened.rears = true
		arena.play("rear", null, 1.0)
	carry(delta, REARS * up + Vector3(0, 0, hangs * (1 - up)) + Vector3(sin(t * 17), sin(t * 13 + 1), sin(t * 11)) * 0.12 * (1 - up), lerpf(1.0, 0.04, up), 0.0)
	parasite.gape(lerpf(0.08, 0.24, up), lerpf(bites, 0.3, up), t)
	var steady := Vector3(sin(t * 5.1), sin(t * 6.7 + 1), 0) * 0.006
	if t < 0.19:
		move(BELT, Vector3(0, 0.6, -0.8), delta, 16)
	else: # and up with the knife, waiting for the open mouth
		move(READY.lerp(RAISED, up) + steady, (jaws() - at).normalized(), delta, 13)
	if t > opens + LASTS + 0.05:
		miss(false)

# Down the parasite's throat, and twist.
func mouth(delta: float) -> void:
	var e: Dictionary = ENDS.mouth
	var dead: bool = t >= e.hangs
	if once(e.ins[0]):
		var from: Vector3 = me.camera.global_transform * jaws()
		spurt(from, me.camera.global_basis * Vector3(0.4, 0.8, 0.5).normalized(), 50)
		spurt(from + me.camera.global_basis * way * 0.3, me.camera.global_basis * way, 22) # and out the other side
		parasite.gush(18, Arena.BLOOD, 0.011)
		parasite.stain(4)
		bloody()
		arm.speed += way * 2.2
		head.speed += Vector3(-7, randf_range(-3, 3), randf_range(-3, 3))
		me.neck.speed += Vector3(-1.9, 0.6, 0.9)
		me.body.speed += Vector3(0.1, -0.7, -0.9)
		me.shake = maxf(me.shake, 0.7)
		arena.play("skewer")
	for k in TWISTS.size():
		if once(TWISTS[k]):
			arena.play("twist", null, 1.1 - k * 0.1)
			arena.play("whine", null, 1.09 - k * 0.18, 1 - k * 3)
			me.neck.speed += Vector3(randf_range(-0.5, 0.6), -0.9, -1.8 + k * 0.4)
			me.shake = maxf(me.shake, 0.55)
			arm.speed += Vector3(randf_range(-1.8, 1.8), randf_range(-0.6, 1.2), randf_range(-0.6, 0.8))
			head.speed += Vector3(randf_range(-6, 6), randf_range(-8, 8), -9)
		if once(TWISTS[k] + 0.07): # flesh comes off as the blade turns
			var from: Vector3 = me.camera.global_transform * jaws()
			spurt(from, me.camera.global_basis * Vector3(randf_range(-0.6, 0.8), 0.7, 0.4), 22)
			spurt(from, me.camera.global_basis * Vector3(randf_range(-0.7, 0.3), 0.8, 0.3), 9, Color("7c1c26"), 0.026)
			parasite.stain(2)
	dies(e)
	if once(e.out):
		arena.play("extract", null, 1.0)
	if t < e.drops:
		var stiff := smoothstep(e.ins[0] - 0.02, e.ins[0] + 0.02, t) * (1 - smoothstep(TWISTS[0] - 0.08, TWISTS[0], t))
		var hurts := 0.0
		for when: float in TWISTS:
			if t >= when:
				hurts = 3.6 * exp((when - t) * 3.5)
		var wild := 0.0 if dead or t < e.ins[0] else maxf(hurts, 0.5)
		if wild > 0.5: # the parasite whips about, and the player's arm with the parasite
			arm.speed += Vector3(sin(t * 31) * 1.3, sin(t * 23 + 2) * 0.7, sin(t * 27 + 4) * 0.7) * delta * 11 * wild
			head.speed += Vector3(sin(t * 29 + 1), sin(t * 37), sin(t * 25 + 3)) * delta * 45 * wild
		carry(delta, REARS * (1 - smoothstep(e.out, e.out + 0.25, t)) + Vector3(-0.5, 0.1, signf(hangs) * 0.7) * smoothstep(e.out + 0.05, e.out + 0.35, t), wild, stiff)
		if not dead: # the parasite bites on steel
			parasite.gape(0.24, 0.3 if t < e.ins[0] else 0.12 + 0.12 * absf(sin(t * 23)), t * (0.4 if stiff > 0 else 1.5))
			if t > TWISTS[0]: # the light in the parasite's eyes goes
				parasite.blink(fmod(t * 14, 1) > remap(t, TWISTS[0], e.hangs, 0.1, 0.95))
		elif t > e.out:
			parasite.slacken(delta)
	else:
		let_go(delta)
	turned = 0.0
	for when: float in TWISTS:
		turned += 0.75 * smoothstep(when, when + 0.1, t)
	var into: Vector3 = -parasite.facing() if parasite else way
	var inside: Vector3 = jaws() - into * 0.16 if parasite else at
	if t < e.ins[0] * 0.45: # a little further back first
		move(jaws() - into * 0.5, into, delta, 30)
	elif t < e.ins[0]:
		at = at.lerp(inside, inverse_lerp(e.ins[0] * 0.45, e.ins[0] + delta, t))
		way = way.slerp(into, 0.6).normalized()
	elif t < e.out:
		at = inside + into * 0.014 * sin(t * 26) * float(not dead)
		way = into
	else:
		after(e, delta, into)
	show_knife()
	if t > e.over:
		finish()

# Laid across your hand, and stabbed in the belly again and again.
func belly(delta: float) -> void:
	var e: Dictionary = ENDS.belly
	var dead: bool = t >= e.hangs
	var hurts := 0.0 # how much the parasite is in pain right now
	var next: int = e.ins.size() - 1 # the next stab, or the last stab
	for k: int in e.ins.size():
		var when: float = e.ins[k]
		if t < when:
			next = mini(next, k)
			continue
		hurts = maxf(hurts, FEELS[k] * exp((when - t) * 7))
		if once(when):
			var on: Vector3 = cut(k)
			parasite.stabbed(CUTS[k][0], on, 1.0 + 0.2 * float(k == 4))
			var from: Vector3 = me.camera.global_transform * on
			spurt(from, me.camera.global_basis * Vector3(randf_range(-0.5, 0.6), 0.8, 0.45), 34 - k * 3)
			spurt(from, me.camera.global_basis * Vector3(randf_range(-0.6, 0.6), 0.9, 0.2), 6, Color("7c1c26"), 0.024)
			parasite.gush(6, Arena.BLOOD, 0.01)
			parasite.stain(1 + k % 2)
			bloody()
			parasite.jerk(FEELS[k])
			arm.speed += Vector3(randf_range(-0.4, 0.4), -1.5, -0.7)
			me.neck.speed += Vector3(-1.3, randf_range(-0.4, 0.4), randf_range(-0.7, 0.7))
			me.body.speed += Vector3(0, -0.3, -0.25)
			me.shake = maxf(me.shake, 0.5)
			arena.play("stab%d" % k, null, 1.0, 3.0 - k * 0.47)
			if k < 4:
				arena.play("whine", null, 1.18 - k * 0.09, 3 - k * 3)
	dies(e)
	if t < e.drops:
		arm.step(Vector3.ZERO, delta)
		arm.at = arm.at.limit_length(0.12)
		var laid := smoothstep(0, 0.26, t)
		var here := NECK.lerp(LAP, laid) + arm.at + swing()
		me.grabbing[1].position = me.grabbing[1].position.lerp(here + Vector3(0.0, -0.075, -0.035) * laid, 1 - exp(-delta * 30))
		me.grabbing[1].rotation = Vector3(0.45, -0.15, -0.55).lerp(Vector3(0.9, -0.5, -1.2), laid)
		parasite.cradle(here, laid, 0.0 if dead else maxf(hurts, 0.12), dead, delta)
		if not dead:
			parasite.gape(0.1, clampf(1 - hurts, 0, 1), t * (0.5 + hurts))
			if t > e.ins[2]:
				parasite.blink(fmod(t * 14, 1) > remap(t, e.ins[2], e.hangs, 0.1, 0.95))
		else:
			parasite.slacken(delta)
	else:
		let_go(delta)
	turned = 0.0
	var into := DOWN.normalized()
	var on := cut(next)
	var in_there := on - into * (0.075 + LONG * 0.36)
	if t < e.out:
		var when: float = e.ins[next]
		var back := in_there - into * (0.17 if t < when else 0.0) + Vector3(0.03, 0.02, 0.05)
		way = way.slerp(into, 1 - exp(-delta * 30)).normalized()
		if t < when and when - t < 0.055: # in goes the blade
			at = at.lerp(in_there, 1 - (when - t) / 0.055 * 0.6)
		elif t >= when:
			at = in_there
		elif next > 0 and t - e.ins[next - 1] < 0.035: # stuck in the last one for a moment
			at = cut(next - 1) - into * (0.075 + LONG * 0.36)
		else:
			at = at.lerp(back, 1 - exp(-delta * 38))
	else:
		after(e, delta, into)
	show_knife()
	if t > e.over:
		finish()

# The parasite is dead, all at once.
func dies(e: Dictionary) -> void:
	if once(e.hangs):
		arena.play("fold", null, 1.0)
		parasite.finish()
	if once(e.drops - 0.34): # the player goes down with the parasite, and comes up with the parasite
		me.body.speed += Vector3(-0.15, -0.9, 0.1)
		me.neck.speed += Vector3(-0.8, 0.3, 0.3)
	if once(e.drops - 0.13):
		arena.play("toss", null, 1.0)
		me.body.speed += Vector3(0.1, 1.3, -0.5)
		me.neck.speed += Vector3(1.3, -0.4, -0.3)
	if once(e.drops):
		arena.play("slip", null, 0.74, -7)
		parasite.drop_dead(me.velocity + me.basis * Vector3(randf_range(-0.4, 0.4), 3.3, -2.9))
		parasite = null

# The knife comes out, the player looks at the knife for a moment, and puts the knife away.
func after(e: Dictionary, delta: float, into: Vector3) -> void:
	if t < e.out + 0.16:
		move(at - into * 0.07, into, delta, 18)
	elif t < e.drops:
		move(Vector3(0.14, -0.16, -0.4), Vector3(-0.3, 0.93, -0.2), delta, 11)
	else:
		move(BELT, Vector3(0.1, 0.8, -0.6), delta, 10)

# Where the blade goes in, as the player's eyes see the place: the parasite's mouth, or the next place on the belly.
func jaws() -> Vector3:
	return parasite.links[0].position + parasite.facing() * 0.09

func cut(k: int) -> Vector3:
	if not is_instance_valid(parasite):
		return LAP
	var link: Node3D = parasite.links[CUTS[k][0]]
	return link.transform * Vector3(CUTS[k][1], -parasite.LINKS[CUTS[k][0]] * 0.4, 0)

# Holds the parasite there. to: how the parasite's head is turned. wild: how hard the parasite fights, 0 when the parasite is dead. stiff: straight as a rod.
func carry(delta: float, to: Vector3, wild: float, stiff: float) -> void:
	var dead: bool = parasite.health <= 0
	arm.step(Vector3.ZERO if not dead else Vector3(0, -0.12, 0) if t < ENDS[end].hangs + 0.13 else Vector3(-0.02, 0.12, 0.02), delta, 0.6 if dead else 1.0) # all the parasite's weight at once, and then the player holds the parasite up
	arm.at = arm.at.limit_length(0.16)
	head.step(to, delta, 0.35 if dead else 1.0)
	me.grabbing[1].position = me.grabbing[1].position.lerp(neck() + Vector3(-0.13, -0.02, 0.035), 1 - exp(-delta * 30))
	me.grabbing[1].rotation = Vector3(0.45, -0.15, -0.55) + Vector3(0, 0, head.at.z * 0.4)
	parasite.dangle(neck(), head.at, wild, stiff, delta)

func neck() -> Vector3:
	return NECK + arm.at + swing()

func swing() -> Vector3:
	return Armory.along(TOSS, t - ENDS[end].drops)[0] if how == "stab" else Vector3.ZERO

func move(to: Vector3, points: Vector3, delta: float, fast: float) -> void:
	at = at.lerp(to, 1 - exp(-delta * fast))
	way = way.slerp(points.normalized(), 1 - exp(-delta * fast)).normalized()
	show_knife()

func show_knife() -> void:
	var h: Node3D = me.grabbing[0]
	h.basis = Basis(way, -turned) * Basis.looking_at(way, Vector3(0.25, 1, 0.3)) * Basis.looking_at(EDGE, Vector3.UP).inverse()
	h.position = at

# Blood out of the wound in small blocks: big blocks this near would be all the player sees.
func spurt(from: Vector3, out: Vector3, many: int, color := Arena.BLOOD, size := 0.016) -> void:
	var b = arena.burst(from, color, many, size)
	b.shine = 0
	b.direction = out
	b.spread = 40
	b.slowest = 0.6
	b.fastest = 3.4
	b.smallest = 0.4
	arena.stains.drip(from + out * randf_range(0, 0.6), 0.3)

func bloody() -> void:
	knife.get_child(1).show()

func finish() -> void:
	how = ""
	for h in me.grabbing:
		h.queue_free()
	me.grabbing.clear()
	me.drawn = 0

# --- What the knife is made of ---

# A big old knife. The handle goes through the player's fist, and the blade points where EDGE says.
static func blade() -> Node3D:
	if made.is_empty():
		make()
	var root := Node3D.new()
	root.basis = Basis.looking_at(EDGE, Vector3.UP)
	for n: String in ["knife", "blood"]:
		var m := MeshInstance3D.new()
		m.mesh = made[n]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = n == "knife"
		root.add_child(m)
	return root

static func make() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var steel := [Arena.matte(Color("3a3f45")), Arena.matte(Color("2c3035")), Arena.matte(Color("4a4a46")), Arena.matte(Color("5a3a26"))] # rust in the last
	var sharp := Arena.matte(Color("aab2b6"))
	var cloth := [Arena.matte(Color("8a7a5c")), Arena.matte(Color("6e5f46")), Arena.matte(Color("5a1a16"))]
	var red := [Arena.matte(Color("6e0606")), Arena.matte(Color("4a0404")), Arena.matte(Color("8a1210"))]
	var root := Node3D.new()
	var wet := Node3D.new()
	const B := 0.0125
	for i in 10: # wrapped, and never quite straight
		root.add_child(Arena.mesh_box(Vector3(0.03, 0.038, 0.0135) * rng.randf_range(0.92, 1.1), cloth[i % 2 if i != 6 else 2], Vector3(0, 0, 0.066 - i * 0.0135)))
	root.add_child(Arena.mesh_box(Vector3(0.032, 0.042, 0.018), steel[1], Vector3(0, 0, 0.08)))
	root.add_child(Arena.mesh_box(Vector3(0.03, 0.105, 0.016), steel[2], Vector3(0, 0, -0.07)))
	var many := roundi(LONG / B)
	for i in many:
		var tip := many - i # the blade's back slopes down to the point
		var high := mini(5, tip)
		for j in high:
			var edge := j == 0
			if edge and i in [5, 11, 12]: # notches
				continue
			var z := -0.08 - i * B
			var y := -0.028 + j * B
			root.add_child(Arena.mesh_box(Vector3(0.006 if edge else 0.012, B, B), sharp if edge else steel[3 if rng.randf() < 0.13 else rng.randi() % 3], Vector3(0, y, z)))
			if i > 3 and rng.randf() < 0.72:
				wet.add_child(Arena.mesh_box(Vector3(0.015, B * rng.randf_range(0.8, 1.15), B * 1.05), red[rng.randi() % 3], Vector3(0, y, z)))
	for i in 9: # and on your glove
		wet.add_child(Arena.mesh_box(Vector3(rng.randf_range(0.012, 0.03), rng.randf_range(0.01, 0.024), rng.randf_range(0.012, 0.03)), red[i % 3], Vector3([-0.044, 0.05][i % 2], rng.randf_range(-0.04, 0.045), rng.randf_range(-0.035, 0.045))))
	made.knife = Arena.merge(root).mesh
	made.blood = Arena.merge(wet).mesh
	root.free()
	wet.free()
	var hole := Node3D.new()
	for i in 11: # a wound: ragged and wet, and black in the middle
		var a := i * TAU / 11
		var far := rng.randf_range(0.024, 0.04)
		hole.add_child(Arena.mesh_box(Vector3(0.02, 0.02, 0.016) * rng.randf_range(0.8, 1.3), red[i % 3], Vector3(cos(a) * far, sin(a) * far * 1.3, rng.randf_range(0, 0.008))))
	hole.add_child(Arena.mesh_box(Vector3(0.05, 0.07, 0.012), Arena.matte(Color("120204")), Vector3.ZERO))
	made.wound = Arena.merge(hole).mesh
	hole.free()
