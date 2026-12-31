extends RefCounted
# TINY NIGHT (issue 84, number 49): THE TAILOR's curse makes the player as small as a rat (tailor.gd). The world stays as the world is, and one number, `k`, says how
# big the player is: the player's node is scaled by that, and so are reach, steps and body for the physics engine. Two things don't follow the node: the camera, which
# never has a scale, so the gun would stay as big as before, and the arms and legs, which are placed in the world. Both are worked out as usual, and then drawn
# smaller around the player's feet (`shows`). A friend's machine gets the usual pose and shrinks the pose there (`usual`, mate.gd).
# A thread runs from the player to the spool on the boss. Shoot the spool, and the thread tears: the player grows at once.

const SMALL := 0.1
const TAKES := 0.55 # seconds to shrink and to grow
const FAST := 0.36 # share of the usual speed: small, quick steps
const HOP := 0.5 # and of a jump: some 35 cm, onto a book or a spool
const WEAK := 0.3 # what a shot out of the tiny gun does
const NEAR := 0.004 # the camera sees that near
const SHAKES := 4.5 # metres in which each step of an enemy shakes the ground
const LAYER := 1 << 11 # what only a tiny player bumps into: things that lie about and that nobody else would notice (tailor.gd)
const Holds := preload("res://game/holds.gd")

var me: CharacterBody3D
var k := 1.0
var left := 0.0 # seconds of the curse
var by: Node3D # THE TAILOR
var usual_near := 0.03
var strides := {} # an enemy: which half of a step the enemy is in
var drawn := Transform3D() # around the feet: from the usual pose to the small one

func _init(player: CharacterBody3D) -> void:
	me = player

func on() -> bool:
	return left > 0

func is_small() -> bool:
	return k < 0.99

func share() -> float:
	return (1.0 - k) / (1.0 - SMALL)

# How much faster the player walks than the size says.
func hurry() -> float:
	return lerpf(1.0, FAST, share()) / k

func fast() -> float:
	return lerpf(1.0, FAST, share())

func hop() -> float:
	return lerpf(1.0, HOP, share())

func shot(damage: float) -> float:
	return damage * lerpf(1.0, WEAK, share())

func begins(who: Node3D, secs: float) -> void:
	if on() or me.suit or me.down or me.arena.over:
		return
	for held: String in me.holds.now(): # whatever the player has in the left hand falls down
		me.holds.drop(held)
	if not me.holds.take("small", self):
		return
	by = who
	left = secs
	strides.clear()
	me.shake = 1.4
	me.arena.play("gulp", null, 1.5)
	me.arena.play("shade", null, 1.8, 3)

func ends() -> void:
	if on():
		left = 0.0
		me.arena.play("air_out", null, 0.7, 3)
		me.rattle(1.0)
	me.holds.end("small")

func let_go() -> void: # something stronger has the player, or the player is dead
	left = 0.0

func step(delta: float) -> void:
	left = maxf(left - delta, 0)
	if on() and (not is_instance_valid(by) or by.health <= 0 or me.arena.over or me.down):
		left = 0.0
	if not on() and me.holds.on.get("small") == self:
		ends()
	if not on() and k == 1.0:
		return
	var was := k
	k = move_toward(k, SMALL if on() else 1.0, delta / TAKES * (1 - SMALL))
	if k > was and not has_room(): # under a table the player stays small until there is room
		k = was
	me.scale = Vector3.ONE * k
	me.camera.near = lerpf(usual_near, NEAR, share())
	me.collision_mask = me.MEETS | (LAYER if on() else 0)
	if on():
		feels_steps()

func has_room() -> bool:
	return not me.test_move(Transform3D(Basis.from_scale(Vector3.ONE * minf(k + 0.03, 1.0)), me.global_position + Vector3.UP * 0.03), Vector3.UP * 0.02)

# An ordinary zombie shakes the ground, and kicks away a player who is under the boots.
func feels_steps() -> void:
	for e: Node3D in me.arena.near(me.position, SHAKES):
		if e.rising > 0 or e.velocity.length() < 0.3:
			continue
		var half := int(e.stride / PI)
		var id: int = e.get_instance_id()
		if strides.get(id, half) != half:
			var far: float = Vector2(e.position.x - me.position.x, e.position.z - me.position.z).length()
			me.rattle(0.9 * (1 - far / SHAKES) * e.size)
			me.arena.play("stomp", e.position, 0.7, -6 + 6 * (1 - far / SHAKES))
			me.body.speed.y -= 0.9 * (1 - far / SHAKES)
			if far < 0.4 * e.size and me.dodged > me.DODGE.safe:
				me.hurt(9, e.position)
				me.velocity += ((me.position - e.position) * Vector3(1, 0, 1)).normalized() * 3.0 + Vector3.UP * 1.6
		strides[id] = half

# --- What is drawn ---

# Works out the arms and legs of a player of the usual size, and draws all that smaller around the feet. base: where the player's feet are in this frame.
func shows(work: Callable, base: Vector3) -> void:
	if not is_small():
		if me.limbs.transform != Transform3D.IDENTITY:
			me.limbs.transform = Transform3D.IDENTITY
		work.call()
		return
	me.scale = Vector3.ONE
	me.limbs.transform = Transform3D.IDENTITY
	work.call()
	me.scale = Vector3.ONE * k
	drawn = Transform3D(Basis.from_scale(Vector3.ONE * k), base * (1 - k))
	me.limbs.transform = drawn
	me.gun.transform = Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO) * me.gun.transform

# Where a part of the player would be if the player were as big as usual, for friends.
func usual(at: Transform3D) -> Transform3D:
	return drawn.affine_inverse() * at if is_small() else at

# F: a pistol that lies about is a cannon now.
func use() -> void:
	var gun: Dictionary = by.pistol_near(me.position) if on() and is_instance_valid(by) else {}
	if gun:
		by.fires(gun)

func says() -> String:
	if not on() or not is_instance_valid(by):
		return ""
	return "[F] FIRE THE PISTOL" if by.pistol_near(me.position) else "SHOOT THE RED SPOOL"
