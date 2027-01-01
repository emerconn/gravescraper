extends RefCounted
# Hitting by hand: V with the gun, and the scythe. What a blow does to whatever is in front of the player, and how gun, hands and blade move through the blow.
# The axe (axe.gd), an arm (club.gd, graft.gd) and the necromancer's staff (staff.gd) hit differently, and V asks here first which of the three the player holds.

const Player := preload("res://game/player.gd")
const Arena := preload("res://game/arena.gd")
const Armory := preload("res://game/armory.gd")
# The scythe: where the hands are, which way the handle points and which way the blade does, as seen by the camera.
# Each slash winds up, passes in front of the player and follows through. Slashes in a row go through the whole list.
const CARRY := [Vector3(0.44, -0.46, -0.66), Vector3(-0.2, 0.93, -0.3), Vector3(-0.9, -0.2, -0.4)]
const SLASHES := [
	[[Vector3(0.45, -0.12, -0.35), Vector3(0.85, 0.35, -0.4), Vector3(-0.4, 0, -0.9)], [Vector3(0.05, -0.22, -0.85), Vector3(0.05, 0.05, -1), Vector3(-1, 0, 0)], [Vector3(-0.45, -0.3, -0.4), Vector3(-0.9, -0.15, -0.4), Vector3(-0.4, 0, 0.9)]],
	[[Vector3(-0.45, -0.1, -0.35), Vector3(-0.85, 0.3, -0.4), Vector3(0.4, 0, -0.9)], [Vector3(0, -0.2, -0.85), Vector3(0, 0.1, -1), Vector3(1, -0.1, 0)], [Vector3(0.5, -0.25, -0.4), Vector3(0.9, -0.1, -0.4), Vector3(0.4, 0, 0.9)]],
	[[Vector3(0.15, 0.2, -0.3), Vector3(0.1, 0.85, 0.5), Vector3(0, 0.5, -0.85)], [Vector3(0.05, 0, -0.8), Vector3(0, 0.35, -0.95), Vector3(0, -0.95, -0.35)], [Vector3(-0.05, -0.4, -0.65), Vector3(-0.05, -0.55, -0.85), Vector3(0, -0.85, 0.55)]],
	[[Vector3(0.45, -0.5, -0.35), Vector3(0.7, -0.6, -0.4), Vector3(-0.3, 0.5, -0.8)], [Vector3(0.05, -0.1, -0.9), Vector3(0, 0.05, -1), Vector3(-0.75, 0.65, 0)], [Vector3(-0.35, 0.15, -0.4), Vector3(-0.7, 0.65, -0.3), Vector3(-0.1, 0.3, 0.95)]],
	[[Vector3(0.62, -0.3, -0.12), Vector3(0.9, 0.1, 0.1), Vector3(-0.1, 0.1, -1)], [Vector3(0.3, -0.12, -0.72), Vector3(0.25, 0.12, -1), Vector3(-1, 0.2, -0.2)], [Vector3(0.02, 0.1, -0.5), Vector3(-0.75, 0.55, -0.35), Vector3(-0.35, 0.1, 0.9)]],
]
const SLASH_TIMES := [0.07, 0.15, 0.24, 0.32, 0.6] # wound up, in front, followed through, let go, back to carrying
const CUT_TIME := 0.1 # when the blade is in front of you
const ONE_ARC := 4 # the slash with one hand: up from behind you, wide and clumsy
const COMBO := 1.4 # seconds before the slashes start over
const V_LONG := 0.3 # seconds V is down until the press is no tap any more
const MELEE := {damage = 60, reach = 2.5, delay = 0.62, lands = 0.13, cost = 0.12} # lands: seconds until the blow hits
# How a pistol hits, held in the right hand alone: where the pistol is and how the pistol is turned, at each moment of the blow.
const WHIP := [[0, Vector3.ZERO, Vector3.ZERO], [0.08, Vector3(0.1, 0.2, 0.1), Vector3(1.2, -0.35, -0.6)], [0.15, Vector3(-0.17, 0.05, -0.2), Vector3(-0.2, 0.55, 0.5)], [0.24, Vector3(-0.28, -0.06, -0.12), Vector3(-0.4, 0.85, 0.7)], [0.58, Vector3.ZERO, Vector3.ZERO]]
# Every longer gun hits with the butt: where the butt is as seen by the camera, where the barrel points, and which way the top of the gun faces.
const BUTT := [[0.09, Vector3(0.3, -0.34, -0.2), Vector3(-0.35, 0.8, -0.5), Vector3(0.1, 0.5, 0.85)], [0.15, Vector3(0.05, -0.07, -0.64), Vector3(-0.62, 0.12, 0.72), Vector3(-0.2, 0.95, -0.3)], [0.25, Vector3(-0.1, -0.02, -0.62), Vector3(-0.55, 0.1, 0.8), Vector3(-0.35, 0.9, -0.3)]]
const BLOW_TIME := 0.6
const WHIPS := {pistol = "right", revolver = "right", bow = "left"} # and the hand the gun stays in

var me: Player
var arena: Node3D:
	get: return me.arena
var v_down := -1.0 # seconds V has been down, or below 0 if this press of V has done what V does
var v_waits := false # whether the blow comes once the player lets go of V
var slash := 9.0 # seconds since the scythe's last slash
var combo := -1
var slash_from := Transform3D() # how the scythe was held when the slash began
var swing_grip := 0.0 # the left hand slides up the handle in a slash

func _init(player: Player) -> void:
	me = player

# V: a tap hits with whatever is in the player's hands. V kept down puts away what the player hits with, or gets the axe out (the user). With an enemy
# in reach the blow comes at once; else the blow waits until the player lets go of V, so the player doesn't chop at nothing each time the axe is put away.
func v(delta: float) -> void:
	if Input.is_action_just_pressed("melee"):
		v_down = 0.0
		var slams: bool = me.graft.worn() and not (me.axe and me.axe.out()) # V kept down slams with the brute's arm (graft.gd), but with no enemy about V is for the axe
		v_waits = me.holds.has("doll") or (me.holds.has("club") or me.holds.has("staff") or me.axe != null and (me.axe.can_draw() or me.axe.out())) and in_front("enemies", me.axe.REACH if me.axe and me.axe.out() else MELEE.reach).is_empty() and not (slams and arena.near(me.position, 7.0))
		if not v_waits:
			melee()
	elif v_down < 0:
		return
	elif Input.is_action_pressed("melee"):
		v_down += delta
		if v_down >= V_LONG and (me.wings.gusts() or puts_away()):
			v_down = -1.0
	else:
		v_down = -1.0
		if v_waits:
			melee()

# Whether there was anything to put away, or to get out.
func puts_away() -> bool:
	if me.holds.has("staff"):
		me.holds.on.staff.put_down()
		return true
	if me.holds.has("doll"):
		return me.holds.on.doll.put_down()
	if me.holds.has("club"):
		me.holds.drop("club")
		arena.hud.learn.call("dropped club")
		return true
	if not me.axe:
		return false
	if me.axe.can_draw():
		me.axe.draws()
		return true
	return me.axe.out() and me.axe.stows()

# Hits with whatever is in the player's hands. Drops a reload to do so.
func melee() -> void:
	if not me.holds.has("throat") and arena.carriers.boots() or me.holds.hit():
		return
	if me.weapon().has("away"):
		return
	if me.weapon().stats.get("mode") == "swing": # the scythe is one already
		me.click = Player.CLICK
		return
	if me.blow < MELEE.delay or me.reloading > 0 and me.heat >= 1:
		return
	swing_weapon(blow_lands)

# With whatever is in the player's hands. lands: what happens when the blow gets there.
func swing_weapon(lands: Callable) -> void:
	me.reloading = 0
	me.draw = 0
	me.blow = 0
	me.swing = 1.0
	me.cooldown = maxf(me.cooldown, MELEE.delay * 0.8)
	me.stamina -= MELEE.cost
	me.rested = 0
	me.body.speed += Vector3(0.2, 0.2, 0.5) # back, and then along with the blow
	me.neck.speed += Vector3(0.5, -0.4, 0.6)
	if arena.rest.for_boots() and lands == blow_lands: # with the player's boot, if the target is on the floor
		me.limbs.kicked = 0.0
		me.limbs.stamps = arena.rest.looks_down() or arena.rest.at_grave()
		me.limbs.only_boot = in_front("enemies", MELEE.reach).is_empty()
	arena.play("heel_lift" if me.limbs.kicked == 0 and me.limbs.only_boot else "whip" if me.weapon().id in WHIPS else "butt")
	for e in in_front("enemies", MELEE.reach):
		if e.upset is Arena.Enemy.Brink: # the player steps in and puts weight behind the blow
			me.velocity += ((e.position - me.position) * Vector3(1, 0, 1)).normalized() * 8
			me.edge.yours()
			break
	me.get_tree().create_timer(MELEE.lands, false).timeout.connect(lands)

# Moves the gun, and the hands on the gun, through a blow. Takes where the gun would be and returns where the gun goes.
func strike(hip: Transform3D) -> Transform3D:
	if me.limbs.only_boot and me.limbs.kicked < BLOW_TIME:
		return hip
	var left: Node3D = me.hands[0].get_node("left")
	if me.weapon().id in WHIPS: # the other hand lets go and stays behind, or keeps the other pistol
		if WHIPS[me.weapon().id] == "left":
			left = me.hands[0].get_node("right")
		var i := 1
		while i < WHIP.size() - 1 and me.blow > WHIP[i][0]:
			i += 1
		var t := ease_blow(inverse_lerp(WHIP[i - 1][0], WHIP[i][0], me.blow), i)
		var off := smoothstep(0, 0.07, me.blow) * (1 - smoothstep(0.36, BLOW_TIME, me.blow))
		var stays := left.transform
		me.hands[0].transform = Transform3D(Basis.from_euler(WHIP[i - 1][2].lerp(WHIP[i][2], t)), WHIP[i - 1][1].lerp(WHIP[i][1], t) / 0.65)
		left.transform = me.hands[0].transform.affine_inverse() * Transform3D(Basis.from_euler(Vector3(0.3, 0.35, 0.5) * off) * stays.basis, stays.origin + Vector3(-0.24, -0.16, 0.02) * off)
		return hip
	if me.weapon().stats.has("bayonet"):
		return me.smith.thrust(hip)
	var butt: Vector3 = Armory.butt(me.weapon().id) * 0.65
	var poses := [hip]
	for key: Array in BUTT:
		var turned := Basis.looking_at(key[2], key[3])
		poses.append(Transform3D(turned, key[1] - turned * butt))
	poses.append(hip)
	var times: Array = [0.0] + BUTT.map(func(key: Array) -> float: return key[0]) + [BLOW_TIME]
	var n := 1
	while n < times.size() - 1 and me.blow > times[n]:
		n += 1
	return poses[n - 1].interpolate_with(poses[n], ease_blow(inverse_lerp(times[n - 1], times[n], me.blow), n))

# The blow speeds up into the hit.
func ease_blow(t: float, part: int) -> float:
	return t * t if part == 2 else smoothstep(0, 1, t)

func blow_lands() -> void:
	if arena.over:
		return
	if me.reach.clings():
		me.reach.knocked()
	var tired := 0.5 if me.winded else 1.0
	var found: bool = arena.rest.booted() # what crawls at your feet
	if arena.toll and is_instance_valid(arena.toll) and arena.toll.in_reach(me):
		arena.toll.struck(-me.basis.z)
		found = true
	me.body.speed.z -= 1.0
	me.neck.speed += Vector3(-1.2, 0.5, -0.9)
	arena.rush.swung(MELEE.reach)
	if arena.job and not arena.job.done:
		arena.job.struck(MELEE.reach, false)
	if me.weapon().stats.has("bayonet"):
		me.smith.stab(tired)
		return
	for e in in_front("enemies", MELEE.reach):
		var stomp: bool = e.crawling and e.position.distance_to(me.position) < 1.9
		if e.frozen > 0 and not e.boss and "curling" in me.perks:
			e.slide(-me.basis.z)
			arena.hud.hit_marker(false)
			found = true
			continue
		if e.crawling and e.rising <= 0 and not e.boss and "punt" in me.perks: # with your boot
			e.hurt(60)
			e.launch(-me.basis.z, 26)
			arena.play("punt")
			me.body.speed += Vector3(0, -0.6, -1.2)
			arena.hud.hit_marker(false)
			found = true
			continue
		if e.vaults and not e.clinging and e.rising > e.RISE * 0.18 and e.rising < e.RISE * 0.76 and e.kind != "brute": # the climbing zombie only holds on by the hands
			e.loses_hold(-me.basis.z)
			arena.hud.hit_marker(false)
			found = true
			continue
		if e.upset is Arena.Enemy.Brink: # one blow is enough, unless the zombie gets hold of the player's arm
			if not e.upset.catches(me):
				e.stagger((e.position - me.position).normalized(), 9 * tired)
				Arena.Enemy.Brink.learnt(e)
			arena.hud.hit_marker(false)
			found = true
			continue
		e.stagger((e.position - me.position).normalized(), 7.5 * tired)
		Arena.Enemy.Brink.learnt(e)
		if e.giant:
			e.bash(me.position)
		elif e.rising <= 0 and not e.upset and e.is_ahead(me.position, -me.basis.z): # up on the edge the zombie needs both arms
			e.wound(3 if randf() < 0.3 else 0, Vector3(randf_range(-0.1, 0.1), randf_range(0, 0.15), -0.1), 45)
		e.hurt(int(MELEE.damage * sqrt(e.toughness(arena.wave)) * tired * (3 if stomp else 1)))
		if stomp:
			me.body.speed.y -= 2.2
			arena.hud.did("crushes")
		arena.hud.hit_marker(false)
		found = true
	if found:
		arena.hud.did("hit")
		arena.play("pistol_whip" if me.weapon().id in WHIPS else "buttstroke")
		me.rattle(0.55)
		me.kick.speed += Vector3(-1.5, 0.6, 1.2)
	found = arena.lean.kicks_off() or arena.worm.beaten(MELEE.reach, MELEE.damage * sqrt(arena.Enemy.toughness(arena.wave)) * tired) or found
	arena.shakes(me.position - me.basis.z * 1.0 + Vector3.UP * 1.1, 1.0, 0.12 * tired) # you can hammer at a chain too
	for e in in_front("bodies", MELEE.reach):
		if e.rising <= 0:
			e.limp()
			e.shove(-me.basis.z * 5 + Vector3.UP * 2.5)
			e.wound(0, Vector3(randf_range(-0.1, 0.1), 0.05, -0.08), 40)
			arena.play("dead_hit", e.position, 0.8, 2)

# Every enemy in front of the player, alive ("enemies") or not ("bodies").
func in_front(group: String, reach: float) -> Array:
	return (me.get_tree().get_nodes_in_group(group) + (me.get_tree().get_nodes_in_group("hanging") + me.get_tree().get_nodes_in_group("collectors") if group == "enemies" else [])).filter(func(e) -> bool:
		if me.holds.keeps(e):
			return false
		var to: Vector3 = (e.nearest_to(me.position) if group == "enemies" and (e.boss or e.giant) else e.position) - me.position
		return to.length() < reach + (1.1 if group == "enemies" and e.upset is Arena.Enemy.Brink else 0.0) and (Vector3(to.x, 0, to.z).normalized().dot(-me.basis.z) > 0.3 or to.length() < 1))

# --- The scythe ---

# From hands, handle and blade directions to where the model goes.
func held(pose: Array) -> Transform3D:
	var back: Vector3 = -pose[1].normalized()
	var right: Vector3 = (-pose[2] - back * back.dot(-pose[2])).normalized()
	return Transform3D(Basis(right, back.cross(right), back), pose[0])

func hold_scythe(delta: float) -> void:
	slash += delta / me.one.about().slow if me.one.alone() else delta
	# Carried upright at a slant, and swinging with every stride.
	var run := me.pace
	var carry := held(CARRY)
	carry.origin += Vector3(sin(me.bob) * 0.08, absf(cos(me.bob)) * 0.08 - 0.03, sin(me.bob * 2) * 0.04) * run + Vector3(0, sin(Time.get_ticks_msec() / 900.0) * 0.008, 0)
	carry.basis = Basis.from_euler(Vector3(sin(me.bob * 2) * 0.09 - 0.16, sin(me.bob) * 0.2, sin(me.bob) * 0.17) * run) * carry.basis
	carry = Transform3D(Basis.from_euler(Vector3(0.45, 0.3, 0.5) * me.dash) * carry.basis, carry.origin + Vector3(-0.06, -0.02, 0.06) * me.dash)
	var pose := carry
	if slash < SLASH_TIMES[-1]:
		var poses: Array = [slash_from] + SLASHES[combo].map(held)
		poses += [poses[-1], carry]
		var i := 0
		while slash > SLASH_TIMES[i]:
			i += 1
		var began: float = SLASH_TIMES[i - 1] if i else 0.0
		var t: float = (slash - began) / (SLASH_TIMES[i] - began)
		if i == 0 or i == 4: # smooth to wind up and recover; the cut is all speed
			t = smoothstep(0, 1, t)
		pose = poses[i].interpolate_with(poses[i + 1], t)
	me.gun.transform = Transform3D(pose.basis.scaled(Vector3.ONE * 0.65), pose.origin)
	swing_grip = lerpf(swing_grip, 1.0 if slash < SLASH_TIMES[2] else 0.0, 0.25)

func slashes() -> bool:
	return slash < SLASH_TIMES[-1]

# The next slash of the scythe. Which slash that is (combo), and the sound, come from shots.shoot.
func begins_slash(g: Dictionary) -> void:
	var s: Dictionary = g.stats
	slash = 0
	slash_from = Transform3D(me.gun.basis.orthonormalized(), me.gun.position)
	me.camera.rotation.z = [0.03, -0.03, 0.0, 0.045, 0.07][combo] * arena.hud.movement.value
	if combo == ONE_ARC: # the scythe swings the player as much as the player swings the scythe
		me.body.speed += Vector3(0.9, -0.5, -0.4)
		me.neck.speed += Vector3(-0.4, -1.4, 1.2)
		me.torso.speed.y -= 2.4
		me.velocity -= me.basis.x * 1.8
	me.get_tree().create_timer(CUT_TIME * (me.one.about().slow if me.one.alone() else 1.0), false).timeout.connect(reap.bind(s, combo))
	me.smith.swung(s)
	if arena.toll and is_instance_valid(arena.toll) and arena.toll.in_reach(me, s.reach):
		arena.toll.struck(-me.basis.z)

# Which way the blade's tip moves across the screen in a slash.
static func sweep(cut: int) -> Vector3:
	var tips: Array = [0, 2].map(func(i: int) -> Vector3:
		var pose: Array = SLASHES[cut][i]
		return pose[0] + pose[1].normalized() * 0.6 + pose[2].normalized() * 0.35)
	var way: Vector3 = tips[1] - tips[0]
	return Vector3(way.x, way.y, 0).normalized()

# The scythe cuts everything in front of you, the way the blade goes and about where you look.
# The dead still lying there get cut again.
func reap(s: Dictionary, cut: int) -> void:
	if arena.over:
		return
	me.reach.cut("slice")
	var way := me.camera.global_basis * sweep(cut)
	var normal := (me.camera.global_basis * sweep(cut).cross(Vector3.FORWARD)).normalized()
	arena.rush.swung(s.reach)
	if arena.job and not arena.job.done:
		arena.job.struck(s.reach, true)
	arena.worm.beaten(s.reach + 0.6, s.damage)
	arena.ropes.slashed(me.camera.global_position, -me.camera.global_basis.z, s.reach)
	if arena.shell:
		arena.shell.struck(me.position + Vector3.UP * 1.35, -me.basis.z, -me.camera.global_basis.z, minf(s.reach, 3.8))
	arena.shakes(me.position - me.basis.z * 1.3 + Vector3.UP * 1.1, 1.2, 0.3)
	var targets := in_front("enemies", s.reach) + in_front("bodies", s.reach)
	targets.sort_custom(func(a, b) -> bool: return a.position.dot(way) < b.position.dot(way))
	for b: RigidBody3D in in_front("gibs", s.reach): # before there are new gibs
		if b.has_meta("strung"): # half a parasite
			arena.spray(b.position, way, 0.6)
			arena.Leech.cut_loose(b, way)
	arena.rest.reaped(s.reach, way)
	for w: Node3D in in_front("warheads", s.reach):
		cuts_bomb(w)
	if me.holds.has("sewn"): # the scythe's blade counts whichever way the player looks
		me.holds.on.sewn.beaten_off()
	var healed := false
	for i in targets.size():
		if i: # in the order the blade gets there, which also spreads the work out
			await me.get_tree().physics_frame
		if is_instance_valid(targets[i]) and not targets[i].is_queued_for_deletion():
			var before := me.health
			arena.gushes = "arc"
			arena.blade = way
			cut_down(targets[i], s, normal, way)
			arena.gushes = ""
			if not healed and me.health > before:
				arena.play("harvest")
				healed = true

# A blade meets a warhead that lies about, and the blade sets the warhead off like a shot does (the user).
func cuts_bomb(w: Node3D) -> void:
	if w.mood not in ["lies", "held", "thrown"]:
		return
	arena.play_for_all("blade_casing", w.position)
	var sparks = arena.burst(w.position + Vector3.UP * 0.2, Color("ffd890"), 40, 0.05)
	sparks.fastest = 9
	me.rattle(0.5)
	w.shot()

# And the warhead a zombie carries: only if the blade gets to the warhead before the blade gets to the zombie, so from behind, or when the player looks right at the warhead. Cut the zombie
# down from the front and the warhead is the player's. Returns whether the blade got to the warhead.
func cuts_load(e: Node3D, normal: Vector3) -> bool:
	if e.health <= 0 or not e.gear or e.gear.what != "bomb" or not e.gear.still_worn():
		return false
	var eye := me.camera.global_position
	var bomb: Vector3 = e.gear.at_rest().origin - eye
	var chest: Vector3 = e.pieces[0].mesh.global_position - eye
	var ahead := -me.camera.global_basis.z
	var looks := ahead.angle_to(bomb) < 0.24 and ahead.angle_to(bomb) < ahead.angle_to(chest) * 0.6
	if not looks and (bomb.length() > chest.length() or absf(Plane(normal, blade_through(e)).distance_to(eye + bomb)) > 0.7):
		return false
	arena.hud.hit_marker(false)
	arena.play_for_all("blade_chain", eye + bomb)
	me.rattle(0.5)
	e.gear.hit(e.gear.mine[0], Vector3.ZERO, 100)
	return true

func cut_down(e, s: Dictionary, normal: Vector3, way: Vector3) -> void:
	var plane := Plane(normal, blade_through(e))
	if e.health <= 0:
		if e.rising <= 0 and e.pieces.size() < e.own + 6 and e.is_in_group("bodies"):
			arena.play("slice", null, 0.85, -5)
			e.slice(plane, way)
		return
	if e == me.leech or cuts_load(e, normal):
		return
	arena.hud.hit_marker(false)
	arena.play("blade_tick" if me.flight.how in ["leaps", "flies"] else "slice", null, randf_range(0.9, 1.1))
	arena.spray(blade_through(e), way, 2.4)
	me.body.speed.z -= 0.12
	me.kick.speed += Vector3(0.5, 0, randf_range(-0.7, 0.7))
	if e.kind in ["leech", "crow"]: # right through
		e.halve(plane.project(e.position) - e.position, normal, way, s.damage, 6.0)
		me.health = mini(me.health + s.heal, me.max_health)
		return
	if absf(normal.y) > 0.8 and e.clings_on(s.damage, e.CLING, true, way):
		return
	e.hurt(s.damage)
	if e.health > 0:
		e.gash(plane, way)
		return
	me.health = mini(me.health + s.heal, me.max_health)
	if e.rising <= 0:
		e.slice(plane, way)
	else: # still in the grave
		e.sever(1, way * 3 + Vector3.UP * 5)

# Where the blade meets a body: where the player looks, a little lower, but never past the body's edges.
func blade_through(e) -> Vector3:
	var chest: Vector3 = e.pieces[0].mesh.global_position
	var eye := me.camera.global_position
	var ahead := -me.camera.global_basis.z
	var off := eye + ahead * maxf((chest - eye).dot(ahead), 0.5) - chest
	var side := Vector3(off.x, 0, off.z).limit_length(0.12)
	return chest + Vector3(side.x, clampf(off.y, -0.5, 0.5) - randf_range(0, 0.45), side.z) * e.size
