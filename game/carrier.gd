extends Node3D
# Carriers wear what the player wants. On two ordinary floors out of three a carrier comes with something: a convict bent under a warhead
# chained to the convict's back, a dead soldier hung with cartridge belts, or an executioner with the executioner's own axe in the skull. And in every boss
# sticks a wonder weapon the player doesn't have (prize.gd). Nothing carried is an icon: the gear is blocks on the carrier's body that can be shot, that go
# where the carrier goes, and that fall off when the carrier dies.
# Which carrier comes on which floor is worked out from the tower, so all players agree (`who`). The carrier's `look` is one beyond the usual (bodies.gd),
# which is all friends have to be told: enemy.gd gives a zombie with that look the `gear` (gear.gd). What lies about afterwards is in `loose`, by
# the tag of the carrier: warhead.gd, belts.gd, axe.gd. The player who kills the carrier says where the gear fell (`lays`), and what else happens to the gear
# goes through `tell` and `hear`.

const Arena := preload("res://game/arena.gd")
const Bodies := preload("res://game/bodies.gd")
const Warhead := preload("res://game/warhead.gd")
const Belts := preload("res://game/belts.gd")
const Axe := preload("res://game/axe.gd")
const Prize := preload("res://game/prize.gd")
const Gear := preload("res://game/gear.gd")
const Gold := preload("res://game/gold.gd")
const Rodeo := preload("res://game/rodeo.gd")
const ALL := Gear.ALL
const WHO := Gear.WHO
const CRACK := {reach = 5.8, hurts = 72, least = 10, enemies = 260}
const COMPANY := [3, 3, 2, 4] # so many more come with the warhead, there and further up, or there'd be nobody to burn
const GENTLE := 4 # floors on which a player who has never met a carrier gets to know the rest of the game first
const DRY := 0.3 # share of all the player's bullets still left
const AGAIN := 28.0 # seconds from one who helps you out to the next
const BEHIND := 5 # and the carrier comes after so many zombies, or the player would meet the carrier alone
const ONE_IN := 40.0 # so many dead enemies leave a golden skull (gold.gd),
const APART := 50.0 # and never two within so many seconds
const HEAD := 2 # so many of a tide walk before the carrier with the warhead. The rest come around and behind the carrier

var arena: Node3D
var gentle := false # you've never met one, in any run
var helped := -INF # when a carrier was last sent with bullets
var worn: Array[Gear] = []
var loose := {} # what lies about: which carrier wore the gear, and what the gear is
var came := false # this floor's
var comes_at := 0 # with so many still to come,
var comes_with := 1 # or with this tide
var gathered := false # the convict's company is coming
var asked := "" # by the console
var prize: Prize # what sticks in the boss, or lies on the roof
var cooking := {} # who or what is going off
var unpaid := 0.0 # seconds in which nobody's death earns you anything
var double := 0.0 # seconds that everything still pays double
var luck := 1 / ONE_IN # tests change the number
var gilded := -INF # when an enemy last left a golden skull
var skulls := {} # which player has the axe out of which executioner, by the executioner's tag

func _init() -> void:
	name = "carriers"

# --- Who comes, and when ---

# What a carrier brings to this floor, or "". A bag of three kinds, dealt out over two of every three floors but never the first, and
# the warhead is always among the first two.
static func who(tower: int, floor_number: int) -> String:
	if floor_number < 1 or floor_number % Arena.BOSS_EVERY == 0:
		return ""
	var n := floor_number - 1 - floor_number / Arena.BOSS_EVERY
	if n % 3 == nobody(tower, n / 3):
		return ""
	var nth := n / 3 * 2 # and how many carriers came before this carrier
	for k in range(n / 3 * 3, n):
		nth += int(k % 3 != nobody(tower, n / 3))
	return bag(tower, nth / 3)[nth % 3]

# Which of the three floors has no carrier.
static func nobody(tower: int, k: int) -> int:
	return Arena.Floors.shuffled([0, 1, 2], "%d nobody %d" % [tower, k])[0] if k else 0

# The same for a player who has never met a carrier: a single carrier on the first floors, on floor 2, and not the warhead, because the player
# has to know by then that a carrier's gear can be shot. The leading player decides which carrier comes, so friends needn't agree.
func brings(floor_number: int) -> String:
	if not gentle or floor_number > GENTLE:
		return who(arena.tower_seed, floor_number)
	return bag(arena.tower_seed, 0).filter(func(what: String) -> bool: return what != "bomb")[0] if floor_number == 2 else ""

# On a floor where zombies never stop coming, or alone with what climbed out of a grave, no player may run out of bullets for good: a carrier
# hung with bullets comes.
func helps() -> bool:
	if not arena.rest.fights() and (not arena.goal or arena.goal.done or arena.rush.mood != "stream") or arena.rush.clock < helped + AGAIN or worn.any(func(g: Gear) -> bool: return g.what == "ammo") \
			or loose.values().any(func(loot: Variant) -> bool: return is_instance_valid(loot) and loot is Belts):
		return false
	var left := 0.0
	var full := 0.0
	for g: Dictionary in arena.player.guns:
		if g.has("ammo") and g.has("reserve"):
			left += g.ammo + g.reserve
			full += g.stats.mag + g.stats.reserve
	return full > 0 and left < full * DRY

# The next three carriers, all different, and never the same kind twice in a row.
static func bag(tower: int, k: int) -> Array:
	var all: Array = Arena.Floors.shuffled(ALL.duplicate(), "%d carriers %d" % [tower, k])
	if k == 0 and all[2] == "bomb":
		all.reverse()
	elif k > 0 and all[0] == bag(tower, k - 1)[2]:
		all.append(all.pop_front())
	return all

static func look_of(what: String) -> int:
	return Bodies.LOOKS + ALL.find(what)

# A floor begins.
func begin() -> void:
	came = false
	gathered = false
	if arena.wave == 1:
		gentle = arena.hud.learnt("carrier") == 0
	comes_at = maxi(roundi(arena.to_spawn * randf_range(0.35, 0.6)), 1)
	comes_with = randi_range(1, 2) if not gentle else 2

# Whether the next zombie is the carrier: in the middle of a crowd, and never more than one carrier. The warhead comes near the head of the last tide but
# one. The warhead takes five seconds from the shot to the fire, so a player who sets the warhead off at once burns what is left of that tide. A player who lets the warhead
# lie there until the biggest tide of all has come gets everybody.
func due() -> bool:
	if asked != "":
		return true
	if arena.goal and helps():
		helped = arena.rush.clock
		asked = "ammo"
		return true
	var what := brings(arena.wave)
	if came or what == "":
		return false
	var rush: Variant = arena.get("rush") # `rush` says when a crowd comes, and the carrier isn't at the crowd's head
	if rush and rush.mood in ["tide", "bell"] and (rush.tide >= (comes_with if what != "bomb" else maxi(rush.tides - 1, 1)) or rush.mood == "bell"):
		if what == "bomb" and not gathered:
			var many := gather()
			rush.left_in += many
			rush.crowd += many
		return rush.left_in <= (3 if what != "bomb" else rush.crowd - HEAD) or randf() < 0.2 and what != "bomb"
	if rush and rush.mood != "":
		return arena.to_spawn <= 2 and not arena.goal
	if what == "bomb" and not gathered and arena.to_spawn <= comes_at + maxi(BEHIND - more(), 1):
		gather()
		comes_at = maxi(arena.to_spawn - BEHIND, 1)
		arena.waking = maxi(arena.waking, mini(arena.to_spawn, BEHIND + 4)) # all at once
	return arena.to_spawn <= comes_at and (what != "bomb" or gathered)

# The convict brings company, or the warhead wouldn't be worth a KABOOM. Returns how many more zombies there are now.
func gather() -> int:
	gathered = true
	arena.to_spawn += more()
	return more()

func more() -> int:
	return COMPANY[clampi(arena.wave - 1, 0, COMPANY.size() - 1)]

# The heap is alone on the floor, so the carrier has to be sent for.
func sent_for() -> void:
	if arena.goal or arena.to_spawn > 0 or not arena.rest.fights() or arena.rest.beast.t < 3 and arena.rest.beast.act == "rises" or not helps():
		return
	helped = arena.rush.clock
	asked = "ammo"
	arena.wake(1)

func sends() -> String:
	var what := asked if asked else brings(arena.wave)
	came = came or asked == ""
	asked = ""
	return what

# --- What lies about ---

# The gear is the carrier's no longer. Returns what the gear is now. told: another machine said so. Nothing for gear already there.
func lays(what: String, at: Transform3D, speed: Vector3, much := 0, id := 0, told := false) -> Node3D:
	if id == 0:
		id = randi()
	if loose.has(id) and is_instance_valid(loose[id]):
		return null
	var loot: Node3D
	at = Transform3D(at.basis.orthonormalized(), at.origin)
	match what:
		"bomb":
			Rodeo.Adrift.prepare() # who falls beside a rider
			loot = Warhead.new()
			loot.transform = at
			loot.linear_velocity = speed
			loot.angular_velocity = Vector3(randfn(0, 2), randfn(0, 1), randfn(0, 2))
			loot.touched = 0.0 if told else 4.0
			loot.split = much & 1 == 1
			loot.fuse = clampf((much >> 1) / 10.0, 0, Gear.FUSE)
		"axe":
			loot = Axe.Lying.new()
			loot.bites = clampi(much, 0, Axe.LASTS - 1)
			loot.transform = at
			loot.speed = speed
		"gold":
			loot = Gold.new()
			loot.position = at.origin
			loot.speed = speed
		"ammo", "heap":
			loot = Belts.new()
			loot.share = 1.0 if much == 0 else 0.5
			loot.swallowed = what == "heap"
			loot.position = at.origin
	loot.arena = arena
	loot.id = id
	loose[id] = loot
	arena.game.add_child(loot)
	if loot is Belts:
		loot.scatter(speed)
	elif loot is Warhead:
		arena.play("shackle_drops", at.origin)
	if not told:
		tell(["lies", what, id, at, speed, much])
	return loot

# A player has walked over the golden skull.
func gilt(skull: Node3D) -> void:
	double = Gold.LASTS
	skull.bursts()
	gone(skull)
	skull.queue_free()
	arena.hud.announce("DOUBLE MONEY\n%d seconds" % Gold.LASTS)

func gone(loot: Node3D) -> void:
	loose.erase(loot.id)

# What a warhead is like, as one number.
static func state(split: bool, fuse: float) -> int:
	return int(split) | ceili(maxf(fuse, 0) * 10) << 1

# A zombie died. The gear falls off the zombie, and the player who killed the zombie says where. A boss had more than one piece.
func died(e: Node3D) -> void:
	if e.boss:
		if is_instance_valid(prize) and prize.on == e:
			prize.tear_loose()
		if not arena.quiet:
			var at: Vector3 = e.position if arena.is_roof(e.position) and not e.giant else spot_near(arena.player.position)
			lays("heap", Transform3D(Basis(), Vector3(at.x, arena.floor_y(arena.wave) + (0.6 if not e.giant else 5.0), at.z)), Vector3.ZERO, 0, e.tag)
		return
	if not arena.quiet and arena.wave > 0 and not arena.next and not arena.collapse and e.kind in Arena.Enemy.COMMON and not e.giant and Time.get_ticks_msec() / 1000.0 - gilded > APART and randf() < luck and arena.is_roof(e.position):
		gilded = Time.get_ticks_msec() / 1000.0
		lays("gold", Transform3D(Basis(), e.position + Vector3.UP * 1.0), Vector3(randfn(0, 0.8), 3.0, randfn(0, 0.8)))
	if e.gear == null or arena.quiet:
		return
	arena.hud.learn.call("carrier")
	var gear: Gear = e.gear
	var swept: bool = arena.city.kaboom.sweeping() and e.wave == arena.city.kaboom.count
	match gear.what:
		"bomb":
			if gear.still_worn():
				var at := gear.at_rest()
				var speed: Vector3 = e.parts[0].linear_velocity if e.parts else e.velocity
				gear.takes_off()
				if not swept:
					lays("bomb", at, speed + Vector3.UP * 1.5, state(gear.split, gear.fuse), e.tag)
		"axe":
			if gear.still_worn():
				var at := gear.at_rest()
				gear.takes_off()
				lays("axe", at, e.away() * 1.5 + Vector3.UP * 4 + Vector3(randfn(0, 1), 0, randfn(0, 1)), 0, e.tag)
		"ammo":
			if not gear.cooks:
				falls_apart(e, swept)

# Whether the carrier was blown apart only shows a moment after the death.
func falls_apart(e: Node3D, swept: bool) -> void:
	for i in 3:
		await get_tree().physics_frame
	if not is_instance_valid(e) or e.gear == null or e.gear.cooks:
		return
	var at: Vector3 = e.middle() if not e.parts else e.parts[0].position
	if arena.ways.off_edge(at) or at.y < arena.floor_y(arena.wave) - 1 and not arena.rig: # the gear went down with the carrier
		e.gear.takes_off()
		return
	if e.burst or swept or e.gear.lit > 0.1:
		cook(e.tag, at, e)
		return
	var speed: Vector3 = e.parts[0].linear_velocity if e.parts else Vector3.ZERO
	e.gear.takes_off()
	lays("ammo", Transform3D(Basis(), at), speed, 0, e.tag)

# The soldier's belts go off, or what's left of the belts on the floor. on: the soldier still wearing the belts.
func cook(id: int, at: Vector3, on: Node3D, told := false) -> void:
	if cooking.has(id):
		return
	cooking[id] = true
	if not told:
		tell(["cooks", id, at])
	var c := Belts.Cookoff.new()
	c.arena = arena
	c.on = on
	c.position = at
	c.rng.seed = id
	if on and on.gear:
		on.gear.cooks = true
	var number := on.get_instance_id() if on else 0 # by number, because the soldier may be gone by then
	c.ends = func() -> void:
		cooking.erase(id)
		var soldier: Variant = instance_from_id(number)
		if is_instance_valid(soldier) and soldier.gear and not told: # the soldier died of the fire, and half of the belts is left
			var where: Vector3 = soldier.middle() if not soldier.parts else soldier.parts[0].position
			soldier.gear.takes_off()
			if soldier.health > 0:
				soldier.kick = Vector3(randfn(0, 3), 6, randfn(0, 3))
				soldier.doomed = true
				soldier.spared = 0
				soldier.hurt(maxi(soldier.health, 1) * 3)
				if soldier.health <= 0 and not soldier.burst and soldier.rising <= 0:
					soldier.blow_apart(0.9)
			arena.explode(where, 2.4, "airburst")
			if not arena.ways.off_edge(where):
				lays("ammo", Transform3D(Basis(), where), Vector3.UP * 2, 1, id)
	arena.game.add_child(c)

# The convict beat the warhead on the floor until the warhead cracked. Not the big KABOOM: just a filthy bang, and the player was too near.
func crack(at: Vector3, ours: bool) -> void:
	var p = arena.player
	if ours:
		arena.later.append([arena.get_instance_id(), "blast", [at, CRACK.reach, int(CRACK.enemies * arena.Enemy.toughness(maxi(arena.wave, 1))), false]])
	var off: Vector3 = (at - p.camera.global_position).normalized() * 1.3 # right before the player's eyes the blast would hide everything
	arena.only_here(func() -> void:
		arena.breaks.show_blast(at, 4.6, "dirty_blast")
		var hot = arena.burst(at + off, Color("ffb347"), 40, 0.42)
		hot.shine = 3.5
		hot.fastest = 15
		hot.damping = 9
		hot.gravity = 0
		hot.life = 0.42
		hot.shrinks = true)
	for i in 14: # the warhead's filth, soot and shell, piece after piece, because the rest was work enough for this frame
		arena.later.append([get_instance_id(), "filth_flies" if i < 5 else "shell_flies", [at + off * float(i < 5), i]])
	arena.play("shell_scraps", at)
	var away: Vector3 = p.position + Vector3.UP - at
	var far := away.length()
	p.rattle(2.0 * clampf(1.5 - far / 14, 0, 1))
	if far > CRACK.reach or arena.over or arena.ray(at + Vector3.UP * 0.3, p.position + Vector3.UP * 1.2, Arena.WORLD):
		return
	if p.dodged < p.DODGE.safe: # the blast goes over the player
		return
	var much := 1 - clampf((far - 1.2) / (CRACK.reach - 1.2), 0, 1)
	arena.faint = maxf(arena.faint, 0.6 * much)
	if p.safe <= p.HURT_DELAY: # a claw just before doesn't save you from this
		p.safe = 0.0
	var before: int = p.health
	p.hurt(int(lerpf(CRACK.least, CRACK.hurts, much)), at)
	if much > 0.35 and p.health > 0 and p.health < before and not p.suit:
		p.velocity += (away * Vector3(1, 0, 1)).normalized() * 7 * much + Vector3.UP * 2
		p.fall.knocked(away)

func filth_flies(at: Vector3, i: int) -> void:
	arena.only_here(func() -> void:
		if i < 3:
			var filth = arena.burst(at + Vector3.UP * 0.4, [Color("1c1815"), Color("3a3322"), Color("6a5a1c")][i], 34, [0.48, 0.34, 0.2][i])
			filth.direction = Vector3.UP
			filth.spread = 65
			filth.slowest = 2
			filth.fastest = [7, 10, 14][i]
			filth.damping = 4
			filth.gravity = [0.4, -2, -9][i]
			filth.life = [3.0, 1.6, 1.2][i]
			filth.shrinks = true
		for k in 2:
			arena.splat(at + Vector3(randfn(0, 1.2), -0.38, randfn(0, 1.2)), Vector3.UP, randf_range(1.6, 3.0), Arena.SOOT, 1))

func shell_flies(at: Vector3, i: int) -> void:
	var size := Vector3(randf_range(0.12, 0.34), randf_range(0.1, 0.3), 0.045)
	var look := Arena.matte(Color(["d39c10", "191612", "8d9296"][i % 3]))
	arena.gib_body(Arena.mesh_box(size, look), Transform3D(Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), at), AABB(-size / 2, size), Vector3(randfn(0, 6), randf_range(4, 11), randfn(0, 6)), look)

# Whether there's a KABOOM on the way already, or something that will be a KABOOM.
func busy(but: Node3D = null) -> bool:
	return arena.city.kaboom.since < arena.City.Kaboom.LEAVES or get_tree().get_nodes_in_group("warheads").any(func(w: Node3D) -> bool: return w != but and w.mood in ["up", "down"] and w.t >= 0 and not w.is_queued_for_deletion())

# The warhead went off, over there. Every machine has seen the warhead fly, so nobody has to be told.
func flash(way: Vector3) -> void:
	arena.untold(arena.kaboom.bind(way))

# An explosion, near whatever lies there.
func blasted(at: Vector3, reach: float, damage: int) -> void:
	for loot in loose.values():
		if is_instance_valid(loot) and loot is Warhead and damage >= Warhead.TOUGH and loot.position.distance_to(at) < reach:
			loot.shot()
		elif is_instance_valid(loot) and loot is Belts and damage >= 50 and loot.middle_of().distance_to(at) < reach:
			loot.burns()

# Loose things the gravity gun takes along.
func to_grab(at: Vector3, aimed: Vector3, reach: float) -> Array:
	return get_tree().get_nodes_in_group("warheads").filter(func(w: Node3D) -> bool: return w.mood in ["lies", "held"] and minf(w.position.distance_to(at), w.position.distance_to(aimed)) < reach)

# Your boot, or your hand. hard: over a parapet, if you're right in front of one.
func kick_bomb(w: Warhead, hard: bool) -> void:
	arena.hud.did("warhead")
	var way: Vector3 = -arena.player.basis.z
	var speed := way * (7.5 if hard else 5.2) + Vector3.UP * (2.6 if hard else 0.3)
	for far: float in [0.8, 1.6, 2.4] if hard else []:
		var at: Vector3 = w.position + way * far
		if not arena.is_roof(at) and not arena.shell:
			speed = way * 5.8 + Vector3.UP * 8.6
			w.collision_mask = 0 # the warhead clears the parapet by a hair, and nothing stops the warhead any more
			break
	w.shove(speed)
	arena.play("shell_boot" if hard else "shell_push")
	arena.play("shell_knock", w.position, 0.92, -2)
	arena.player.body.speed += Vector3(0, -0.4, -0.8 if hard else -0.4)

func _physics_process(delta: float) -> void:
	unpaid -= delta
	double = maxf(double - delta, 0)
	for g: Gear in worn.duplicate():
		if not is_instance_valid(g.e) or g.e.is_queued_for_deletion():
			worn.erase(g)
		else:
			g.ticks(delta)
	arena.only_here(func() -> void:
		for g in worn:
			g.show(delta))

# --- The floor under you is gone ---

# You've climbed on. A warhead you left behind goes off down there, and the rest goes with the floor.
func leave() -> void:
	if clear():
		get_tree().create_timer(Arena.SEAL_TIME * 0.75, false).timeout.connect(below)

# Nothing lies about any more. Returns whether there was a warhead.
func clear() -> bool:
	var left := false
	for loot in loose.values():
		if is_instance_valid(loot):
			left = left or loot is Warhead
			loot.queue_free()
	loose.clear()
	cooking.clear()
	skulls.clear()
	Arena.rid(prize)
	prize = null
	return left

# All of the floor under the player's floor at once. The blast lifts the player off the ground, and fire comes up on every side.
func below() -> void:
	var edges := []
	var ground: float = arena.floor_y(arena.wave)
	for at: Vector2i in arena.map:
		if arena.map[at] != " ":
			for way in Arena.Floors.WAYS:
				if arena.map.get(at + way, " ") == " ":
					edges.append(arena.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) * 2.6 + Vector3.UP * ground)
	edges.shuffle()
	if edges:
		Warhead.plume(arena, edges.slice(0, 14), Vector3.ZERO, 1.6)
	var p = arena.player
	if p.is_on_floor() and not p.suit:
		p.velocity.y = 4.2
	arena.play("floor_kick", p.position)
	for k in 26:
		var at: Vector3 = p.position + Vector3(randfn(0, 6), 0.05, randfn(0, 6))
		if arena.is_roof(at):
			arena.only_here(func() -> void:
				var dust = arena.burst(at, Color("6f675b"), 6, 0.2)
				dust.direction = Vector3.UP
				dust.spread = 20
				dust.fastest = 5
				dust.life = 0.9
				dust.shrinks = true)

# Somewhere open on the roof, near `near` but not on top of `near`.
func spot_near(near: Vector3, least := 3.6, most := 8.0) -> Vector3:
	var best := near
	var good := -INF
	for at: Vector2i in arena.map:
		if arena.map[at] != "." or Arena.Floors.kept_clear(at, arena.wave):
			continue
		var here: Vector3 = arena.cell_center(at.x, at.y) + Vector3.UP * arena.floor_y(arena.wave)
		var off := (here - near) * Vector3(1, 0, 1)
		var far := off.length()
		if far < least or far > most:
			continue
		var score: float = off.normalized().dot(-arena.player.basis.z) * 2 - absf(far - 5) * 0.4 + randf() * 0.5
		score -= 2.0 * float(not arena.ray(near + Vector3.UP * 1.4, here + Vector3.UP * 1.0, Arena.WORLD).is_empty())
		if score > good:
			good = score
			best = here
	return best

# --- A boss, and the weapon that sticks in the boss ---

# The leading player's machine says which weapon: a weapon nobody has.
func arm(boss: Node3D, id := "") -> void:
	if id == "":
		var have: Array = arena.player.guns.map(func(g: Dictionary) -> String: return g.id)
		if arena.coop:
			for m: Node3D in arena.coop.mates.values():
				have.append(m.held.get_slice(" ", 0))
		var pool: Array = Prize.wonders().filter(func(w: String) -> bool: return w not in have)
		pool = Arena.Floors.shuffled(pool, "%d prize %d" % [arena.tower_seed, arena.wave])
		if not pool:
			return
		id = Prize.SUITS[boss.kind] if Prize.SUITS[boss.kind] in pool and absi(hash("%d suits %d" % [arena.tower_seed, arena.wave])) % 2 else pool[0]
		tell(["armed", boss.tag, id])
	Arena.rid(prize)
	prize = Prize.new()
	prize.arena = arena
	prize.weapon = id
	prize.stick_in(boss)

# The gun the player gave up for the prize stands where the prize stood, and F swaps the guns back.
func stands(id: int, at: Transform3D, gun: Dictionary, told := false) -> void:
	Arena.rid(prize)
	prize = Prize.new()
	prize.arena = arena
	prize.weapon = gun.id
	prize.gun = gun
	prize.id = id
	arena.game.add_child(prize)
	prize.lies(at.origin, at.basis)
	if not told:
		tell(["stands", id, at, gun.id, gun.level, gun.get("fit", ""), gun.ammo, gun.reserve, gun.get("extras", {}).values()])

# --- Only one player can have the gear ---

# The player wants what lies there. The leading player's machine decides, or two players would have the gear.
func wants(loot: Node3D) -> void:
	if not arena.coop:
		loot.taken(true)
	elif arena.coop.leads():
		give(loot, arena.coop.net.me)
	else:
		tell(["wants", loot.id])

# The same for an axe still in the executioner's skull.
func wants_skull(tag: int) -> void:
	if arena.coop.leads():
		give_skull(tag, arena.coop.net.me)
	else:
		tell(["wants", tag])

func give_skull(tag: int, to: int) -> void:
	if skulls.has(tag):
		to = skulls[tag]
	skulls[tag] = to
	tell(["given", tag, to])
	pulls(tag, to)

func pulls(tag: int, who: int) -> void:
	var axe: Axe = arena.player.axe
	if axe and not axe.loose and is_instance_valid(axe.from) and axe.from.tag == tag:
		axe.decided(who == arena.coop.net.me)

func give(loot: Node3D, to: int) -> void:
	tell(["given", loot.id, to])
	loot.taken(to == arena.coop.net.me)

# --- For friends ---

func tell(v: Array) -> void:
	if arena.coop and not arena.quiet:
		arena.coop.net.tell("carry", v)

static func is_place(v: Variant) -> bool:
	return v is Transform3D and v.is_finite() and v.origin.length() < 1e4 and absf(v.basis.determinant()) > 0.01

func hear(from: int, v: Array) -> void:
	if not v or not v[0] is String:
		return
	var fits: Callable = arena.Coop.fits
	var rest := v.slice(1)
	match v[0]:
		"lies":
			if rest.size() == 5 and rest[0] in ["bomb", "axe", "ammo", "heap", "gold"] and rest[1] is int and is_place(rest[2]) and fits.call([rest[3], rest[4]], [TYPE_VECTOR3, TYPE_INT]) and loose.size() < 30:
				var e: Node3D = arena.coop.anyone(rest[1])
				if e and e.gear:
					e.gear.takes_off()
				var loot := lays(rest[0], rest[2], rest[3].limit_length(40), rest[4], rest[1], true)
				if loot is Warhead and e: # the convict may still be chained to the warhead
					loot.tow = e
		"goes":
			var warhead: Node3D = loose.get(rest[0]) if rest.size() == 3 and rest[0] is int else null
			if warhead is Warhead and is_place(rest[1]) and fits.call([rest[2]], [TYPE_VECTOR3]):
				warhead.goes = {at = rest[1], speed = rest[2].limit_length(60)}
				warhead.touched = 0.0
		"up", "over":
			var warhead: Node3D = loose.get(rest[0]) if rest.size() == 3 and rest[0] is int else null
			if warhead is Warhead and is_place(rest[1]) and fits.call([rest[2]], [TYPE_VECTOR3]):
				warhead.global_transform = rest[1]
				if v[0] == "over":
					warhead.linear_velocity = rest[2].limit_length(60)
					warhead.over_the_edge()
				elif (rest[2] * Vector3(1, 0, 1)).length() > 0.5:
					warhead.goes_up((rest[2] * Vector3(1, 0, 1)).normalized())
		"ridden": # a friend sits on the warhead, or got off again (rodeo.gd)
			var warhead: Variant = loose.get(rest[0]) if rest.size() == 3 and rest[0] is int and rest[1] is int and is_place(rest[2]) else null
			if is_instance_valid(warhead) and warhead is Warhead:
				if rest[1] == from:
					warhead.ridden_by(from)
				elif warhead.mood == "ridden":
					warhead.lies_again(rest[2].origin, Vector3.ZERO)
		"rode": # and has met the street
			if rest.size() == 3 and rest[0] is int and fits.call(rest.slice(1), [TYPE_VECTOR3, TYPE_VECTOR3]) and (rest[2] * Vector3(1, 0, 1)).length() > 0.5:
				for w: Warhead in get_tree().get_nodes_in_group("warheads"):
					if w.id == rest[0]:
						gone(w)
						w.queue_free()
				Rodeo.lands(arena, rest[1], (rest[2] * Vector3(1, 0, 1)).normalized())
		"gilt":
			var skull: Variant = loose.get(rest[0]) if fits.call(rest, [TYPE_INT]) else null
			if is_instance_valid(skull) and skull is Gold:
				gilt(skull)
		"cooks":
			if fits.call(rest, [TYPE_INT, TYPE_VECTOR3]):
				var e: Node3D = arena.coop.anyone(rest[0])
				cook(rest[0], rest[1], e if e and e.gear else null, true)
				if loose.get(rest[0]) is Belts:
					loose[rest[0]].share = 0.5
		"clang":
			var e: Node3D = arena.coop.anyone(rest[0]) if fits.call(rest, [TYPE_INT]) else null
			if e and e.gear:
				arena.only_here(e.gear.clang)
		"fuse":
			var e: Node3D = arena.coop.anyone(rest[0]) if fits.call(rest, [TYPE_INT]) else null
			if e and e.gear and e.gear.what == "bomb":
				e.gear.light_fuse()
		"crack":
			if fits.call(rest, [TYPE_VECTOR3]) or fits.call(rest, [TYPE_VECTOR3, TYPE_INT]):
				crack(rest[0], false)
				var warhead: Variant = loose.get(rest[1]) if rest.size() == 2 else null
				if is_instance_valid(warhead) and warhead is Warhead: # the convict cracked this warhead
					gone(warhead)
					warhead.queue_free()
		"armed":
			if fits.call(rest, [TYPE_INT, TYPE_STRING]) and rest[1] in Prize.wonders() and arena.coop.roll.has(rest[0]) and arena.coop.roll[rest[0]].boss:
				arm(arena.coop.roll[rest[0]], rest[1])
		"torn":
			if fits.call(rest, [TYPE_VECTOR3]) and is_instance_valid(prize):
				prize.flies_to(rest[0])
		"wants":
			var pickup: Node3D = found(rest[0]) if fits.call(rest, [TYPE_INT]) and arena.coop.leads() else null
			if pickup:
				give(pickup, from)
			elif fits.call(rest, [TYPE_INT]) and arena.coop.leads() and (skulls.has(rest[0]) or arena.coop.roll.has(rest[0])):
				give_skull(rest[0], from)
		"given":
			var pickup: Node3D = found(rest[0]) if fits.call(rest, [TYPE_INT, TYPE_INT]) else null
			if pickup:
				pickup.taken(rest[1] == arena.coop.net.me)
			elif fits.call(rest, [TYPE_INT, TYPE_INT]):
				pulls(rest[0], rest[1])
		"stands":
			if rest.size() == 8 and rest[0] is int and is_place(rest[1]) and fits.call(rest.slice(2), [TYPE_STRING, TYPE_INT, TYPE_STRING, TYPE_INT, TYPE_INT, TYPE_ARRAY]) and Arena.Guns.ALL.has(rest[2]) and (rest[4] == "" or Arena.Guns.FITS.has(rest[4])):
				var parts := {}
				for part: Variant in rest[7].slice(0, 8):
					if part is String and Arena.Guns.Extras.ALL.has(part) and Arena.Guns.Extras.ALL[part].gun == rest[2]:
						parts[Arena.Guns.Extras.ALL[part].place] = part
				var g: Dictionary = Arena.Guns.make(rest[2], clampi(rest[3], 0, 2), rest[4], parts)
				g.ammo = clampi(rest[5], 0, g.stats.mag)
				g.reserve = clampi(rest[6], 0, g.stats.reserve * 2)
				stands(rest[0], rest[1], g, true)

func found(id: int) -> Node3D:
	if is_instance_valid(prize) and prize.id == id and prize.on == null:
		return prize
	var loot: Variant = loose.get(id)
	return loot if is_instance_valid(loot) and loot is Axe.Lying else null

# For a friend who comes in later.
func list() -> Array:
	var all := []
	for id: int in loose:
		var loot: Variant = loose[id]
		if is_instance_valid(loot):
			all.append(["gold", id, loot.global_transform, Vector3.ZERO, 0] if loot is Gold else ["bomb" if loot is Warhead else "axe" if loot is Axe.Lying else "heap" if loot.swallowed else "ammo", id, loot.global_transform if not loot is Belts else Transform3D(Basis(), loot.middle_of()), Vector3.ZERO, loot.bites if loot is Axe.Lying else state(loot.split, loot.fuse) if loot is Warhead else int(loot.share < 1)])
	if is_instance_valid(prize):
		var g: Dictionary = prize.gun
		all.append(["prize", prize.id, prize.global_transform, prize.global_position, prize.weapon] if not g else ["stands", prize.id, prize.global_transform, Vector3.ZERO, [g.id, g.level, g.get("fit", ""), g.ammo, g.reserve, g.get("extras", {}).values()]])
	return all

func again(d: Variant) -> void:
	if not d is Array or d.size() != 5 or not d[1] is int or not is_place(d[2]) or not d[3] is Vector3:
		return
	if d[0] == "prize" and d[4] is String and d[4] in Prize.wonders():
		if is_instance_valid(arena.boss) and arena.boss.health > 0 and arena.boss.chief.phase < 2:
			arm(arena.boss, d[4])
		else:
			prize = Prize.new()
			prize.arena = arena
			prize.weapon = d[4]
			prize.id = d[1]
			arena.game.add_child(prize)
			prize.lies(d[2].origin)
	elif d[0] == "stands" and d[4] is Array:
		hear(0, ["stands", d[1], d[2]] + d[4])
	elif d[4] is int and d[0] in ["bomb", "axe", "ammo", "heap", "gold"]:
		lays(d[0], d[2], Vector3.ZERO, d[4], d[1], true)

# --- Your boots ---

# V, with a warhead right in front of the player: true if the player kicked the warhead.
func boots() -> bool:
	var p = arena.player
	for w: Warhead in get_tree().get_nodes_in_group("warheads"):
		var off: Vector3 = (w.position - p.position) * Vector3(1, 0, 1)
		if w.mood == "lies" and off.length() < 1.9 and absf(w.position.y - p.position.y) < 1.2 and off.normalized().dot(-p.basis.z) > 0.6:
			if p.limbs.booted < 0.5:
				return true
			p.limbs.booted = 0.0
			p.stamina -= p.blows.MELEE.cost
			p.body.speed += Vector3(0, -0.3, 0.4)
			arena.get_tree().create_timer(0.1, false).timeout.connect(meets_boot.bind(w.id))
			return true
	return false

func meets_boot(id: int) -> void:
	var w: Variant = loose.get(id)
	if is_instance_valid(w) and w.mood == "lies":
		kick_bomb(w, true)

# The player walks into a warhead, and the warhead rolls out of the way.
func wade(speed: Vector3) -> void:
	for w: Warhead in get_tree().get_nodes_in_group("warheads"):
		var off: Vector3 = w.position - arena.player.position
		if w.mood == "lies" and absf(off.x) < 0.75 and absf(off.z) < 0.75 and off.y < 0.9 and off.y > -0.4 and off.dot(speed) > 0 and w.linear_velocity.length() < speed.length() * 0.7:
			w.shove(speed * 0.75 + Vector3.UP * 0.2)
			arena.play("shell_knock", w.position, 1.1, -7)

# One of each, to be drawn once while the game loads.
static func samples() -> Array[Node3D]:
	var all: Array[Node3D] = [Warhead.model(), Axe.model(), Axe.model(3), Rodeo.headgear()]
	for made: Dictionary in [Belts.harness(), Belts.crate()]:
		var m := Arena.shown(made.mesh, Arena.coat)
		all.append(m)
	for name: String in Belts.trimmings():
		all.append(Belts.trimming(name))
	for name: String in ["belt", "mag", "skull", "bone"]:
		var m := MeshInstance3D.new()
		m.mesh = Belts.thing(name)
		all.append(m)
	all.append(Arena.shown(Gold.skull(), Gold.Armory.spotless()))
	all.append(Warhead.cracks())
	all.append(Bodies.prop("chains", Gear.chains()))
	all.append(Bodies.prop("hoops", Gear.hoops()))
	for part: String in Bodies.PARTS:
		for guise in Bodies.GUISES:
			var m := Arena.shown(Bodies.model("walker", Bodies.LOOKS + Bodies.GUISES.find(guise), part).mesh, Arena.flesh)
			all.append(m)
	return all
