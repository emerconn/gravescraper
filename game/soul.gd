extends Node3D
# DEAD FRIENDS PLAY ON (issue 84, number 22). A player who has fallen off the tower for good, with friends still alive (`gone` in last.gd), slips into an enemy, looks out of the enemy's eyes, and walks and strikes with the enemy's body. The
# player hits other enemies, holds an enemy fast, opens doors, and picks up the player's own gun, which lies where the player went over the edge, and shoots badly. An enemy who was about to get a living friend and is held or killed is a
# save. After three saves the player climbs out of a grave. A player who only lies there or is dragged away still has a body, and fights or waits for a friend (the user, 2026-12-31).
# The enemy with the player inside is a friendly zombie (feud.gd) with other thoughts (`Rider`): in no count, so no floor waits, other enemies fight that enemy, and friends' shots hurt that enemy by mistake. When the
# body falls apart the player slips into the next one. The friends see the player's name over the head, and eyes in the player's colour.
# Alone the console shows the same (`soul`): then the player's own body lies there, and the enemies come for the body.

const Feud := preload("res://game/feud.gd")
const Arena := preload("res://game/arena.gd")
const Enemy := preload("res://game/enemy.gd")
const Mate := preload("res://game/mate.gd")
const FLAT := Vector3(1, 0, 1)
const DARK := 1.5 # seconds from the street into the first enemy
const COMES := 4.0 # seconds without an enemy who fits, and one digs out of a grave
const NEXT := 1.6 # and from one enemy to the next
const SAVES := 3
const NEAR := 5.5 # metres: an enemy this near to a living friend is about to get the friend
const HOLDS := 1.0 # seconds that an enemy must be held fast, to count
const REBORN := 50 # health
const SHOTS := 12 # that the gun still has
const WILD := 0.11 # how far from the aim a shot goes, as a share of the way
const KINDS := ["walker", "runner", "spitter", "host", "brute"]
const QUICK := 1.3 # times as fast as the enemy is without the player

var arena: Node3D
var rider: Rider # while the player at this machine is in there
var who := {} # tag of an enemy: number of the player inside, also friends
var saves := 0
var saved := {} # tags of enemies that have counted
var gone := {} # number of a friend who has fallen off the tower: true. No body of that friend lies here
var waits := 0.0 # seconds without an enemy to be in
var alone := false # the console has asked for this
var eye: Camera3D # out of the enemy's head. Not there before the first time: the first camera in a game is the camera that everybody looks through
var yaw := 0.0
var pitch := 0.0
var kick := 0.0 # how far the last shots have thrown the view up
var gun := {} # the gun that lies there: id, level, at, what the player sees
var told := 0.0 # seconds that a friend's save is on the display
var said := ""

func _init() -> void:
	name = "soul"

func rides() -> bool:
	return rider != null

func me() -> int:
	return arena.coop.net.me if arena.coop else 0

func tells(what: Array) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("soul", what)

# Every player the dead player can still save: the living friends, or alone the player's own body.
func living() -> Array:
	if not arena.coop:
		return [arena.player.position]
	var there: Dictionary = arena.coop.standing()
	there.erase(me())
	return there.values()

func _physics_process(delta: float) -> void:
	told -= delta
	var p: Node3D = arena.player
	if not p.down or arena.over or arena.collapse or arena.freefall.how or not p.last.gone and not alone:
		if rider or waits > 0:
			leaves()
		return
	if rider:
		if not is_instance_valid(rider.e) or rider.e.is_queued_for_deletion() or rider.gone:
			loses_body()
		return
	if p.last.how or arena.next or not living() or saves >= SAVES:
		return
	waits += delta
	if p.last.gone and gun.is_empty():
		p.fall.t = p.last.LIES_SHUT # the eyes stay shut
	if waits >= (DARK if gun.is_empty() else NEXT):
		slips()

# --- Into an enemy, and out again ---

func fits(e: Enemy) -> bool:
	return e.kind in KINDS and e.health > 0 and e.rising <= 0 and e.parts.is_empty() and e.frozen <= 0 and not e.boss and not e.final and not e.gear and not e.brings and not e.feud and not e.clutch and not e.upset and not e.lurks and not e.clinging \
		and e.getting_up <= 0 and not e.crawling and not e.stake and not e.volts and not e.goes_down and not arena.ropes.has_hold(e) and not (arena.coop and arena.coop.in_a_fist(e))

var skull_air: Node

func slips() -> bool:
	var here: Vector3 = arena.player.position if not eye or not eye.current else eye.global_position
	var best: Enemy = null
	var least := INF
	for e: Enemy in arena.get_tree().get_nodes_in_group("enemies"):
		if not fits(e):
			continue
		var far := e.position.distance_to(here) + 6 * float(e.position.distance_to(arena.player.position) < 2)
		if far < least:
			least = far
			best = e
	if not best and waits > NEXT + COMES: # nobody here, or nobody who fits: a dead friend never waits in vain
		best = digs_out()
	if not best:
		return false
	if arena.coop and not arena.coop.mine(best):
		arena.coop.take(best)
		arena.coop.net.tell("yours", [best.tag, best.turns, me()]) # at once, or the friends don't believe the next word
	drops_gun()
	who[best.tag] = me()
	tells(["in", best.tag])
	Feud.befriend(best)
	rider = best.feud
	rider.soul = self
	yaw = best.rotation.y
	pitch = 0.0
	if not eye:
		eye = Camera3D.new()
		eye.near = 0.06
		add_child(eye)
	eye.fov = arena.player.camera.fov
	eye.cull_mask = arena.player.camera.cull_mask
	eye.current = true
	if best.pieces[1].has("mesh"):
		best.pieces[1].mesh.hide() # or the player would look at the inside of the skull
	shows_corpse(not arena.player.last.gone)
	arena.play("soul_swap", null, best.throat)
	skull_air = arena.sounds.play_on("skull_air", null, best.throat)
	arena.hud.announce("YOU WALK ON AS A %s\n%s" % [best.kind.to_upper(), "Hold or kill the enemies near your friends" if arena.coop else "Hold or kill the enemies near your body"], true)
	return true

# One more zombie, only for the player, out of the grave nearest to the friends.
func digs_out() -> Enemy:
	var one: Enemy = arena.make_enemy(["walker", "walker", "runner"].pick_random())
	var at: Vector3 = arena.ways.pick_grave(living()[0]) if arena.spawns else arena.player.position + Vector3.RIGHT
	one.position = at
	arena.game.add_child(one)
	arena.alive += 1 # until `befriend` takes the zombie out of the count
	one.position = at + Vector3.DOWN * Enemy.DEPTH * one.size
	one.ground = at.y
	if arena.coop:
		arena.coop.born(one, me(), -1)
	return one

# The player's own body as a friend sees the body: with a chest and a head, which the player at this machine otherwise never sees.
func shows_corpse(on: bool) -> void:
	var limbs: Node3D = arena.player.limbs
	var mate: Mate = Mate.new(me() & 3) if on else null
	for n: String in Mate.BLOCKS:
		var m: MeshInstance3D = limbs.shade[n]
		if on and not m.has_meta("was"):
			m.set_meta("was", [m.mesh, m.material_override, m.layers, m.cast_shadow])
			m.mesh = mate.painted(n)
			limbs.wears(m, [n, 0])
			m.layers = Arena.SEEN # shade.gd hides the thing from every camera, and a twin throws the shadow
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif not on and m.has_meta("was"):
			var was: Array = m.get_meta("was")
			m.mesh = was[0]
			m.material_override = was[1]
			m.layers = was[2]
			m.cast_shadow = was[3]
			m.remove_meta("was")
	for part: Node3D in [limbs.hips] + limbs.legs[0] + limbs.legs[1] if on else []: # limbs.gd hides the legs of a player who lies on the back
		part.show()
	if mate:
		mate.free()

# The body fell apart: shot by a friend, torn by the others, or off the tower. The next one waits already.
func loses_body() -> void:
	who.erase(rider.tag)
	if is_instance_valid(rider.e) and rider.e.pieces.size() > 1 and is_instance_valid(rider.e.pieces[1].get("mesh")):
		rider.e.pieces[1].mesh.show()
	rider = null
	waits = 0.01
	shows_corpse(false)
	arena.hush(skull_air)
	skull_air = null
	arena.play("skull_quiet")

# Back in the player's own body, on both feet or up out of a grave.
func leaves() -> void:
	var was := rider
	if was:
		loses_body()
		if is_instance_valid(was.e) and was.e.feud == was and not was.e.is_queued_for_deletion():
			was.falls()
	if eye and eye.current:
		arena.player.camera.current = true
	rid_of_gun()
	waits = 0.0
	saves = 0
	alone = false
	saved.clear()

# An enemy who was about to get a friend didn't. Each enemy counts once.
func saves_one(e: Enemy) -> void:
	if saved.has(e.tag) or saves >= SAVES or not rider:
		return
	var at := e.position
	if not living().any(func(p: Vector3) -> bool: return p.distance_to(at) < NEAR):
		return
	saved[e.tag] = true
	saves += 1
	arena.hud.did("soul")
	tells(["save", saves])
	arena.play("buried_bell")
	arena.hud.announce("SAVED\n%s" % ("%d of %d" % [saves, SAVES] if saves < SAVES else "The grave opens"), true)
	if saves >= SAVES:
		climbs_out()

func climbs_out(health := REBORN) -> void:
	var p: Node3D = arena.player
	var near: Array = living()
	var at: Vector3 = arena.ways.pick_grave(near[0] if near else p.position) if arena.spawns else p.position
	leaves()
	p.position = at + Vector3.UP * 0.1
	p.velocity = Vector3.ZERO
	p.get_up(health)
	p.safe = 3.0
	for k in 4:
		p.soon(0.05 + k * 0.3, func() -> void: arena.dig(at + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)), [1.4, 1.0, 1.2, 0.7][k]))
	arena.play("first_air")
	arena.hud.announce("OUT OF THE GRAVE\nThe dead owe you", true)
	tells(["out", at])

# --- The player's own gun, which lies where the player fell ---

func drops_gun() -> void:
	if gun:
		return
	var p: Node3D = arena.player
	var g: Dictionary = p.weapon()
	if g.has("away") or not g.stats.has("damage") or g.stats.get("mode", "bullet") not in ["bullet"]:
		g = arena.Guns.make("pistol")
	var at: Vector3 = p.position + p.basis.x * 0.9 + p.basis.z * 0.4
	at.y = p.position.y + 0.07
	lays_gun(g.id, g.level, at)

func lays_gun(id: String, level: int, at: Vector3) -> void:
	rid_of_gun()
	var model: Node3D = arena.Guns.model(id, level, false)
	model.position = at
	model.rotation = Vector3(0, at.x * 3.0, PI / 2)
	arena.game.add_child(model)
	gun = {id = id, level = level, at = at, model = model, left = SHOTS, held = false}

func rid_of_gun() -> void:
	if gun:
		Arena.rid(gun.model)
	gun = {}

# Into the dead hand. Only the dead player sees the gun, right before the eyes.
func takes_gun(e: Enemy) -> void:
	gun.held = true
	arena.play("bone_grip", e.position + Vector3.UP)
	if is_instance_valid(gun.model):
		gun.model.reparent(eye, false)
		gun.model.transform = Transform3D(Basis.from_euler(Vector3(0.05, 0.12, 0.35)), Vector3(0.2, -0.24, -0.5)) # held crooked

func fires(e: Enemy) -> void:
	var stats: Dictionary = arena.Guns.make(gun.id, gun.level).stats
	gun.left -= 1
	var way := (-eye.global_basis.z + eye.global_basis.x * randfn(0, WILD) + eye.global_basis.y * randfn(0, WILD)).normalized()
	var skip: Array[RID] = [e.get_rid()]
	var shot: Dictionary = arena.player.shots.trace(way, 0, eye.global_position, 60.0, skip)
	var muzzle := eye.global_transform * Vector3(0.18, -0.2, -0.95)
	arena.tracer(muzzle, shot.end, Color("ffe08a"), 0.02, 0.06)
	arena.play_for_all("gun_" + stats.get("report", gun.id), muzzle, 0.9)
	arena.burst(muzzle, Color("ffc060"), 8, 0.05)
	for hit: Dictionary in shot.hits:
		var on: Enemy = hit.collider
		on.hit_from = e.position
		if hit.has("piece"):
			on.wound(hit.piece, hit.on_piece, int(stats.damage))
		on.hurt(maxi(int(stats.damage * 1.2), 40), hit.head)
		on.hit_from = null
		if on.health <= 0:
			saves_one(on)
	if shot.wall:
		arena.hits_wall(shot, minf(stats.damage, 60), way)
	e.jolt += Vector3(0.5, randf_range(-0.4, 0.4), 0)
	kick = minf(kick + 0.13, 0.4)
	if gun.left <= 0:
		rid_of_gun()
		arena.play("click")

# --- What the player at this machine does in there ---

# The mouse, before the player's own body turns (player.gd). Returns whether the mouse belongs to the dead.
func looks(event: InputEvent) -> bool:
	if not rider:
		return false
	if event is InputEventMouseMotion and arena.playing:
		var p: Node3D = arena.player
		var turn: Vector2 = event.screen_relative * p.SENSITIVITY * arena.hud.sensitivity.value * (1.0 if not p.Settings.now.flipped else 1.0)
		yaw = wrapf(yaw - turn.x, -PI, PI)
		pitch = clampf(pitch - turn.y * (-1.0 if p.Settings.now.flipped else 1.0), -1.3, 1.2)
	return true

# Out of the enemy's eyes, also while the body lies or flies.
func _process(delta: float) -> void:
	kick = move_toward(kick, 0, delta * 0.5)
	if not rider or not is_instance_valid(rider.e):
		return
	var e: Enemy = rider.e
	var head: Dictionary = e.pieces[1]
	var at: Vector3 = e.global_position + Vector3.UP * 1.45 * e.size
	if is_instance_valid(head.get("mesh")) and not head.has("gone"):
		at = head.mesh.global_position + Vector3.UP * 0.08
	at.y = maxf(at.y, e.ground + 0.25) if e.rising > 0 else at.y # out of the earth, and not from under the floor
	var calm := e.parts.is_empty()
	var from := eye.global_position if eye.global_position.distance_to(at) < 1.5 else at
	eye.global_position = from.lerp(at, 0.5)
	eye.global_basis = Basis.from_euler(Vector3(pitch + kick, yaw, 0.0 if calm else 0.35 * arena.hud.movement.value))

# For the display (coop.words): a line, a smaller line, and how far the saves are. Empty when there's nothing to say.
func words() -> Array:
	if told > 0:
		return [said, "a dead friend holds the others back", -1]
	if not arena.player.down or not rider and not arena.coop and not alone:
		return []
	if rider:
		var keys_ := "[CLICK] claw   [RIGHT] hold fast"
		if gun and gun.held:
			keys_ = "[CLICK] shoot, %d left   [RIGHT] hold fast" % gun.left
		elif gun and rider.e.position.distance_to(gun.at) < 2.2:
			keys_ = "[F] take your gun"
		return ["%d OF %d SAVES" % [saves, SAVES], keys_, float(saves) / SAVES]
	if arena.player.last.gone:
		return ["YOU FELL OFF THE TOWER", "but the dead take you in", -1]
	return []

# --- The enemy with a player inside ---

class Rider extends "res://game/feud.gd":
	var soul: Node3D # at the machine of the player inside
	var tag := 0
	var gone := false
	var grip: Grip # the enemy the player holds fast
	var sign: Label3D
	func _init(who_: Enemy, against: Variant, on_your_side := false) -> void:
		super(who_, against, on_your_side)
		tag = who_.tag
		soul = e.arena.soul
	func is_mine() -> bool:
		return soul.rider == self
	# The player's colour in the eyes and around, and the player's name over the head.
	func marks() -> void:
		var look: Dictionary = Mate.LOOKS[soul.who.get(tag, 0) & 3]
		lamp = Arena.lamp_of(Color(look.color), 3.2, 0.9, Vector3.UP * 1.5)
		e.add_child(lamp)
		stares()
		if is_mine() or soul.who.get(tag, 0) == soul.me():
			return
		sign = Label3D.new()
		sign.text = look.name
		sign.modulate = Color(look.color)
		sign.font_size = 48
		sign.outline_size = 12
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test = true
		sign.fixed_size = true
		sign.pixel_size = 0.0009
		sign.position = Vector3.UP * 2.25 * e.size
		e.add_child(sign)
	func stares() -> void:
		var color := Color(Mate.LOOKS[soul.who.get(tag, 0) & 3].color)
		for eye_ in e.eyes:
			if is_instance_valid(eye_):
				eye_.material_override = Arena.glow(color, 6)
				eye_.scale = Vector3.ONE * 1.9
	func falls() -> void:
		gone = true
		lets_go()
		Arena.rid(sign)
		super()
	# As in feud.gd, where `new` would make another Rider here.
	func angers(o: Enemy) -> void:
		if not o.feud and o.health > 0 and o.rising <= 0 and not o.boss and not o.giant and not o.final and o.kind not in ["crow", "leech", "floater", "heap", "gargoyle"] and o.casting < 0 and (not e.arena.coop or e.arena.coop.turns_on(o, e)):
			o.feud = Feud.new(o, e)
	func lets_go() -> void:
		if grip:
			grip.done = true
		grip = null
	func step(delta: float) -> bool:
		var arena := e.arena
		if e.doomed or life <= 0 or arena.collapse or arena.over or arena.wave != wave or not is_mine() or arena.city.kaboom.sweeping() and arena.city.kaboom.due(e.position) <= 0:
			falls()
			return true
		if e.rising > 0:
			e.climb(delta)
			return true
		think -= delta
		if think <= 0:
			think = 0.3
			stares()
			for o: Enemy in arena.near(e.position, NOTICES):
				if not grip or grip.e != o:
					angers(o)
		var asks := Input.get_vector("left", "right", "forward", "back")
		var dir := (Basis(Vector3.UP, soul.yaw) * Vector3(asks.x, 0, asks.y)) * FLAT
		var pace: float = e.speed * QUICK * (0.45 if e.crawling else 1.0) * (0.35 if grip else 1.0) * (0.4 if e.slow > 0 else 1.0)
		e.sees = true
		e.turning = 0.0
		var off := angle_difference(e.rotation.y, soul.yaw)
		e.rotation.y += off * minf(delta * 9, 1)
		e.off = off
		e.gaze = clampf(off, -1.2, 1.2)
		e.drive(dir * pace, delta)
		e.shamble(Vector2(e.velocity.x, e.velocity.z).length() * delta)
		pushes_doors(dir)
		acts(delta)
		return true
	# A door opens for the dead as for the living.
	func pushes_doors(dir: Vector3) -> void:
		var shell: Node3D = e.arena.shell
		if not shell or dir.length() < 0.3:
			return
		var cell := Arena.cell_at(e.position + dir.normalized() * 1.1)
		if shell.doors.has(cell):
			shell.open_door(cell, dir.normalized(), 3.0)
	func ahead(reach: float) -> Enemy:
		var way: Vector3 = -Basis(Vector3.UP, soul.yaw).z
		var best: Enemy = null
		var most := 0.55
		for o: Enemy in e.arena.near(e.position, reach):
			var to := (o.position - e.position) * FLAT
			var fits_ := to.normalized().dot(way) + 0.3 * (1 - to.length() / reach)
			if o.health > 0 and o.rising <= 0 and fits_ > most:
				most = fits_
				best = o
		return best
	func acts(delta: float) -> void:
		var arena := e.arena
		var reach := e.reach_out() * 1.15
		e.attack -= delta
		# Fast in both hands: an enemy who is held does nothing any more.
		if grip and (grip.done or not Input.is_action_pressed("aim") or not is_instance_valid(grip.e) or grip.e.feud != grip):
			lets_go()
		if not grip and Input.is_action_pressed("aim"):
			var o := ahead(reach)
			if o and not o.boss and not o.giant and not o.final and o.parts.is_empty() and (not o.feud or not o.feud.friend) and (not arena.coop or arena.coop.turns_on(o, e)):
				grip = Grip.new(o, self)
				o.feud = grip
				arena.play("dead_grasp", o.position + Vector3.UP)
		if grip:
			for k in 2:
				var on: Vector3 = grip.e.position + Vector3.UP * 1.15 * grip.e.size + e.basis.x * (k * 2 - 1) * 0.2
				e.reach(3 + k * 2, e.body.global_transform.affine_inverse() * on, Vector3(k * 2 - 1, -0.5, 0.4), 0.5)
			return
		if not soul.gun.is_empty() and not soul.gun.held and e.position.distance_to(soul.gun.at) < 2.2 and Input.is_action_just_pressed("use") and not e.pieces[10].has("gone"):
			soul.takes_gun(e)
		var armed: bool = not soul.gun.is_empty() and soul.gun.held
		if armed:
			e.reach(5, e.body.global_transform.affine_inverse() * (soul.eye.global_transform * Vector3(0.2, -0.33, -0.42)), Vector3(1, -0.5, 0.2), 0.6)
			if Input.is_action_pressed("shoot") and e.attack <= 0:
				e.attack = 0.42
				soul.fires(e)
			return
		if Input.is_action_pressed("shoot") and e.attack <= 0 and e.strike > e.wind_up + Enemy.STRIKE:
			e.attack = 0.85
			e.strike = 0.0
			e.blow = randi() % 3
			arena.play_for_all("friend_voice", e.mouth(), e.throat)
		if e.strike < e.wind_up + Enemy.STRIKE:
			var landing := e.strike < e.wind_up + 0.06
			e.strike += delta
			if landing and e.strike >= e.wind_up + 0.06:
				foe = ahead(reach * 1.15)
				if foe:
					lands(foe)
					if is_instance_valid(foe) and foe.health <= 0:
						soul.saves_one(foe)

# An enemy that a dead friend holds fast: on both feet, face to face, arms going, and nothing comes of the struggle.
class Grip extends RefCounted:
	var e: Enemy
	var by: Rider
	var friend := false
	var foe: Variant = null
	var bye := -1.0
	var lifts := false
	var done := false
	var t := 0.0
	func _init(held: Enemy, holder: Rider) -> void:
		e = held
		by = holder
		foe = holder.e
	func step(delta: float) -> bool:
		if done or not is_instance_valid(by.e) or by.gone or not by.e.parts.is_empty() or e.position.distance_to(by.e.position) > 3.2 or e.final:
			e.feud = null
			return false
		t += delta
		e.strike = 9.0
		e.attack = maxf(e.attack, 0.8)
		e.kept = 0.5
		var to := (by.e.position - e.position) * FLAT
		e.sees = true
		e.face(to, delta)
		e.drive((to.normalized() * clampf(to.length() - 0.95, -0.5, 0.5) * 3).limit_length(1.5), delta)
		e.shamble(0.4 * delta)
		if t > HOLDS:
			by.soul.saves_one(e)
		return true

# --- Friends ---

func hear(from: int, v: Array) -> void:
	if not v or not v[0] is String or not arena.coop.mates.has(from) and from != me():
		return
	var fits_ := func(kinds: Array) -> bool: return arena.Coop.fits(v.slice(1), kinds)
	match v[0]:
		"in":
			if fits_.call([TYPE_INT]):
				who[v[1]] = from
		"gone": gone[from] = true
		"back": gone.erase(from)
		"save":
			if fits_.call([TYPE_INT]):
				said = "%s SAVED A FRIEND, %d OF %d" % [arena.coop.name_of(from), clampi(v[1], 1, SAVES), SAVES]
				told = 3.0
				arena.play("buried_bell")
		"out":
			if fits_.call([TYPE_VECTOR3]):
				arena.hud.announce("%s CLIMBS OUT OF A GRAVE" % arena.coop.name_of(from))
				for k in 4:
					arena.player.soon(0.05 + k * 0.3, arena.dig.bind(v[1] + Vector3(randf_range(-0.4, 0.4), 0.1, randf_range(-0.4, 0.4)), [1.4, 1.0, 1.2, 0.7][k]))

# For a friend who comes in the middle: which player is in which enemy, and who has fallen off the tower.
func state() -> Array:
	return [who, gone.keys() + ([me()] if arena.player.last.gone else [])]

func hear_state(v: Variant) -> void:
	if not v is Array or not arena.Coop.fits(v, [TYPE_DICTIONARY, TYPE_ARRAY]) or v[0].size() > 40 or not v[0].keys().all(func(k: Variant) -> bool: return k is int and v[0][k] is int):
		return
	who = v[0]
	gone.clear()
	for id: Variant in v[1]:
		if id is int:
			gone[id] = true

# --- For the console: what a dead friend does, alone ---

func calls() -> String:
	var p: Node3D = arena.player
	if arena.coop or p.down or p.last.how or p.suit or arena.over or arena.wave < 1:
		return "Only alone, on both feet"
	if not arena.get_tree().get_nodes_in_group("enemies").any(fits):
		return "No enemy here to slip into. spawn walker 6"
	alone = true
	p.down = true
	p.fall.knock_down(p.basis.z)
	waits = -0.5
	return "You die, and in two seconds you look out of an enemy's eyes. Hold (right) or kill (click) three enemies who come for your body"
