extends RefCounted
# A zombie at the end of the player's arm, by the throat. The zombie wants to eat the player more than any zombie behind does: the zombie holds on to the player's sleeve,
# snaps at the player, and now and then the zombie's other hand gets through. What comes from ahead hits the zombie and not the player, and takes the zombie apart, until all
# the player is holding is an arm, or a head that still snaps (club.gd). The coming apart is the only clock there is, and the player's own shots wind the clock up as well:
# the shots go past the zombie's ear, or right through the zombie's face if the player's gun points there.
# F lets go of the zombie, V kicks the zombie off, and the right mouse button puts the player's gun under the zombie's chin.
#
# The kind of zombie decides the use: the floater hangs over the player by one leg like a balloon, about to burst (throw the floater), a spitter
# faces away from the player and spits where the player looks, a frozen zombie slides, and a burning zombie sets fire to every enemy the burning zombie touches (the fire is
# smith.gd's). A host the player kicks away hatches where the host lands, but blows open the host's chest, and then the player has a moment before the parasite in
# there comes out at the player. And a parasite that leaps at the player from ahead lands on the zombie's back (`rider`), and climbs over the zombie's head to the player's.
#
# enemy.gd calls `step` instead of the zombie's own `step`, `show_at` puts the zombie at the end of the player's arm for every frame, and the player's fist goes where `fist`
# says (limbs.gd). The held zombie never collides with anything: `room` pulls the zombie in at a wall, and pushes the player back if that isn't enough.

const Arena := preload("res://game/arena.gd")
const Gore := preload("res://game/gore.gd")
const Orb := preload("res://game/orb.gd")
const Club := preload("res://game/club.gd")
const Wounds := preload("res://game/wounds.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const KINDS := Arena.Enemy.PEOPLE + ["floater"] # nobody holds a brute like that
const FAR := 0.86 # metres from the player's eyes to the zombie's neck: as far as an arm goes
const TOES := 0.09 # the player holds the zombie up that far, so the zombie stands on tiptoe
const ASIDE := 0.46 # and how far to the left the zombie is, in radians, so the player can shoot past the zombie's ear
const LEAST := 0.52 # nearer than that the zombie can't come, not even between the player and a wall
const CLOSES := 0.13 # seconds until your fist is there
const SURE := 0.4 # and until F lets go of the zombie again
const COVERS := 0.42 # what comes from further to the side than this gets past the zombie
const HARD := 1.5 # times as hard as enemies usually hit, and the zombie is torn out of the player's hand
const TRAILS := 0.6 # how far the zombie can hang behind when the player turns, in radians
const KICK := {speed = 14.0, cost = 0.1, lands = 0.09, over = 0.44}
const CLAWS := {first = 3.4, again = [2.2, 3.4], winds = 0.5, over = 0.85} # when the zombie's other hand comes for the player
const SPITS := {first = 0.5, again = 1.0, speed = 17.0}
const FUSE := 0.55 # how much slower a bloated one swells in your hand than over your head
const LIFTS := 0.42 # and how much further up the player holds the zombie when the player looks up: over the player's head, against what comes from there
const BURNS := [0.7, 4] # every so many seconds one that burns costs you this much
const HEIGHT := 1.3 # of the zombie's throat over the floor, when the zombie has no legs to stand on
const OPENS := 3 # blows until the player sees what a host has in the chest
const HATCHES := 1.9 # seconds from then on until the parasite comes out at the player
const SHOWS := 0.2 # and how much further up the player holds the host meanwhile, to see what the host has in the chest
const FLAT := Vector3(1, 0, 1)

var me: CharacterBody3D
var arena: Node3D
var captive: CharacterBody3D
var t := 0.0
var over := false
var hushes := 0.0 # seconds before the tag says anything
var by_leg := false # a balloon
var back_to_you := false
var from := Vector2.ZERO # how far to the side and away the zombie was
var turned := 0.0 # the zombie is turned round by that much
var lag := 0.0 # how far the zombie hangs behind when the player turns
var lag_speed := 0.0
var yaw_was := 0.0
var press := Arena.Player.Spring.new(90, 11) # x: nearer to the player, because the zombie pushes, y: down, because the zombie is heavy
var squeezed := 0.0 # by a wall behind the zombie
var low := 0.0 # what the zombie stands on, under the player's feet
var was := Vector3.INF
var next_snap := 0.7
var snap := 9.0 # seconds since the zombie last lunged at the player's face
var next_claw: float = CLAWS.first
var claw := 9.0
var next_heave := 1.6 # when both hands push against the player's fist
var heave := 9.0 # and seconds since then
var next_spit: float = SPITS.first
var next_noise := 0.9
var next_burn := 0.6
var chin := 0.0 # how far the player's gun is under the zombie's chin, 0-1
var own := false # the held zombie is hitting the player
var torn := 0 # how many blows the zombie has taken for the player
var kick_bomb := false # you pressed V before your fist had closed
var door: Variant = null # the shut one you reach through
var hatching := -1.0 # seconds until what's in a host comes out
var rider: Node3D # a parasite on the zombie's back (leech.gd)
var clock := randf() * 9
var bulk: CapsuleShape3D # how much room the zombie needs

# Whether the player's hand gets to the zombie: null if there's a wall, the cell of a shut door if a zombie is hammering on the door, or true.
static func way_to(e: Node3D, player: CharacterBody3D) -> Variant:
	var eyes: Vector3 = player.camera.global_position
	var hit: Dictionary = player.arena.ray(eyes, e.position + Vector3.UP * minf(1.3, eyes.y - e.position.y), Arena.WORLD)
	if not hit:
		return true
	if not hit.collider.has_meta("door") or player.arena.shell.doors[hit.collider.get_meta("door")].strain <= 0:
		return null
	return hit.collider.get_meta("door")

# Whether the player could hold this zombie. The player's arm decides how near (grabs.gd).
static func can_hold(e: Node3D, player: CharacterBody3D) -> bool:
	var off: Vector3 = e.position - player.position
	if off.length_squared() > 12 or e.kind not in KINDS or e.health <= 0 or e.clutch or e.upset or e.gear and e.gear.what == "axe": # that one you take by the haft
		return false
	if e.kind == "floater" and e.floats():
		return e.air > 0.5 and not e.burst_open and off.y > 0.8 and off.y < 2.6
	return absf(off.y) < 0.9 and e.pieces.size() >= e.own and e.rising <= 0 and e.parts.is_empty() and not e.crawling and not e.thrown and not e.stake and e.dying <= 0 and e.toppling <= 0 \
		and e.getting_up <= 0 and not e.sliding and not e.pieces[0].has("gone") and not e.pieces[1].has("gone")

func _init(player: CharacterBody3D, e: CharacterBody3D) -> void:
	me = player
	arena = me.arena
	if not me.holds.take("throat", self):
		return
	captive = e
	var through: Variant = way_to(e, me)
	door = through if through is Vector2i else null
	if arena.coop and not arena.coop.mine(e):
		arena.coop.take(e)
	by_leg = e.kind == "floater" and e.floats()
	back_to_you = e.kind == "spitter"
	var off: Vector3 = (e.position - me.position) * FLAT
	from = Vector2(angle_difference(me.rotation.y, atan2(-off.x, -off.z)), off.length())
	yaw_was = me.rotation.y
	low = e.position.y - me.position.y if not by_leg else 0.0
	if e.casting >= 0:
		e.stop_casting()
	e.clutch = self
	e.glides(false)
	e.collision_layer = Arena.PLAYER # so the player's own shots go past the zombie, and what's meant for the player meets the zombie
	e.strike = 9.0
	e.reeling = 0
	e.pinned = 0
	e.trip = 0
	e.velocity = Vector3.ZERO
	me.limbs.hold_on(fist, "fist")
	me.body.speed += Vector3(-0.2, -0.2, -0.9)
	me.torso.speed.y += 0.8
	arena.play("snatch_cloth", null, 1.15)

# --- For holds.gd ---

func still() -> bool:
	return is_instance_valid(captive) and captive.clutch == self and captive.health > 0 and captive.parts.is_empty()

# The lighter the zombie gets, the faster the player walks.
func pace() -> float:
	return lerpf(0.5, 0.72, clampf(torn / 7.0, 0, 1))

# One line, and one thing at a time: what's urgent, and otherwise whatever you haven't done yet.
func says() -> String:
	if t < hushes:
		return ""
	var hud = arena.hud
	if is_instance_valid(rider):
		return "[V] Kick both enemies off"
	if hatching > 0:
		return "[V] Kick the enemy off, before the parasite is out"
	if by_leg:
		return "[V] Throw the floater, before the floater bursts" if hud.learnt("throw") < 3 else ""
	if hud.learnt("tip") < 3 and at_edge(1.9):
		return "[F] Tip the enemy over the edge"
	if t < 0.4 or t > 6 or chin > 0:
		return ""
	if hud.learnt("kick") < 2:
		return "[V] Kick the enemy off" if not me.graft.worn() else "[V] Squeeze the enemy"
	if hud.learnt("chin") < 2 and not back_to_you:
		return "Right click puts your gun under the chin"
	return "[F] Let go of the enemy" if hud.learnt("throat") < 8 and hud.learnt("dropped") < 1 else ""

func use() -> void:
	if t > SURE and is_instance_valid(captive): # not the same F twice, if you were in a hurry
		drop()

# Something stronger has the player, the zombie is dead, or the zombie doesn't belong to the player any more.
# falls: the player lets the zombie drop, and nothing else throws the zombie.
func let_go(falls := true) -> void:
	if over:
		return
	over = true
	me.limbs.lets_go()
	me.holds.end("throat")
	if is_instance_valid(rider):
		rider.falls_off(ahead() * 2)
	if not is_instance_valid(captive) or captive.clutch != self:
		return
	captive.clutch = null
	captive.glides()
	captive.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * captive.size), Vector3.ZERO)
	captive.collision_layer = Arena.ENEMY if captive.health > 0 else Arena.DEAD
	captive.kept = 0
	captive.velocity = Vector3.ZERO
	captive.spots.fill(Vector3.INF)
	captive.attack = maxf(captive.attack, 0.9)
	captive.think = 0
	if captive.casting >= 0:
		captive.stop_casting()
	if captive.crawling:
		captive.set_hull()
	if falls and captive.health > 0 and captive.parts.is_empty() and not by_leg and captive.frozen <= 0: # at your feet
		captive.launch(ahead(), 1.2)

# Your hand opens.
func drop() -> void:
	arena.play("hand_slips", null, 0.85)
	arena.hud.learn.call("dropped")
	if at_edge(1.9) and not by_leg and captive.frozen <= 0: # over the edge the zombie goes, backwards
		var e := captive
		let_go(false)
		me.body.speed += Vector3(0, -0.3, -1.3)
		me.neck.speed.x -= 0.8
		arena.play("shield_heave", null, 0.82)
		arena.hud.learn.call("tip")
		if e.health > 0:
			tip(e)
		return
	else:
		arena.play("shield_slump", captive.position, 1.1, -4)
	let_go()

# Up and backwards over the parapet, heels last. For half a second no part of the zombie catches on the parapet.
func tip(e: CharacterBody3D) -> void:
	var there: Dictionary = e.Brink.edge(e, ahead(), 2.0)
	if there: # and the player's eyes go after the zombie
		me.ledge.looks_after(e)
		e.Brink.gape(arena, there.rim, e)
	e.launch(ahead(), 2.8)
	arena.play_for_all("tip_cry", e.position + Vector3.UP, e.throat)
	for b: RigidBody3D in e.parts:
		b.linear_velocity = ahead() * (0.8 + 3.2 * clampf((b.position.y - me.position.y) / 1.5, 0, 1)) + Vector3.UP * 4.7 # the zombie's head goes first
	if e.parts:
		Ragdoll.slips_through(e, 0.5)
		e.parts[0].angular_velocity = me.basis.x * -5

# Whether there's an edge right in front of the player, and only a parapet before the edge.
func at_edge(far: float) -> bool:
	var from_here := me.position + Vector3.UP * 0.7
	var hit: Dictionary = arena.ray(from_here, from_here + ahead() * far, Arena.WORLD)
	return hit and arena.ways.is_low_edge(hit.position + ahead() * 0.1)

# --- Where the zombie is ---

func ahead() -> Vector3:
	return -me.basis.z

# The way from the player to the zombie.
func way() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, me.rotation.y + aside())

func aside() -> float:
	return lerpf(from.x, ASIDE, smoothstep(CLOSES * 0.6, 0.36, t)) + lag

func distance() -> float:
	var to: float = (FAR + 0.24 * float(me.graft.worn()) if not by_leg else 0.62) - 0.2 * lifted() - clampf(press.at.x, -0.04, 0.2) - squeezed
	return maxf(lerpf(from.y, to, smoothstep(CLOSES * 0.6, 0.34, t)), LEAST - 0.05)

# Where the neck is, across the floor, from where you are at that moment.
func neck(base: Vector3) -> Vector3:
	return base + me.basis.x * me.lean * me.LEAN.x + way() * distance()

# Where the zombie's feet are, so that the zombie's throat is in the player's fist.
func stands(base: Vector3) -> Transform3D:
	var turn := Basis(Vector3.UP, me.rotation.y + aside() + PI + turned + sin(clock * 0.9) * 0.05)
	var of := held_part()
	var part: Transform3D = captive.in_body(of.node)
	var hold: Vector3 = part * grip_on(of)
	var at: Vector3 = neck(base) - turn * (hold * captive.size * FLAT)
	var high: float = hold.y * captive.size
	var floor_y := base.y + low
	if by_leg:
		at.y = lerpf(captive.position.y, base.y + 1.72 - press.at.y * 0.5 - high, smoothstep(0.05, 0.5, t))
	else:
		at.y = lerpf(floor_y, maxf(base.y + HEIGHT - high, floor_y), dangles()) + (TOES + SHOWS * smoothstep(0, 0.4, HATCHES - hatching) * float(hatching > 0)) * smoothstep(0.1, 0.5, t) * (1 - dangles()) - press.at.y * dangles() + LIFTS * lifted()
	return Transform3D(turn, at)

# How far the player holds the zombie up, 0-1.
func lifted() -> float:
	return smoothstep(0.35, 0.85, me.camera.rotation.x) * smoothstep(0.3, 0.6, t)

# 1 with nothing to stand on: both legs gone, held up, or no floor under the zombie.
func dangles() -> float:
	return clampf(lifted() + float(captive.pieces[2].has("gone") or captive.pieces[7].has("gone")) * 0.5 + float(captive.pieces[4].has("gone") or captive.pieces[9].has("gone")) * 0.5 + float(low < -0.5), 0, 1)

func held_part() -> Dictionary:
	if by_leg:
		return captive.pieces[7] if not captive.pieces[7].has("gone") else captive.pieces[9] if not captive.pieces[9].has("gone") else captive.pieces[0]
	return captive.pieces[1]

# Where on that part: the ankle, or the throat, right under the zombie's jaw.
func grip_on(of: Dictionary) -> Vector3:
	return Vector3(0, -0.24, 0) if by_leg and of != captive.pieces[0] else Vector3.ZERO

# Every frame, before the player's arms are drawn: the zombie hangs on the player's arm, not on the clock of the physics.
func show_at(base: Vector3, delta: float) -> void:
	delta = minf(delta, 0.05)
	var yaw := me.rotation.y
	lag = clampf(lag - angle_difference(yaw_was, yaw), -TRAILS, TRAILS)
	yaw_was = yaw
	var heavy := lerpf(1.0, 0.6, clampf(torn / 7.0, 0, 1))
	for i in 2:
		lag_speed += (-lag * 58 / heavy - lag_speed * 9.5) * delta / 2
		lag += lag_speed * delta / 2
	if not is_instance_valid(captive) or captive.clutch != self:
		return
	var at := stands(base)
	captive.body.global_transform = Transform3D(at.basis.scaled_local(Vector3.ONE * captive.size), at.origin)
	if is_instance_valid(rider):
		rider.sit(captive.pieces[1].node.global_transform)

# The player's fist. The fist goes round the front of the zombie's throat, under the chin, and no wrist bends.
func fist() -> Transform3D:
	if not is_instance_valid(captive):
		return me.limbs.held
	var of := held_part()
	var into := way()
	var at: Vector3 = of.node.global_transform * grip_on(of)
	if back_to_you: # by the scruff
		at += Vector3.UP * 0.04 - into * 0.1
	return me.limbs.clenched(at if by_leg else at - Vector3.UP * 0.02 - into * 0.15, into)

# --- Sixty times a second, instead of the zombie's own step ---

func step(delta: float) -> void:
	t += delta
	clock += delta
	snap += delta
	claw += delta
	heave += delta
	if t - delta < CLOSES and t >= CLOSES:
		closes()
	turned = lerpf(turned, PI if back_to_you else 2.5 if by_leg else 0.0, 1 - exp(-delta * 9) if t > CLOSES else 0.0)
	captive.kept = 1.0
	captive.reeling = 0
	captive.pinned = 0
	captive.toppling = 0
	captive.slow = 0
	room(delta)
	struggle(delta)
	if over: # the player or the zombie died
		return
	if hatching > 0:
		hatches(delta)
		if over:
			return
	press.step(Vector3(0.03 + 0.03 * sin(clock * 2.1), 0.02, 0), delta)
	var at := stands(me.position)
	if was == Vector3.INF:
		was = captive.position
	var moved := (at.origin - was) * FLAT
	captive.velocity = (moved / delta).limit_length(6)
	was = at.origin
	captive.position = at.origin
	captive.rotation.y = at.basis.get_euler().y
	captive.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * captive.size), Vector3.ZERO)
	if captive.frozen > 0:
		captive.frozen -= delta
		if captive.frozen <= 0:
			captive.tint()
	elif by_leg:
		captive.balloon(delta)
	else:
		pose(delta, moved.length())
	if not over: # the zombie may have died in the pose
		aim_at_chin(delta)

# The player's fist closes, and the player pulls the zombie in.
func closes() -> void:
	if door != null and arena.shell and door in arena.shell.doors: # right through the wood, and the zombie comes out by the hole
		arena.play("door_fist", captive.position + Vector3.UP)
		arena.shell.break_door(door, ahead())
		arena.hud.learn.call("punch")
		me.rattle(0.9)
		me.body.speed += Vector3(0, 0, -1.2)
	arena.play("neck_slap")
	arena.play("neck_lock", captive.mouth(), captive.throat)
	arena.hud.learn.call("throat")
	press.speed += Vector3(-1.4, 0.5, 0)
	captive.trunk.speed += Vector3(6, randf_range(-2, 2), randf_range(-2, 2))
	captive.jolt += Vector3(0.35, 0, 0)
	me.body.speed += Vector3(0.1, -0.5, 0.9)
	me.neck.speed += Vector3(-0.5, 0.2, 0.3)
	me.rattle(0.3)
	if kick_bomb:
		hit()

# What's behind the zombie keeps the zombie nearer to the player, and if there's no room at all the player gives way.
func room(delta: float) -> void:
	if not bulk:
		bulk = CapsuleShape3D.new()
		bulk.radius = 0.27
		bulk.height = 1.15
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = bulk
	ask.collision_mask = Arena.SOLID
	ask.transform.origin = me.position + Vector3.UP * (1.0 + maxf(low, 0))
	var reach := FAR + 0.05
	var to := way() * reach
	ask.motion = to
	var free: float = me.get_world_3d().direct_space_state.cast_motion(ask)[0] * reach
	squeezed = lerpf(squeezed, clampf(FAR - free, 0, FAR - LEAST), 1 - exp(-delta * 25))
	if free < LEAST - 0.02:
		me.velocity -= way() * maxf(me.velocity.dot(way()), 0)
		me.move_and_collide(-way() * minf(LEAST - free, 5 * delta))
	var under: Dictionary = arena.ray(neck(me.position) + Vector3.UP * 0.8, neck(me.position) + Vector3.DOWN * 1.4, Arena.SOLID)
	low = lerpf(low, clampf(under.position.y - me.position.y, -1, 0.6) if under else -1.0, 1 - exp(-delta * 9))

# What the zombie does to get at the player.
func struggle(delta: float) -> void:
	if captive.frozen > 0 or t < 0.3 or by_leg:
		return
	next_noise -= delta
	if next_noise <= 0:
		next_noise = randf_range(0.8, 1.5)
		arena.play("hold_air", null, randf_range(0.9, 1.1), -3)
		if randf() < 0.6:
			arena.play(Arena.Sfx.Foley.STRIKE.get(captive.kind, "snarl"), captive.mouth(), captive.throat * randf_range(0.9, 1.05), -4)
	if me.smith.fires.any(func(f: Array) -> bool: return is_same(f[0], captive)): # so does your sleeve
		next_burn -= delta
		if next_burn <= 0:
			next_burn = BURNS[0]
			own = true
			me.hurt(BURNS[1], captive.position)
			own = false
	if back_to_you:
		spit(delta)
		return
	next_snap -= delta * (1.5 if captive.kind == "runner" else 1.0)
	if next_snap <= 0: # the zombie lunges at the player's face, and the player's arm gives a little
		next_snap = randf_range(0.6, 1.6)
		snap = 0.0
		press.speed.x += randf_range(1.3, 2.1)
		me.body.speed += Vector3(0.05, -0.1, 0.35)
		me.arms.speed += Vector3(0.1, -0.1, 0.3)
		arena.play("nose_teeth", captive.mouth(), randf_range(0.8, 1.0), -2)
	next_heave -= delta
	if next_heave <= 0 and claw > CLAWS.over and next_claw > 0.7: # the zombie throws the whole body back, and the player's arm feels that
		next_heave = randf_range(1.7, 3.6)
		heave = 0.0
		arena.play_for_all("throat_push", captive.mouth(), captive.throat * randf_range(0.86, 1.09))
		press.speed += Vector3(-1.5, 0.5, 0)
		me.arms.speed += Vector3(-0.05, -0.12, -0.35)
		me.body.speed += Vector3(0.03, -0.05, -0.25)
	next_claw -= delta
	if next_claw <= 0:
		next_claw = randf_range(CLAWS.again[0], CLAWS.again[1])
		if not captive.armless(3):
			claw = 0.0
			arena.play("behind_fist", captive.position + Vector3.UP, captive.throat * (1.22 if captive.kind == "runner" else 1.0))
	if claw - delta < CLAWS.winds + 0.08 and claw >= CLAWS.winds + 0.08 and not captive.armless(3):
		own = true
		me.hurt(maxi(captive.damage / 2, 5), captive.position)
		own = false

# A held spitter faces away from the player, and spits wherever the player points the spitter.
func spit(delta: float) -> void:
	if captive.casting < 0:
		next_spit -= delta
		if next_spit <= 0:
			captive.casting = 0.0
			captive.throwing = -1
			captive.acid_breath = arena.play("acid_squeeze", captive.mouth(), captive.throat * 1.1)
		return
	var before: float = captive.casting
	captive.casting += delta
	if before < captive.CAST.gone and captive.casting >= captive.CAST.gone:
		var orb := Orb.new()
		orb.arena = arena
		orb.at_enemies = true
		orb.position = captive.mouth() + ahead() * 0.2
		var seen: Dictionary = arena.ray(me.camera.global_position, me.camera.global_position - me.camera.global_basis.z * 26, Arena.WORLD | Arena.ENEMY)
		orb.aim(seen.position if seen else me.camera.global_position - me.camera.global_basis.z * 26, SPITS.speed)
		arena.game.add_child(orb)
		if arena.coop:
			arena.coop.net.tell("spit", [orb.position, orb.velocity, false, true])
		arena.play("shield_spit", orb.position, 0.85, 2)
		press.speed.x += 1.3
		me.body.speed.z += 0.4
	if captive.casting >= captive.CAST.over:
		captive.stop_casting()
		next_spit = SPITS.again

# The zombie's feet step along with the player, the zombie's weight is on the player's arm, one hand holds on to the player's sleeve, and the other hand comes for the player's face.
func pose(delta: float, moved: float) -> void:
	captive.close = true
	captive.gaze = 0.0
	captive.off = 0.0
	captive.turning = angle_difference(0, lag_speed) * -0.5
	captive.stride += moved * TAU / captive.two_steps()
	captive.flinch = move_toward(captive.flinch, 0, 0.07)
	captive.jolt = captive.jolt.lerp(Vector3.ZERO, 0.1)
	captive.walk()
	if captive.brood:
		captive.brood.scale = Vector3.ONE * (1.15 + 0.2 * sin(clock * 5.3) * sin(clock * 2.1))
		captive.brood.rotation = Vector3(sin(clock * 3.7) * 0.4, sin(clock * 3.1) * 0.5, sin(clock * 4.3) * 0.4)
	var hangs := dangles()
	var lunge := sin(clampf(snap / 0.42, 0, 1) * PI)
	if hangs > 0: # the zombie hangs from the player's fist, and what's left of the zombie's legs kicks
		captive.turn(captive.HIPS, 0.15 * hangs - lag * 0.6, 0, lag * 1.2, 0.3)
		for k in 2:
			var beat := sin(clock * (7.1 if captive.pieces[7 + k * 2].has("gone") else 5.3) + k * PI)
			captive.turn(2 + k * 2, (0.35 + beat * 0.5) * hangs, 0, (k * 2 - 1) * 0.12, 0.35 * hangs)
			captive.turn(7 + k * 2, (-0.6 + beat * 0.4) * hangs, 0, 0, 0.35 * hangs)
	if back_to_you:
		if captive.casting >= 0:
			captive.cast_pose()
		else:
			for k in 2: # claws at the air, and back for your hand
				captive.turn(3 + k * 2, 1.3 + sin(clock * 6.3 + k * 2.4) * 0.7, 0, (k * 2 - 1) * (0.3 + 0.3 * sin(clock * 4.7 + k)), 0.3)
				captive.turn(8 + k * 2, 0.6 + 0.5 * sin(clock * 7.1 + k * 1.7), 0, 0, 0.3)
			captive.turn(1, -0.1 + 0.15 * sin(clock * 5.7), sin(clock * 3.3) * 0.5, captive.tilt * 0.5, 0.25)
		return
	# Dragged along backwards the zombie digs both heels in.
	var dragged := clampf(-(me.velocity * FLAT).dot(ahead() * FLAT) / 3.0, 0, 1) * (1 - hangs)
	var heaves := sin(clampf(heave / 0.7, 0, 1) * PI)
	if maxf(dragged, heaves) > 0.05:
		for k in 2:
			var digs := maxf(sin(clock * 8.3 + k * PI), 0) * dragged
			if dragged > 0.24 and not captive.pieces[7 + k * 2].has("gone") and fmod(clock * 8.3 + k * PI, TAU) < delta * 8.3:
				arena.play_for_all("held_heel", captive.pieces[7 + k * 2].mesh.global_position, randf_range(0.84, 1.14), linear_to_db(dragged))
			captive.turn(2 + k * 2, 0.75 * maxf(dragged, heaves * 0.7) - 0.45 * digs, 0, (k * 2 - 1) * 0.16, 0.5 * maxf(dragged, heaves))
			captive.turn(7 + k * 2, -0.12 - 0.7 * digs, 0, 0, 0.5 * maxf(dragged, heaves))
	# The player's fist forces the zombie's chin up, and the chin comes down again to bite.
	captive.turn(1, 0.85 - lunge * 1.0 * (1 - chin), sin(clock * 2.3) * 0.22 * (1 - lunge), captive.tilt * 0.35 + sin(clock * 1.7) * 0.12, 0.45)
	captive.turn(0, -0.12 - lunge * 0.3 + 0.3 * dragged + 0.38 * heaves + captive.jolt.x, captive.jolt.y + sin(clock * 1.3) * 0.12, sin(clock * 1.9) * 0.06, 0.35)
	var into: Transform3D = captive.body.global_transform.affine_inverse()
	var eyes: Transform3D = me.camera.global_transform
	if me.limbs.out > 0.5: # one hand round your forearm
		captive.reach(5, into * (me.limbs.arms[1][1].global_transform * Vector3(-0.03, 0.05, -0.1)), Vector3(0.8, -0.7, 0.3), 0.5)
	if claw < CLAWS.over: # back, and then right across your face
		var u: float = claw / CLAWS.winds
		if u < 1:
			captive.turn(3, 2.5 * smoothstep(0, 0.7, u), 0, -0.6, 0.35)
			captive.turn(8, 1.2, 0, 0, 0.35)
		else:
			captive.reach(3, into * (eyes * Vector3(lerpf(0.22, -0.16, clampf((claw - CLAWS.winds) / 0.18, 0, 1)), -0.04, -0.2)), Vector3(-0.7, -0.4, 0.2), 0.75)
	elif heaves > 0.05 and me.limbs.out > 0.5: # the other hand pushes from under the player's forearm, and never covers the fist
		captive.reach(3, into * (me.limbs.arms[1][1].global_transform * Vector3(0.05, -0.1, -0.06)), Vector3(-0.8, -0.9, 0.2), 0.5)
	else: # feels for you, and never the same way twice
		var gropes := eyes * Vector3(-0.05 + sin(clock * 3.7) * 0.08, -0.3 + sin(clock * 4.9 + 1) * 0.08 + lunge * 0.1, -0.5 + sin(clock * 5.7) * 0.06 + lunge * 0.14) # short of your gun, or you'd see nothing of that
		captive.reach(3, into * gropes, Vector3(-0.8, -0.5, 0.2), 0.3)

# --- What the zombie takes for the player ---

# A blow from there. True if the blow hit the zombie the player is holding.
func catches(damage: int, at: Vector3) -> bool:
	if own or over or by_leg or not is_instance_valid(captive) or t < CLOSES:
		return false
	var off := (at - me.position) * FLAT
	if at.y - me.position.y > 1.9 and off.length() < 1.6: # from above. A zombie held over the player is an umbrella
		if lifted() < 0.5:
			return false
	elif off.length() > 0.25 and off.normalized().dot(way()) < COVERS:
		return false
	me.safe = maxf(me.safe, 0.22) # so a crowd doesn't take the zombie apart in one go
	var out := -off.normalized() if off.length() > 0.25 else -way()
	press.speed += Vector3(1.6, 0.5, 0)
	lag_speed += randf_range(-1.6, 1.6)
	me.body.speed += Vector3(randf_range(-0.2, 0.2), -0.2, 0.7)
	me.arms.speed += Vector3(0.2, -0.2, 0.5)
	me.rattle(0.4)
	captive.trunk.speed += Vector3(-4, randf_range(-6, 6), randf_range(-3, 3))
	arena.play("shield_hit", captive.position + Vector3.UP, 0.8, 3)
	if captive.frozen > 0: # a frozen zombie shatters
		captive.hurt(1)
		return true
	var usual := mini(12 + arena.wave / 2, 25)
	if damage > usual * HARD:
		ripped_away(off)
		return true
	torn += 1
	arena.hud.did("shield")
	smarts()
	take_apart(out)
	if not over and captive.brood and torn >= OPENS and hatching < 0:
		cracks_open()
	return true

# The zombie flinches, and feels no more than that: blows meant for the player don't kill the zombie, not even while one hit is enough for every other enemy.
func smarts() -> void:
	captive.flinch = 1.0
	arena.only_here(arena.burst.bind(captive.middle(), Color("6a0808"), 6, 0.055))
	captive.skin.emission_energy_multiplier = 0.5
	captive.create_tween().tween_property(captive.skin, "emission_energy_multiplier", 0.0, 0.15)

# Whether what comes from there meets the zombie first.
func covers(at: Vector3) -> bool:
	var off := (at - me.position) * FLAT
	return not over and not by_leg and t >= CLOSES and is_instance_valid(captive) and off.length() > 0.25 and off.normalized().dot(way()) >= COVERS

# The player's own shot, on the way past the zombie's ear. Or through the zombie's face, if the player's gun points there.
func shot_through(from_here: Vector3, dir: Vector3, s: Dictionary) -> void:
	if over or t < CLOSES or not is_instance_valid(captive) or captive.frozen > 0:
		return
	var met: Dictionary = captive.struck(from_here, dir)
	if not met:
		return
	arena.play("shield_through", met.position)
	captive.wound(met.piece, met.on_piece, mini(s.damage, 60) if not s.has("flies") else 10)
	captive.flinch = 1.0
	press.speed.x -= 0.5
	arena.spray(met.position, dir, 0.8)
	if by_leg: # the floater is full of gas
		captive.hurt(s.damage)

# --- What's in a host ---

# The hump on the host's chest splits, right in front of the player. Now the parasite knows where the player is.
func cracks_open() -> void:
	hatching = HATCHES
	var chest: Dictionary = captive.pieces[0]
	captive.wound(0, Vector3(0.04, 0.02, -0.18), 20)
	arena.spray(chest.mesh.global_position, -ahead() + Vector3.UP * 0.3, 1.2)
	arena.play("host_ribs", chest.mesh.global_position, 1.25, 2)

func hatches(delta: float) -> void:
	var before := hatching
	hatching -= delta
	if not captive.brood:
		hatching = -1
		return
	if fmod(before, 0.38) < fmod(hatching, 0.38): # the parasite thrashes about in there
		arena.play("hatch_tick", captive.mouth(), 0.9 + (HATCHES - hatching) * 0.25, 2)
		captive.jolt += Vector3(randf_range(0.2, 0.5), randf_range(-0.3, 0.3), 0)
		press.speed += Vector3(1.0, 0.2, 0)
		arena.spray(captive.pieces[0].mesh.global_position, -ahead() + Vector3.UP * 0.4, 0.6)
	if hatching > 0:
		return
	var e := captive
	e.brood.queue_free()
	e.brood = null
	var bug = arena.hatch(e)
	if bug:
		bug.rising = 0.05
		bug.at_you = true
	let_go(false)
	e.kick = ahead() * 3 + Vector3.UP
	e.hurt(e.health * 20)

# Another piece of the zombie is gone: what sticks out first, then the hips, and the chest only when there's nothing else.
func take_apart(out: Vector3) -> void:
	var there := func(i: int) -> bool: return not captive.pieces[i].has("gone")
	var goes: Array = [7, 9, 8].filter(there)
	for i: int in [2, 4, 3]:
		if there.call(i) and (not there.call(captive.lower_of(i)) or randf() < 0.3):
			goes.append(i)
	if not there.call(2) and not there.call(4) and there.call(captive.HIPS):
		goes = goes.filter(func(i: int) -> bool: return i in [3, 8]) + [captive.HIPS, captive.HIPS]
	if randf() < 0.6: # and holes, right through to you
		captive.wound(0, Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.15), randf_range(0.05, 0.16)), 20)
	arena.spray(captive.position + Vector3.UP * 1.1, (Vector3.UP * 0.5 - out).normalized(), 1.6)
	if not goes or captive.pieces[0].get("left", 1.0) < 0.46:
		all_thats_left()
		return
	var i: int = goes.pick_random()
	captive.sever(i, out * -2.5 + Vector3(randfn(0, 1.5), randf_range(2, 4), randfn(0, 1.5)))
	captive.lose(i)
	if not over:
		press.speed.y -= 0.8 # lighter

# The rest of the zombie is torn away, and what the player is holding is an arm. Or the zombie's head, if the zombie had no arm left.
func all_thats_left() -> void:
	var e := captive
	var i := 5 if e.kind != "necromancer" and not e.pieces[5].has("gone") and not e.pieces[10].has("gone") else 3 if not e.pieces[3].has("gone") and not e.pieces[8].has("gone") else 1
	var piece: Dictionary = e.pieces[i]
	var at: Transform3D = piece.mesh.global_transform.orthonormalized()
	Wounds.remove_piece(e, i)
	arena.spray(at.origin, Vector3.UP, 2.5)
	arena.play("club_free", at.origin, 0.87, 2)
	me.body.speed += Vector3(0, 0.3, 0.8)
	let_go(false)
	if e.brood: # what was in there is still there
		e.brood.queue_free()
		e.brood = null
		arena.hatch(e)
	e.kick = way() * 5 + Vector3.UP * 3
	e.doomed = true
	e.sliced = true
	e.hurt(e.health * 20)
	if e.health <= 0 and not e.burst and not e.boss:
		arena.later.append([e.get_instance_id(), "blow_apart", [0.7]])
	Club.new(me, "head" if i == 1 else "arm%d" % int(i == 5), Club.code_of(e, int(i == 5)), at)

# A brute doesn't care which zombie the player is holding.
func ripped_away(off: Vector3) -> void:
	var e := captive
	var aside_of: Vector3 = off.normalized().cross(Vector3.UP) * [-1.0, 1.0].pick_random()
	arena.play("yanked_away", e.position + Vector3.UP)
	arena.spray(e.position + Vector3.UP * 1.2, aside_of + Vector3.UP * 0.4, 2.6)
	me.velocity -= off.normalized() * 5
	me.rattle(1.2)
	me.body.speed += Vector3(-0.6, -0.8, 1.4)
	me.neck.speed += Vector3(1.6, 1.0, -1.6)
	me.arms.speed += Vector3(0.6, 0.6, 1.0)
	let_go()
	e.sever([3, 5].pick_random(), off.normalized() * 2 + Vector3.UP * 4)
	e.launch(aside_of + off.normalized() * -0.2, 16)
	e.bowls = 0.6
	e.impact = e.max_health

# --- V ---

# The player's boot in the zombie's belly.
func hit() -> bool:
	if t < CLOSES:
		kick_bomb = true
	if not by_leg and t > CLOSES and me.graft.squeezes(captive): # with a fist like that you don't need your boots
		return true
	if t < CLOSES or me.limbs.booted < KICK.over:
		return true
	arena.hud.learn.call("throw" if by_leg else "kick")
	me.stamina -= KICK.cost
	me.rested = 0
	if by_leg: # that one you throw
		me.body.speed += Vector3(-0.2, 0.2, 0.6)
		me.torso.speed.y -= 1.4
		press.speed += Vector3(2.4, 0.6, 0)
		thrown_off(captive, ahead())
		arena.play("shield_heave", null, 0.8, 3)
		return true
	me.limbs.booted = 0.0
	me.body.speed += Vector3(0.2, 0.25, 0.9)
	me.neck.speed += Vector3(0.7, 0.2, 0.3)
	me.torso.speed.y -= 0.8
	arena.play("shield_heave", null, 1.11, -4)
	me.soon(KICK.lands, func() -> void:
		if not over and still():
			boot())
	return true

func boot() -> void:
	var e := captive
	var out := ahead()
	me.body.speed += Vector3(0, -0.7, -2.0)
	me.neck.speed += Vector3(-1.0, -0.2, -0.3)
	me.rattle(0.55)
	me.velocity -= out * 1.5 # the zombie weighs 70 kilos
	arena.play("shield_boot", null, 0.86, 3)
	if arena.coop:
		arena.coop.net.tell("heard", ["shield_boot", e.position + Vector3.UP, 0.86, 3.0])
	arena.play("shield_hit", e.position + Vector3.UP, 0.78)
	arena.spray(e.position + Vector3.UP * 1.2, (out + Vector3.UP * 0.5).normalized(), 1.0)
	me.scuff(-out, 14)
	thrown_off(e, out)

# The zombie is off the player's arm, and flies: into the other zombies, or over the edge.
func thrown_off(e: CharacterBody3D, out: Vector3) -> void:
	var bug := rider
	let_go(false)
	if is_instance_valid(bug): # and the parasite goes with the zombie
		bug.falls_off(out * KICK.speed * 0.9 + Vector3.UP * 2.5)
	if e.health <= 0:
		return
	if e.frozen > 0:
		e.slide(out)
	elif by_leg:
		e.tossed = true
		e.drift = out * KICK.speed * 1.15 + Vector3.UP * clampf(me.camera.rotation.x * 8, -3, 4)
		e.velocity = e.drift
	else:
		e.launch(out, KICK.speed)
		var high := 7.5 if at_edge(6.0) else 3.4 + clampf(me.camera.rotation.x * 6, -1, 4)
		e.shove(out * KICK.speed + Vector3.UP * high) # over the edge if there is one, or right into the other enemies
		e.bowls = 0.8
		e.impact = e.max_health / 3
		if e.kind == "host": # what's in the host doesn't stay in there for that
			var id: int = e.get_instance_id()
			me.soon(0.55, func() -> void:
				var host: Variant = instance_from_id(id)
				if host and host.health > 0:
					host.hurt(host.max_health * 3))

# --- The right mouse button: the player's gun under the zombie's chin ---

func aim_at_chin(delta: float) -> void:
	var g: Dictionary = me.weapon()
	var wants: bool = Input.is_action_pressed("aim") and t > 0.3 and me.reloading <= 0 and not by_leg and not back_to_you and g.stats.get("mode") != "swing" and not g.has("away") and me.drawn > me.DRAW * 0.7
	chin = move_toward(chin, float(wants), delta / 0.15)

# From where the player's gun would be to where the gun is then.
func under_chin(hip: Transform3D) -> Transform3D:
	if chin <= 0 or not is_instance_valid(captive) or me.one.arrow():
		return hip
	var eyes: Transform3D = me.camera.global_transform.affine_inverse()
	var head: Transform3D = captive.pieces[1].mesh.global_transform
	var jaw := eyes * (head * Vector3(-0.08, -0.17, -0.12))
	var up := (eyes * (head * Vector3(0.02, 0.2, 0.05)) - jaw).normalized()
	up = (up + Vector3(-0.1, 0.0, -0.55)).normalized()
	var turn := Basis.looking_at(up, Vector3(0, 0.4, 1).normalized()) * Basis.from_euler(Vector3(me.kick.at.x * 0.4, 0, 0))
	var there := Transform3D(turn, jaw - turn * Vector3(0, 0.01, me.weapon().stats.muzzle * 0.65 - 0.03) + me.shove.at * 0.5)
	return hip.interpolate_with(there, smoothstep(0, 1, chin))

func ready() -> bool:
	return chin > 0.75 and is_instance_valid(captive) and not over

# The shot goes through the zombie's head, and what comes out of the head hits every enemy behind the zombie.
func point_blank(s: Dictionary) -> void:
	var e := captive
	arena.hud.learn.call("chin")
	var out := (way() + Vector3.UP * 0.35).normalized()
	var at: Vector3 = e.pieces[1].mesh.global_position
	var mode: String = s.get("mode", "bullet")
	if mode == "frost":
		e.chill(s.chill * 2, s.damage, s.shatter)
		return
	if mode == "well": # the zombie hangs on to nothing any more
		let_go(false)
		me.caught = [e]
		me.shots.fling(s)
		return
	press.speed += Vector3(-0.8, 0, 0)
	arena.play("chin_shot")
	e.wound(1, Vector3(0.0, -0.08, 0.02), 90)
	e.hurt(int(s.damage * s.get("pellets", 1) * me.shots.HEADSHOT), true)
	arena.spray(at, out, 3.0)
	arena.spray(at, Vector3.UP, 1.6)
	arena.hud.hit_marker(true)
	me.shots.land("headshot", s.damage * s.get("pellets", 1))
	if mode == "arc": # and on through all the others
		me.shots.lightning(s)
	if s.has("blast"):
		arena.blast(at + out * 0.3, s.blast, s.damage, true, "meat")
	for other in arena.near(me.position + way() * 2.6, 2.3):
		if other != e and other.health > 0 and not other.boss and other.rising <= 0:
			other.stagger(way(), 6)
			other.lose_track(2.0)
			arena.splat(other.position + Vector3.UP * 0.02, Vector3.UP, randf_range(0.4, 0.8))

# The player racks the pistol on the zombie's teeth.
func bites_captive() -> void:
	if by_leg or not is_instance_valid(captive):
		return
	captive.jolt += Vector3(0.4, 0.3, 0)
	Gore.carve(captive.pieces[1], Vector3(randf_range(-0.12, 0.12), -0.13, -0.2), 0.05)
	captive.settle(1)
	arena.spray(captive.mouth(), me.basis.z + Vector3.UP, 0.5)
	var teeth = arena.burst(captive.mouth(), Color("e8dcc0"), 7, 0.022)
	teeth.shine = 0
	teeth.fastest = 3.5
	arena.play("rack_teeth", captive.mouth(), 1.2, 2)
