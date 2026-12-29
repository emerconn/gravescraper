extends "res://game/hauler.gd"
# An enemy that falls along with the player (freefall.gd). The enemy tumbles, finds the player, swims through the air to the player on the belly, gets hold of a
# leg or of the coat, and bites. V kicks the enemy off, a shot does the same, and an enemy that touches the wall racing past bursts on the wall. The hauler
# (hauler.gd) already knows how an enemy lies in the air and what the arms do: `dives` is swimming here, `clings` holding on, `spins` tumbling. `at` is where the hips are in the world.

const REACHES := 0.75 # metres to the place on the player where the enemy holds on
const HOLDS := 2 # kicks
const BITES := 1.5 # seconds
const HURTS := 0.55 # of what the enemy's blow does on a floor
const TIRES := 1.6 # seconds an enemy only tumbles after a kick

var fall: Node3D # freefall.gd
var place_ := "" # what the enemy holds
var after := 1.0 # seconds until the enemy has found out where the player is
var bites := 0.0
var weaves := randf() * TAU
var hunts: CharacterBody3D # the player at this machine

func _init(of: RefCounted, who: CharacterBody3D, from: Vector3, by: Vector3) -> void:
	super(of, who, 0)
	fall = arena.freefall
	hunts = me
	faces = true
	at = from
	fast = by
	tilt = randf_range(-0.6, 0.6)
	after = randf_range(0.8, 2.6)
	mood = "spins"
	e.think = 0
	e.vaults = Vector3.ZERO
	if randf() < 0.4:
		arena.play("falling_cry", at, e.throat)

func let_go(_falls := true) -> void:
	fall.leaves(self)
	super(_falls)
	if is_instance_valid(e) and e.health <= 0:
		e.kick = fast * 0.5 + Vector3.UP * 3.0

func is_down() -> bool: # the hands or the legs are gone: such an enemy only falls
	return e.is_lost(3) and e.is_lost(5) or e.is_lost(1)

func shaken(much: float) -> void:
	wobble += much
	e.flinch = 1.0
	if mood == "clings" and wobble >= 0.7:
		thrown((at - me.position).normalized() * 6.0)

func lets_go_of_you() -> void:
	if mood != "spins":
		thrown((at - me.position).normalized() * 3.0)

# The player's boot, or whatever else gets the enemy off the player.
func thrown(by: Vector3) -> void:
	fall.leaves(self)
	place_ = ""
	wobble = 0.0
	kicks = 0
	fast = by
	after = TIRES + randf()
	mood = "spins"
	t = 0.0
	arena.play("spin_away", at, e.throat)

func kicked() -> void:
	super()
	if still() and mood == "clings" and (kicks >= HOLDS or e.kind == "runner"):
		thrown(-me.camera.global_basis.z * 8.5 + Vector3.DOWN * 1.5)

func moves(delta: float) -> void:
	at += fast * delta
	fall.keeps_apart(self, delta)
	for of: Array in [[at, me.position + Vector3.UP * clampf(at.y - me.position.y, 0.2, 1.7), 0.7], [at + e.body.global_basis.y.normalized() * 0.85, me.camera.global_position, 0.6]]: # hips and face: an enemy that swam right through the player's head was all the player saw
		var off: Vector3 = of[0] - of[1]
		if off.length() < of[2]:
			at += (off.normalized() if off.length() > 0.01 else -me.basis.z) * (of[2] - off.length())
	if fall.hits_wall(at, 0.45): # the wall goes by at 90 km/h
		fall.bursts(self)

func turned_to(what: Vector3) -> float:
	return atan2(at.x - what.x, at.z - what.z)

# Over and over, with arms and legs all over the place.
func spins(delta: float) -> void:
	fast = fast.lerp(Vector3(sin(clock * 0.7), sin(clock * 0.9 + weaves) * 0.8, cos(clock * 0.6)), 1 - exp(-delta * 0.9))
	moves(delta)
	if not still():
		return
	spins_by += delta * (2.4 + 3.0 * maxf(1 - t, 0))
	place(sin(spins_by * 0.7 + weaves) * 1.9, e.rotation.y + delta * (0.8 + 2.0 * maxf(1 - t, 0)))
	flails(1.3)
	if t > after and not is_down() and fall.is_falling():
		turn_to("dives")
		if randf() < 0.5:
			arena.play("snarl", at, e.throat)

# On the belly, both arms out to the player, legs kicking.
func dives(delta: float) -> void:
	if place_ == "":
		place_ = fall.finds_place(self)
	var goal: Vector3 = where(place_) if place_ else me.position + Vector3(cos(clock * 0.5 + weaves), sin(clock * 0.4 + weaves * 2) * 0.6, sin(clock * 0.5 + weaves)) * 3.6
	var to := goal - at
	var far := to.length()
	var quick := clampf(e.speed * 1.5, 3.4, 6.4) * (0.75 + 0.35 * sin(clock * 5.0)) # stroke by stroke
	var want := to.limit_length(1.0) * quick + Vector3(sin(clock * 1.3 + weaves), cos(clock * 1.7 + weaves), 0) * minf(far * 0.12, 0.9)
	fast = fast.lerp(want, 1 - exp(-delta * (1.8 if far > 2 else 5.0)))
	moves(delta)
	if not still():
		return
	var eyes: Vector3 = me.camera.global_position
	var lies := clampf(-1.25 - atan2(eyes.y - at.y, Vector2(eyes.x - at.x, eyes.z - at.z).length()) * -0.8, -2.2, 0.1)
	place(lerpf(tilt, lerpf(-0.35, lies, smoothstep(0.8, 2.6, far)), 0.07), lerp_angle(e.rotation.y, turned_to(eyes), 0.1))
	flails(1.0)
	stares(0.3)
	for i in 2:
		var stroke := sin(clock * 5.0 + i * PI)
		if far < 3.2 or stroke > 0.2:
			puts(3 + i * 2, eyes + Vector3(0, -0.4, 0) + me.basis.x * (0.25 - 0.5 * i), Vector3(i * 2 - 1, 0.3, 0.5), 0.12)
	if place_ and far < REACHES and fall.is_falling():
		turn_to("clings")
		bites = 0.7
		arena.play("coat_fists" if place_ == "coat" else "ankle_jolt")
		me.shake = maxf(me.shake, 0.9)
		me.neck.speed += Vector3(1.2, randf_range(-1, 1), randf_range(-1.6, 1.6))
		fall.taken(self)
	elif t > 9.0: # and never for ever after the same place
		fall.leaves(self)
		place_ = ""
		t = 0.0

# Where the enemy's hips are when the enemy holds the player there.
func where(what: String) -> Vector3:
	var ahead: Vector3 = -me.basis.z
	if what == "coat":
		var eyes: Vector3 = me.position + Vector3.UP * 1.5
		return eyes + ahead * 0.74 + me.basis.x * 0.12 + Vector3.DOWN * 1.02
	return me.position + ahead * 0.62 + me.basis.x * (0.34 if what == "right" else -0.34) + Vector3.DOWN * 0.62

func clings(delta: float) -> void:
	fast = Vector3.ZERO
	at = at.lerp(where(place_), 0.25) + Vector3(randfn(0, 0.006), randfn(0, 0.006), randfn(0, 0.006))
	var target: Vector3 = me.camera.global_position if place_ == "coat" else me.position + Vector3.UP * 0.75
	place(lerpf(tilt, (-0.2 if place_ == "coat" else -0.42) + 0.12 * sin(clock * 3.1), 0.12), turned_to(me.position))
	flails(0.7)
	bites -= delta
	var into := smoothstep(0.35, 0.0, absf(bites)) # the head goes back, and in
	stares(0.4, target)
	e.turn(1, 0.5 - 0.9 * into, 0, 0.2 * sin(clock * 9) * into, 0.3)
	for i in 2:
		var hold: Vector3 = me.camera.global_position + Vector3(0, -0.3, 0) + me.basis.x * (0.16 - 0.32 * i) if place_ == "coat" else me.position + Vector3(0, 0.28 + 0.16 * i, 0) + me.basis.x * (0.12 if place_ == "right" else -0.12)
		puts(3 + i * 2, hold, Vector3(i * 2 - 1, 0.3, 0.5), 0.5)
	if fall.hits_wall(at, 0.35): # the player has steered the enemy into the wall
		fall.bursts(self)
		return
	if bites <= 0 and not me.fall.helpless():
		bites = BITES + randf() * 0.6
		me.hurt(maxi(int(e.damage * HURTS), 1), e.position, true)
		arena.play("leg_bite" if place_ != "coat" else "ear_bite", null, e.throat)
		arena.burst(target.lerp(at, 0.3), Arena.BLOOD, 26, 0.05).gravity = 6.0
		me.neck.speed += Vector3(randf_range(-1, 1.5), randf_range(-1, 1), randf_range(-2, 2))
