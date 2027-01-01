extends RefCounted
# What the trigger does, and where a shot goes: bullets, arrows, the lightning, the beam and the gravity gun, everything along a line of fire, and what a hit does.
# What each gun does is in guns.gd, how the gun moves in the player's hands in player.gd, and blows with the gun or the scythe are in blows.gd.

const Player := preload("res://game/player.gd")
const Arena := preload("res://game/arena.gd")
const Guns := preload("res://game/guns.gd")
const Fire := preload("res://game/fire.gd")
const Arrow := preload("res://game/arrow.gd")
const Chain := preload("res://game/chain.gd")
const TROPHY := 0.05 # more damage for each
const TROPHIES := 20 # at most
const HEADSHOT := 2.0 # a pistol needs two, so you see the first one take a chunk
const LIMB := 0.6 # arms and legs come off before the shots kill
const OVERHEAT := 2.5
const KICK := {pistol = 0.8, sawed_off = 2.6, smg = 0.42, revolver = 2.0, rifle = 0.6, nail_gun = 0.55, minigun = 0.38, tesla = 1.5, gravity = 1.4, freeze = 0.05, crossbow = 1.5, bow = 0.35, hangman = 1.9, bone = 1.1, glutton = 1.6} # how hard each gun jumps

var me: Player
var arena: Node3D:
	get: return me.arena
var sends := false # the headshot just now hurls the body at others
var luck: float = Arena.Perks.LUCK # how often a perk that gives ammo back does so, and how often a deadly headshot goes on to others. Tests change the number
var bloom := 0.0 # how wild your fire has become, from 0 to 1
var trophies := 0 # heads you've taken since you were last hurt
var hits := 0 # for every fifth one

func _init(player: Player) -> void:
	me = player

func update_gun(delta: float) -> void:
	me.cooldown -= delta
	me.click -= delta
	if Input.is_action_just_pressed("shoot"):
		me.click = Player.CLICK
	if Input.is_action_just_pressed("swap"):
		me.loadout.equip((me.slot + 1) % me.guns.size())
		arena.hud.did("swap")
	for i in me.loadout.SLOTS:
		if Input.is_action_just_pressed("slot%d" % (i + 1)) and i != me.slot:
			me.loadout.equip(i)
			arena.hud.did("swap")
	var g := me.weapon()
	var s: Dictionary = g.stats
	if g.has("away"):
		return
	if me.tiny.is_small(): # a gun as big as a match
		s = s.merged({damage = me.tiny.shot(s.damage)}, true)
	if me.reloading > 0:
		me.reloading -= delta
		me.held_for = 0
		bloom = 0
		if me.reloading <= 0:
			me.heat = 0
			var free: bool = me.glutton.feasts() # out of a body on the floor
			var moved := mini(s.mag - g.ammo, g.reserve if not free else s.mag)
			g.ammo += moved
			g.reserve -= moved * int(not free)
		return
	var trigger := Input.is_action_pressed("shoot")
	me.held_for = me.held_for + delta if trigger else 0.0
	bloom = move_toward(bloom, float(trigger and me.reloading <= 0), delta / 1.1)
	if not trigger:
		me.heat = maxf(me.heat - delta * 0.4, 0)
	var alone := me.one.alone()
	var load: bool = Input.is_action_just_pressed("reload") or g.ammo == 0 and not arena.bets.is_dry() or me.axe != null and me.axe.loading > 0
	if alone and me.axe and me.holds.has("axe") and load and g.ammo < s.mag and g.reserve > 0 and not me.one.reloads(g):
		me.axe.lends_a_hand()
	elif alone and Input.is_action_just_pressed("reload") and not me.one.reloads(g) and s.mag:
		me.one.fumbles()
	if g.ammo < s.mag and (g.reserve > 0 or g.id == "glutton" and me.glutton.body_near() != null) and (load or me.one.again > 0) and not me.sprinting and not me.smith.roped() and not arena.ropes.held and (not alone or me.one.reloads(g)):
		me.reload_time = s.reload * (0.5 if "hands" in me.perks else 1.0) * me.smith.reloads(g) * (me.one.LONGER if alone else 1.0) * (1.5 if me.down else 1.0)
		me.reloading = me.reload_time
		arena.hud.did("reload")
	elif me.one.arrow():
		if me.click > 0:
			me.click = 0
			me.one.stab(g)
	elif s.get("mode") == "draw" and g.ammo > 0:
		if trigger and me.cooldown <= 0 and me.dash < 0.3:
			if me.draw <= 0:
				arena.play("draw", null, 0.74 / s.draw, -3)
			elif me.draw >= 1 and floori((me.held_for - delta) * 1.36) < floori(me.held_for * 1.36):
				arena.play("taut", null, randf_range(0.81, 1.08), minf(-6, me.held_for - 12))
			me.draw = minf(me.draw + delta / s.draw * (1.5 if "hands" in me.perks else 1.0), 1)
			me.click = 0
		elif me.draw > 0.12 and not trigger:
			shoot(g)
		else: # not drawn far enough to shoot
			me.draw = move_toward(me.draw, 0, delta * 5)
	elif s.has("jar") and g.ammo > 0:
		if trigger and me.cooldown <= 0 and me.dash < 0.3:
			me.smith.charge_up(mini(s.jar, g.ammo), delta)
			me.click = 0
		elif me.smith.jar > 0:
			shoot(g)
	elif arena.ropes.held and not (me.holds.has("throat") and me.holds.on.throat.ready()): # one end is out there, and the other end still in the gun
		me.click = 0
		if arena.ropes.waits(delta) and me.cooldown <= 0:
			shoot(g)
	elif me.smith.sickle: # the sickle isn't back yet
		pass
	elif me.cooldown <= 0 and me.dash < 0.3 and (me.click > 0 or trigger and (s.has("auto") or me.smith.fanning())):
		me.click = 0
		if g.ammo == 0 and s.get("mode") != "swing":
			arena.play("click")
			if me.one.alone(): # V is for that, and may do something else now
				me.cooldown = 0.25
			else:
				me.blows.melee()
		else:
			shoot(g)

func shoot(g: Dictionary) -> void:
	var s: Dictionary = g.stats
	me.knacks.fires()
	var mode: String = s.get("mode", "bullet")
	arena.hud.did("hangshot" if me.edge.hangs() else "shoot")
	if mode == "well":
		me.caught = me.caught.filter(func(e) -> bool: return is_instance_valid(e) and e.held > 0)
	var off: Dictionary = me.flight.off_what() if mode == "well" else {} # what you kick yourself off
	var flinging: bool = mode == "well" and (not me.caught.is_empty() or me.smith.stone != null or me.flight.holding >= 0 or arena.rest.holds_some())
	me.cooldown = s.delay * (lerpf(1.0, 0.4, minf(me.held_for / 2.5, 1)) if s.has("ramp") else 1.0) * (me.one.about().get("slow", 1.0) if me.one.alone() else 1.0) if not me.smith.fanning() else s.fan
	var report: String = "gun_" + (g.fit if g.fit in ["slug", "pillow", "switch", "snow"] else "choke" if "sawed_off_choke" in g.get("extras", {}).values() else s.get("report", g.id))
	if flinging or off:
		report = "repulse"
	if mode == "swing":
		me.blows.combo = me.blows.ONE_ARC if me.one.alone() else (me.blows.combo + 1) % me.blows.ONE_ARC if me.blows.slash < me.blows.COMBO else 0
		report = ["gun_scythe", "gun_reverse", "gun_cleave", "gun_reap", "gun_hook"][me.blows.combo]
	var speed: float = [1.0, 0.93, 0.86][g.level]
	var gain := -1.5 if s.has("blast") else 0.0
	if report == "gun_bone":
		var barrel: String = g.get("extras", {}).get("barrel", "")
		match barrel:
			"bone_barrel_runner": report = "gun_shin"
			"bone_barrel_spitter": report = "gun_spit"
			"bone_barrel_host": report = "gun_teeth"
			"bone_barrel_brute": report = "gun_humerus"
			"bone_barrel_gargoyle": report = "gun_flint"
			"bone_barrel_floater": report = "gun_bladder"
			"bone_barrel_summoner": report = "gun_staff"
	if report == "gun_glutton":
		var full: float = me.glutton.fed(g)
		report = "gun_hoarse" if full < 0.26 else "gun_ravenous" if full > 0.72 else report
		speed *= 1.13 - 0.23 * full
		gain += 2.0 * full - 1.0
	var close_shot: bool = me.holds.has("throat") and me.holds.on.throat.ready() and mode not in ["well", "frost", "swing"]
	arena.play(report, null, speed * (0.86 if close_shot else 1.0), gain - (4 if close_shot else 0))
	if arena.coop:
		arena.coop.net.tell("noise", [report, speed, gain])
	if mode == "swing":
		me.blows.begins_slash(g)
		return
	if arena.toll and is_instance_valid(arena.toll): # a dead boss's bell rings, whatever hits the bell
		arena.toll.shot_at(me, me.aim_way(), s.get("flies", 0.0))
	me.hand = (me.hand + 1) % me.hands.size() if me.one.pair() and me.fall.raised <= 0 else 0 # left, right, left. Only the right one while the left arm is up against the light
	me.recoil[me.hand] = 1.0
	jump_back(g.id)
	me.flight.recoils(g.id)
	me.sled.recoils(KICK.get(g.id, 0.5))
	me.flash_time = 0.04 if not s.has("flies") else 0.0
	var dark := maxf(arena.gloom, arena.rush.dusk * 0.75)
	me.flash.omni_range = 7 + 11 * dark # where there's no other light you see by your shots
	me.flash.light_energy = (0.7 + 0.45 * Fire.ALL.get(g.id, {light = 0.6}).light) * (1 + 3.5 * dark) * me.Settings.flashes()
	me.flash.light_specular = 0.5 - 0.42 * dark
	me.flash_mesh.position.x = me.hands[me.hand].position.x
	if s.has("shells"): # the empty one flies out, and hits the floor
		var side := 1.0 - 2.0 * me.hand
		arena.brass.out(g.id, me.gun.global_transform * Vector3(me.flash_mesh.position.x + 0.05 * side, 0.03, -0.06), me.camera.global_basis.x * side, me.velocity)
	if me.fire.kind and not flinging and not s.has("hushed"):
		me.fire.position = me.flash_mesh.position
		me.fire.go(arena)
		Fire.smokes(arena, g.id, g.level, Color(g.stats.glow), me.flash_mesh.global_position, me.aim_way(), me.fire.ports)
	var arrows := maxi(volley(), 1)
	if not flinging and not me.endless and not (arena.ropes.held and not close_shot): # both ends of a rope are one shot
		g.ammo -= arrows
		if g.ammo == 0: # nothing left: the slide stays open
			me.get_tree().create_timer(0.09, false).timeout.connect(arena.play.bind("lock", null, 1.0 if g.id == "pistol" else 0.8))
	if s.has("heat"):
		me.heat += s.heat
		if me.heat >= 1:
			me.reload_time = OVERHEAT
			me.reloading = OVERHEAT
			arena.play("purge", null, 0.74, 3)
	s = me.smith.loads(g, s)
	if me.holds.has("throat") and me.holds.on.throat.ready():
		me.holds.on.throat.point_blank(s)
		return
	if me.reach.ready():
		me.reach.shoots_into_box()
		return
	match mode:
		"bullet": bullets(s)
		"frost": beam(s)
		"arc": lightning(s)
		"arrow": loose(g)
		"rope": arena.ropes.shoots(s)
		"draw":
			loose(g, maxf(me.draw, 0.2), arrows)
			me.loosed = me.draw
			me.draw = 0
		"well":
			if me.flight.holding >= 0:
				me.flight.throws()
			elif off:
				me.flight.kicks(off)
			elif me.smith.stone:
				me.smith.hurl_stone(s)
			elif flinging:
				fling(s)
			else:
				grab(s)

# How many arrows go off together.
func volley() -> int:
	return mini(me.weapon().stats.get("volley", 1), me.weapon().ammo)

func jump_back(id: String) -> void:
	var s: Dictionary = me.weapon().stats
	var k: float = KICK.get(id, 0.5) * (lerpf(2.0, 1.0, me.aim) if s.has("bloom") else 0.55 if me.smith.fanning() else 1.0) * s.get("kick", 1.0)
	me.kick.speed += Vector3(randf_range(1.9, 2.5), randf_range(-0.9, 0.9), randf_range(-1.6, 1.6)) * k
	me.shove.speed += Vector3(0, 0.25, randf_range(1.1, 1.4)) * minf(k, 1.8)
	me.one.kicks()

# A streak from the barrel, wherever the barrel goes.
func trail(to: Vector3, color: Color, width := 0.02, time := 0.05) -> void:
	arena.tracer(me.flash_mesh.global_position, to, color, width, time, me.flash_mesh)

# How far an enemy has gone on since the picture the player aims by: what was left of the way when the picture was drawn, and the way of this step, because enemies move before the player
# (notes/glide.md). Only for what the player aims, not for a drone.
func late(e: Variant, from: Vector3) -> Vector3:
	if not e is Arena.Enemy or e.health <= 0 or e.physics_interpolation_mode != Arena.GLIDES or from != me.camera.global_position:
		return Vector3.ZERO
	var on: Vector3 = e.position - e.stood
	return e.moved_by * (1 - me.seen) + (on if on.length_squared() < 1 else Vector3.ZERO)

# Everything along a line of fire: zombies the shot goes through, then where the shot stops.
func trace(dir: Vector3, pierce: int, from := me.camera.global_position, reach := 100.0, skip: Array[RID] = []) -> Dictionary:
	var parts: Array = arena.rift.bends(from, dir, reach) if arena.rift else []
	if parts.size() < 2:
		return trace_on(dir, pierce, from, reach, skip)
	var all := {hits = [], dead = [], end = from, wall = false}
	for p: Array in parts: # over the gap to the other half of the floor, where the player sees everything elsewhere (rift.gd)
		var found := trace_on(p[1], pierce - all.hits.size(), p[0], p[2], skip)
		found.hits = all.hits + found.hits
		found.dead = all.dead + found.dead
		all = found
		if found.wall or found.hits.size() > pierce:
			break
	return all

func trace_on(dir: Vector3, pierce: int, from: Vector3, reach: float, skip: Array[RID]) -> Dictionary:
	var found := {hits = [], dead = [], end = from + dir * reach, wall = false}
	while true:
		var hit: Dictionary = arena.ray(from, from + dir * reach, Arena.WORLD | Arena.ENEMY | Arena.DEAD | Arena.ROOF, skip)
		if not hit:
			arena.pierce(from, found.end)
			return found
		skip.append(hit.rid)
		var who = hit.collider.get_meta("zombie") if hit.collider.has_meta("zombie") else hit.collider
		if hit.collider.has_meta("stone_hand"): # the hand of the friend who is the tower
			arena.haunt.struck(hit.collider.get_meta("stone_hand"), hit.position)
			continue
		if hit.collider.collision_layer & Arena.DEAD: # dead bodies never stop a shot
			hit.collider = who
			if who is Arena.Enemy:
				for b in who.parts:
					skip.append(b.get_rid())
				hit.merge(who.struck(from + late(who, from), dir), true)
			found.dead.append(hit)
			continue
		if hit.collider.has_meta("outline"): # the outline is roomier than the body inside
			var met: Dictionary = who.struck(from + late(who, from), dir)
			if not met or arena.ray(from, met.position, Arena.WORLD):
				continue
		found.end = hit.position
		if not who.has_method("hurt"):
			found.wall = true
			found.normal = hit.normal
			found.what = hit.collider
			if hit.collider.has_meta("bell"):
				hit.collider.get_meta("bell").struck(hit.position, dir)
			if hit.collider.has_meta("target"): # opposite the gunsmith
				hit.collider.get_meta("target").struck(hit.position, dir)
			arena.pierce(from, found.end)
			return found
		hit.collider = who
		if found.hits.any(func(h: Dictionary) -> bool: return h.collider == who): # another part of a ragdoll
			continue
		hit.merge(hit.collider.struck(from + late(who, from), dir), true)
		hit.head = hit.piece == 1 if hit.has("piece") else hit.collider.is_head(hit.position)
		found.hits.append(hit)
		if found.hits.size() > pierce:
			return found
	return found

# What one hit does. Returns whether the hit saved the player the round.
func deal(hit: Dictionary, s: Dictionary, dir: Vector3, hurts: int) -> bool:
	hurts = int(hurts * (1 + TROPHY * trophies) * me.knacks.harder())
	var was_alive: bool = hit.collider.health > 0
	arena.gushes = "sheet" if s.get("pellets", 1) > 3 or s.damage > 400 else "jet"
	var saves := strikes(hit, s, dir, hurts)
	arena.gushes = ""
	me.knacks.hits(hit, was_alive)
	marks(hit.collider)
	return saves

# The player's doll takes the face of an enemy that the player shoots.
func marks(e: Variant) -> void:
	if me.holds.has("doll"):
		me.holds.on.doll.meets(e)

func strikes(hit: Dictionary, s: Dictionary, dir: Vector3, hurts: int) -> bool:
	var e = hit.collider
	var head: bool = hit.head
	var was_alive: bool = e.health > 0
	if not head and e.clings_on(hurts):
		return false
	if hit.has("piece"):
		e.wound(hit.piece, hit.on_piece, (hurts if not s.has("flies") else s.get("bores", 10)) * (2 if "saw" in me.perks and e.is_limb(hit.piece) else 1)) # an arrow makes a small hole, or the arrow would have nothing to stick in
	e.hurt(int(hurts * (HEADSHOT if head else LIMB if hit.has("piece") and e.is_limb(hit.piece) and "saw" not in me.perks else 1.0)), head)
	if head and was_alive and e.health <= 0 and "kin" in me.perks and randf() < luck: # with every headshot the coffin was far too strong (the user, 2026-12-31)
		next_of_kin(e, s)
	if "frost" in me.perks and e.health > 0:
		e.chill(0.16 / sqrt(s.get("pellets", 1)), 0, 120)
	if s.has("pop") and head and was_alive and e.health <= 0:
		arena.blast(hit.position, s.pop, int(s.damage * 0.75))
	if "locker" in me.perks and hit.has("piece") and e.health > 0 and e.cold > 0.3 and not e.boss and Engine.get_physics_frames() - e.snapped > 6:
		e.snapped = Engine.get_physics_frames()
		var limbs: Array = [2, 3, 4, 5].filter(func(i: int) -> bool: return not e.pieces[i].has("gone"))
		if limbs:
			var i: int = hit.piece if hit.piece in limbs else limbs.pick_random()
			e.sever(i, dir * 6 + Vector3.UP * 2)
			e.lose(i)
			arena.play("shatter", e.position, 1.3, -6)
	if s.has("nail"):
		e.nail(dir, s.get("fuse", 0.0), s.damage)
	me.smith.hits(hit, s)
	return head and was_alive and "steady" in me.perks

# power: how far the bow was drawn. many: with more than one arrow, the outer two arrows have a chain in between.
func loose(g: Dictionary, power := 1.0, many := 1) -> void:
	var s: Dictionary = g.stats.duplicate()
	s.damage = int(s.damage * lerpf(0.15, 1, pow(power, 1.6)))
	if g.get("burning"):
		s.burns = me.smith.HOT
	for i: int in s.get("pellets", 1) if many != 2 else 0:
		var a := Arrow.new()
		a.arena = arena
		a.gun = g
		a.stats = s
		a.bolt = s.has("bolt")
		var aside: float = (i - (s.get("pellets", 1) - 1) / 2.0) * s.get("spread", 0.0)
		var dir := (me.aim_way() + me.camera.global_basis.x * aside).normalized()
		a.velocity = dir * s.flies * lerpf(0.4, 1, power) + Vector3.UP * 0.9 # so the arrow flies true at about 15 metres
		a.position = me.camera.global_position
		arena.game.add_child(a)
		if i == s.get("pellets", 1) / 2 and s.has("winch"):
			me.smith.pay_out(a)
		a.look_at(a.position + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
		if arena.coop:
			arena.coop.net.tell("loosed", [a.position, a.velocity])
	if many > 1:
		var chain := Chain.new()
		chain.arena = arena
		chain.stats = s
		chain.power = power
		chain.way = me.aim_way()
		chain.across = me.camera.global_basis * Vector3.RIGHT.rotated(Vector3.BACK, -me.lean * Player.TILT)
		chain.across = (chain.across - chain.way * chain.across.dot(chain.way)).normalized()
		arena.game.add_child(chain)
		chain.launch(g, me.camera.global_position)
		if arena.coop:
			arena.coop.net.tell("chained", [me.camera.global_position, chain.way, chain.across, power])

func arrow_hits(hit: Dictionary, g: Dictionary, s: Dictionary, dir: Vector3) -> void:
	var far := Guns.at_range(s, me.camera.global_position.distance_to(hit.position))
	var e = hit.collider
	e.sliced = e.sliced or e.health > 0 # an arrow makes a hole, and doesn't burst enemies
	if deal(hit, s, dir, int(s.damage * far)) and randf() < luck:
		g.reserve = mini(g.reserve + 1, g.stats.reserve)
	if "heavy" in me.perks:
		hits += 1
		if hits % 5 == 0 and e.rising <= 0:
			e.launch(dir, 15)
	if e.health <= 0 and e.rising <= 0 and hit.has("piece") and s.has("bolt"): # carried off the feet, and onto the wall if there is one
		e.limp()
		e.maul(hit, s, dir, 15)
	arena.hud.hit_marker(hit.head)
	arena.play("headshot" if hit.head else "hit", null, 0.8, 1)
	arena.play_for_all("pierce", hit.position, 0.86 if s.has("bolt") else 1.12)

# How far from where the gun points a bullet may go, as a share of the distance.
func scatter(s: Dictionary) -> float:
	return (s.get("spread", 0.0) * (1 + s.get("bloom", 0.0) * bloom) + me.one.scatter()) * (1 - me.aim * s.get("choke", 0.65))

func bullets(s: Dictionary) -> void:
	var color := Color(s.glow).lerp(Color("ffe08a"), 0.5)
	var struck := {} # zombie: how many pellets
	var dealt := {} # and how much the pellets hurt
	var headshot := false
	var saved := false
	if "words" in me.perks and me.weapon().ammo == 0: # that was the last one
		s = s.duplicate()
		s.damage *= 4
		me.rattle(0.5)
	for i: int in s.get("pellets", 1):
		var off := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * scatter(s)
		var dir := (me.aim_way() + me.camera.global_basis.x * off.x + me.camera.global_basis.y * off.y).normalized()
		var shot := trace(dir, s.get("pierce", 0))
		if me.holds.has("throat"):
			me.holds.on.throat.shot_through(me.camera.global_position, dir, s)
		maul(shot.dead, s, dir)
		for hit: Dictionary in shot.hits:
			var e = hit.collider
			var head: bool = hit.head
			headshot = headshot or head
			var hurts := int(s.damage * Guns.at_range(s, me.camera.global_position.distance_to(hit.position)))
			struck[e] = struck.get(e, 0) + 1
			dealt[e] = dealt.get(e, 0) + hurts
			saved = deal(hit, s, dir, hurts) or saved
			if s.has("ricochet"):
				ricochet(e, s, color)
		if arena.horde.is_there() and i < 5:
			arena.horde.shot(me.camera.global_position, shot.end, shot.what if shot.wall else null)
		if arena.freefall.adrift:
			arena.freefall.shot_at(me.camera.global_position, shot.end)
		if shot.wall and arena.horde.ramp and is_same(shot.what, arena.horde.ramp):
			pass # bodies, and no stone
		elif shot.wall and shot.what.has_meta("flesh"):
			arena.goal.bridge.bleeds(shot.end, dir)
		elif shot.wall and arena.worm.shot(shot.what, shot.end, s.damage * Guns.at_range(s, me.camera.global_position.distance_to(shot.end)), dir):
			pass # flesh, and no stone
		elif shot.wall:
			var meets: Vector3 = arena.clings.surface(shot.end, dir)
			arena.burst(meets, Color("ffc060"), 5)
			me.one.chews(shot.end, shot.normal)
			arena.holes.bullet(meets + dir * 0.04, arena.Holes.bite(s.damage * Guns.at_range(s, me.camera.global_position.distance_to(shot.end))) * s.get("wall", 1.0), dir)
			me.reach.shot_at(shot.end)
			if shot.what.has_meta("lamp"): # the last one there was (memory.gd)
				shot.what.get_meta("lamp").goes_out()
			else:
				arena.wears(shot, s, dir)
			arena.wears_down(shot.what, shot.end, s.damage)
			if i == 0 and not s.has("blast") and not shot.what.has_meta("target"):
				me.get_tree().create_timer(0.04 if s.has("hushed") else 0.085, false).timeout.connect(arena.play.bind("impact", shot.end, 1.0, s.get("hushed", 0.0) * 0.5))
		if s.has("blast"):
			arena.blast(shot.end, s.blast, s.damage, true, "meat" if shot.hits else "masonry" if shot.wall else "airburst")
		if i < 4: # enough to see the spread
			trail(shot.end, color, s.get("wide", 0.013), 0.05 if not s.has("wide") else 0.16)
	if saved and randf() < luck:
		me.weapon().ammo = mini(me.weapon().ammo + 1, s.mag)
	if "heavy" in me.perks:
		for e in struck:
			hits += 1
			if hits % 5 == 0 and e.rising <= 0:
				e.launch(-me.camera.global_basis.z, 15)
				me.rattle(0.4)
	if struck:
		arena.hud.hit_marker(headshot)
		# A moment after the bang. The more the shot hurts, the deeper the sound.
		land("headshot" if headshot else "hit", dealt.values().max(), s.get("hushed", 0.0))
	if s.has("knock"):
		var push := -me.camera.global_basis.z
		for e in struck.keys():
			for other in (arena.near(e.position, s.shove) if s.has("shove") else [e]):
				if me.holds.keeps(other):
					continue
				other.launch(push, s.knock * (1.0 if s.has("heavy") else clampf(struck.get(other, 4) / 5.0, 0.3, 1.0)) * clampf(1.6 - other.position.distance_to(me.position) / 12, 0.2, 1))

# What a deadly headshot sets off. e is still standing, and dies right after this.
func took_head(e) -> void:
	arena.bets.did("heads")
	if arena.studio and arena.studio.live:
		arena.studio.live.head_at = Engine.get_physics_frames()
	trophies = mini(trophies + 1, TROPHIES) if "trophies" in me.perks else 0
	if "chill" in me.perks and randf() < luck: # every time was far too strong, as with NEXT OF KIN (the user, 2026-12-31)
		arena.burst(e.middle(), Color("a8f0ff"), 40, 0.09)
		arena.play("freeze", e.position)
		for other in arena.near(e.position, 5):
			if other != e:
				other.chill(0.6, 0, 120)
	sends = "sendoff" in me.perks and randf() < luck
	e.sliced = e.sliced or sends # or there'd be nothing left to send

# The rest of the body flies at the enemy behind, and takes that enemy along.
func send_off(e) -> void:
	if e.rising > 0 or not sends:
		return
	var way: Vector3 = ((e.position - me.position) * Vector3(1, 0, 1)).normalized()
	var next: Node3D = nearest(e.position + way * 4, 7, [e]) # not an enemy in front of the body
	if next:
		e.throw_to([next.position + Vector3.UP * (0.5 if next.crawling else 1.1)], int(180 * sqrt(e.toughness(arena.wave))), false)
	else:
		e.launch(way, 12)

# Something for the living, out of the pockets of the dead.
func rob() -> void:
	var g := me.weapon()
	if g.stats.mag and not g.has("away") and randf() < luck:
		g.ammo = mini(g.ammo + maxi(1, g.stats.mag / 5), g.stats.mag)

# A deadly headshot goes on to the nearest other head, for as long as each one dies.
func next_of_kin(from, s: Dictionary) -> void:
	var done := [from]
	while done.size() < 6:
		var last = done[-1]
		var e = nearest(last.position, 12, done)
		if not e:
			return
		done.append(e)
		arena.tracer(last.position + Vector3.UP * 1.5, e.position + Vector3.UP * (0.4 if e.crawling else 1.5), Color("b06bff"), 0.05, 0.18)
		e.hurt(int(s.damage * HEADSHOT), true)
		if e.health > 0:
			return

# What a shot does to the dead and to what's left of the dead.
func maul(dead: Array, s: Dictionary, dir: Vector3) -> void:
	var force: float = clampf(5 + s.damage * 0.07, 6, 18) / pow(s.get("pellets", 1), 0.7) * (1.4 if s.has("knock") else 1.0)
	for hit: Dictionary in dead:
		if hit.collider is RigidBody3D:
			arena.knock_about(hit.collider, hit.position, dir, force)
		else:
			var left := s
			if s.has("fade"):
				left = s.duplicate()
				left.damage = int(s.damage * Guns.at_range(s, me.camera.global_position.distance_to(hit.position)))
			hit.collider.maul(hit, left, dir, force)

# The normal hit lands over the next quiet shot. Tuck the impact behind the bolt.
func land(sound: String, damage: int, hushed := 0.0) -> void:
	me.get_tree().create_timer(0.04 if hushed < 0 else 0.062, false).timeout.connect(arena.play.bind(sound, null, clampf(1.12 - damage * 0.0016, 0.72, 1.12), hushed))

func ricochet(from, s: Dictionary, color: Color) -> void:
	var at = from
	var done := [from]
	for i: int in s.ricochet:
		at = nearest(at.position, 8, done)
		if not at:
			return
		arena.tracer(done[-1].position + Vector3.UP * 1.2, at.position + Vector3.UP * 1.2, color)
		at.hurt(s.damage)
		done.append(at)

func nearest(to: Vector3, reach: float, skip: Array):
	var best = null
	for e in arena.near(to, reach):
		if e not in skip and not me.holds.keeps(e) and (best == null or e.position.distance_to(to) < best.position.distance_to(to)):
			if arena.ray(to + Vector3.UP * 1.3, e.position + Vector3.UP * 1.3, Arena.WORLD).is_empty():
				best = e
	return best

func lightning(s: Dictionary) -> void:
	var shot := trace(me.aim_way(), 0)
	var from := me.flash_mesh.global_position
	var done := []
	# Doesn't have to be a clean hit.
	var at = shot.hits[0].collider if shot.hits else nearest(shot.end - Vector3.UP * 1.0, 4, done)
	if not at:
		trail(shot.end, Color(s.glow))
	while at and done.size() < s.chain:
		var to: Vector3 = at.position + Vector3.UP * 1.2
		if done:
			arena.tracer(from, to, Color(s.glow), s.get("wide", 0.07), 0.15)
		else:
			trail(to, Color(s.glow), s.get("wide", 0.07), 0.15)
		at.slow = 1.0
		if s.has("wide") and done.size() > 2: # the enemies are fried, and don't all burst
			at.sliced = true
			me.smith.fry(at)
		if done.size() < 2:
			at.hurt(s.damage)
		else: # a dozen dying at once is too much for one step
			arena.later.append([at.get_instance_id(), "hurt", [s.damage]])
		done.append(at)
		from = to
		at = nearest(at.position, 7, done)
	if done:
		marks(done[0])
		arena.hud.hit_marker(false)
	if shot.wall and not done and arena.worm.shot(shot.what, shot.end, s.damage, me.aim_way()):
		return
	if not done:
		arena.wears_down(shot.get("what"), shot.end, s.damage)
	if shot.wall and not done: # lightning tears stone apart
		arena.holes.shot(shot.end, minf(0.62 * pow(s.damage / 260.0, 0.3), 1.3), me.aim_way())
		arena.wears(shot, s, me.aim_way())
	arena.hose.conducts(done[0] if done else null, shot.end)
	if s.has("sky"):
		me.smith.strike_down(done[0].position if done else shot.end, s)
	for e in arena.near(shot.end, 5, "bodies"): # the dead twitch
		for b: RigidBody3D in e.parts:
			b.apply_central_impulse((e.random_direction() + Vector3.UP) * randf_range(1, 3.5) * b.mass)

func beam(s: Dictionary) -> void:
	if s.has("cone"):
		me.smith.blizzard(s)
		return
	var shot := trace(me.aim_way(), s.pierce)
	for hit: Dictionary in shot.hits:
		if hit.collider.frozen > 0 and me.held_for < 0.1: # let go and click again to shatter the frozen enemy
			hit.collider.hurt(1)
			continue
		marks(hit.collider)
		hit.collider.chill(s.chill, s.damage, s.shatter)
	trail(shot.end, Color(s.glow), 0.04)
	arena.burst(shot.end, Color(s.glow), 4)
	if shot.wall:
		arena.worm.shot(shot.what, shot.end, maxf(s.damage, 6), me.aim_way())
	if s.has("glazes") and shot.wall and shot.normal.y > 0.7:
		me.smith.glaze(shot.end, s.glazes)

func grab(s: Dictionary) -> void:
	var friend: int = me.flight.aimed_friend()
	if friend >= 0:
		me.flight.picks_up(friend)
		return
	var from := me.camera.global_position
	var shot := trace(me.aim_way(), 0)
	var reach := minf(from.distance_to(shot.end), 22)
	var at := from + me.aim_way() * maxf(reach - 1.6, 1.5) # clear of the wall the shot hit
	at.y = me.position.y + 2.2
	var aimed: Vector3 = from + me.aim_way() * reach + Vector3.DOWN # enemies overhead come down to this point
	me.caught = me.get_tree().get_nodes_in_group("enemies").filter(func(e) -> bool: return not me.holds.keeps(e) and minf(e.position.distance_to(at), e.position.distance_to(aimed)) < s.radius) + arena.near(at, s.radius, "bodies").filter(func(e) -> bool: return e.rising <= 0)
	me.caught += arena.carriers.to_grab(at, aimed, s.radius) + arena.near(at, s.radius, "collectors")
	for e in me.caught:
		e.grab(at)
	arena.rest.pulled(at, s.radius)
	arena.burst(at, Color(s.glow), 40)
	if not me.caught and not (me.ledge.out_there() and arena.debt.blast(aimed + Vector3.UP, s.radius)) and s.has("stone"): # the gravity gun plucks stones off the wall
		me.smith.tear_out(aimed)

# Each caught enemy flies from where the enemy floats to the point the player is aiming at. The nearest goes first and the enemies come down one after another.
func fling(s: Dictionary) -> void:
	var from := me.camera.global_position
	var dir := me.aim_way()
	var skip: Array[RID] = []
	for e in me.caught:
		e.held = 1.0
		skip.append(e.get_rid())
		for b in e.parts:
			skip.append(b.get_rid())
	var shot := trace(dir, 0, from, 100.0, skip)
	var goals := [shot.end + shot.get("normal", Vector3.ZERO) * 0.3]
	if arena.is_roof(goals[0]) and goals[0].y > arena.floor_y(arena.wave) - 0.6: # where two slabs of the roof meet, the surface can face sideways
		goals[0].y = maxf(goals[0].y, arena.floor_y(arena.wave) + 0.3)
	if not shot.hits and (not shot.wall or arena.ways.is_low_edge(shot.end + dir * 0.1)):
		goals = arena.ways.way_out(from, dir if not shot.wall else Vector3(dir.x, 0, dir.z).normalized())
		shot.wall = false
	if me.ledge.over > 0.5:
		goals = me.ledge.down(dir)
		shot.wall = false
	arena.rest.hurled(goals[0])
	if me.caught:
		arena.hud.did("fling")
	me.caught.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(goals[0]) < b.position.distance_squared_to(goals[0]))
	for i in me.caught.size():
		me.get_tree().create_timer(i * 0.045, false).timeout.connect(me.caught[i].throw_to.bind(goals, s.damage, shot.wall, from))
	me.caught = []
