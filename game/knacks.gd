extends RefCounted
# What the upgrades, sodas and twists do that only the dead tree brings (nails.gd). The names of the upgrades are in perks.gd.

const Arena := preload("res://game/arena.gd")
const Nails := preload("res://game/nails.gd")
const HUSH := {after = 2.0, times = 3.0} # MOMENT OF SILENCE: seconds without a step, and how much harder the next shot is
const SLAM := {from = 8.3, reach = 3.6, hurts = 40, power = 9.0} # HARD LANDING. from: m/s, more than a jump on level ground and less than a jump off a crate
const MISSILE := {reach = 3.4, hurts = 110}
const PENALTY := {fast = 22.0, sees = 16.0, hurts = 70, power = 9.0, flies = 1.2}
const TRIPS := 4.0 # metres
const STUBBORN := {after = 4.0, each = 0.35, upto = 50} # seconds without a blow, seconds for each point of health
const GAS := {waits = 0.95, reach = 3.2, hurts = 90, you = 15, near = 2.7} # BAD GAS
const COLD := Color("a8f0ff")
const FOUL := Color("9ab83a")

var me: CharacterBody3D
var arena: Node3D
var still := 0.0 # seconds the player has stood
var loud := 1.0 # how much harder the last shot was
var refunded := false # one round for each shot, however many pellets hit
var flung: Array[Array] = [] # crawlers in the air: [who, seconds]
var kicked: Array[Array] = [] # and loose limbs: [body, seconds]
var bloats: Array[Array] = [] # the dead who will burst: [who, seconds, where, whether this player killed the enemy]
var calm := 0.0 # seconds since the last blow
var knitting := 0.0
var again := 0.0 # until an enemy trips or freezes once more
var encored := false

func _init(player: CharacterBody3D) -> void:
	me = player

func step(delta: float) -> void:
	arena = me.arena
	again -= delta
	calm += delta
	var before := still
	still = still + delta if Vector2(me.velocity.x, me.velocity.z).length() < 0.4 and me.is_on_floor() and not me.hands_full() else 0.0
	if "silence" in me.perks and before < HUSH.after and still >= HUSH.after:
		arena.play("held_air")
	if Nails.has("stubborn") and "skull" in me.perks and calm > STUBBORN.after and me.health < STUBBORN.upto:
		knitting += delta
		if knitting > STUBBORN.each:
			knitting = 0.0
			me.mend(1)
	if Nails.has("sleight") and "hands" in me.perks:
		reloads_alone(delta)
	watches(delta)

# --- Shots ---

func hushed() -> bool:
	return "silence" in me.perks and still >= HUSH.after

# How far the breath is held, 0 to 1, for the crosshair.
func breath() -> float:
	return clampf(still / HUSH.after, 0, 1) if "silence" in me.perks else 0.0

func fires() -> void:
	loud = HUSH.times if hushed() else 1.0
	if loud > 1:
		me.rattle(0.6)
		me.arena.play("still_blast")
	still = 0.0
	refunded = false

func harder() -> float:
	return loud * (2.0 if me.arena.twist() == "glass" else 1.0)

func hits(hit: Dictionary, was_alive: bool) -> void:
	var e = hit.collider
	var g: Dictionary = me.weapon()
	if refunded or not g.stats.mag:
		return
	if "rites" in me.perks and was_alive and e.health <= 0 and g.ammo == 0:
		refunded = true
		loads()
	elif "pick" in me.perks and hit.head and e.cold > 0.3:
		refunded = true
		g.ammo = mini(g.ammo + 1, g.stats.mag)

# The rounds jump into the gun, out of the player's reserve.
func loads() -> void:
	var g: Dictionary = me.weapon()
	var many: int = mini(g.stats.mag - g.ammo, g.reserve)
	if many <= 0 or g.has("away"):
		return
	g.ammo += many
	g.reserve -= many
	me.reloading = 0
	me.arena.play("rounds_in")

func reloads_alone(delta: float) -> void:
	for i in me.guns.size():
		var g: Dictionary = me.guns[i]
		g.put = g.get("put", 0.0) + delta if i != me.slot else 0.0
		if g.put > g.stats.reload * 1.3 and g.ammo < g.stats.mag and g.reserve > 0 and not g.has("away"):
			var many: int = mini(g.stats.mag - g.ammo, g.reserve)
			g.ammo += many
			g.reserve -= many
			arena.play("rounds_in", null, 1.15, -3)

# --- The player's body ---

# The player comes down that fast, in m/s.
func lands(fast: float) -> void:
	if "slam" not in me.perks or fast < SLAM.from:
		return
	arena.play_for_all("heel_wave", me.position)
	me.rattle(1.0)
	for k in 14: # a ring of dust that runs outwards
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 14)
		var dust = arena.burst(me.position + way * 0.7 + Vector3.UP * 0.08, Color("7a7264"), 5, 0.09)
		dust.direction = way + Vector3.UP * 0.25
		dust.spread = 14
		dust.slowest = 3
		dust.fastest = 8
		dust.life = 0.6
		dust.shrinks = true
	for e in arena.near(me.position, SLAM.reach):
		if e.rising <= 0 and not e.thrown and not e.boss and absf(e.position.y - me.position.y) < 1.2:
			e.hurt(int(SLAM.hurts * sqrt(e.toughness(maxi(arena.wave, 1)))))
			e.launch(e.position - me.position, SLAM.power)

# The player dodges: ice where the player pushed off, and where the player's foot comes down.
func slides() -> void:
	if "ice" not in me.perks:
		return
	var from := me.position
	me.smith.glaze(from, 7.0)
	me.soon(0.25, func() -> void:
		if me.is_on_floor():
			me.smith.glaze(from.lerp(me.position, 0.55), 7.0)
			me.smith.glaze(me.position, 7.0))

# A blow has come from there.
func struck(from: Vector3) -> void:
	calm = 0.0
	if "shoulder" not in me.perks or again > 0:
		return
	var near: Array = me.arena.near(from, 2.6)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.distance_squared_to(from) < b.position.distance_squared_to(from))
	if near:
		again = 1.5
		near[0].chill(1.0, 0, 120)
		me.arena.burst(near[0].middle(), COLD, 40, 0.08)
		me.arena.play("freeze", near[0].position, 1.1)

# This player has killed an enemy.
func killed() -> void:
	if Nails.has("breather") and "feet" in me.perks:
		me.stamina = minf(me.stamina + 0.35, 1.0)
		me.winded = false

# DEAD MAN'S GRIP works a second time, because no soda is lost the first time.
func keeps_sodas() -> bool:
	if encored or not Nails.has("encore") or "grip" not in me.perks:
		return false
	encored = true
	return true

# --- What flies, trips and bursts ---

# How the player's boot sends a loose limb off: straight at an enemy, if there is one ahead.
func shoots(from: Vector3) -> Vector3:
	var ahead: Vector3 = -me.basis.z
	var best: Vector3 = ahead * PENALTY.fast + Vector3.UP * 2.0
	var least := INF
	for e in me.arena.near(from, PENALTY.sees):
		var to: Vector3 = e.middle() - from
		if e.rising <= 0 and to.length() < least and (to * Vector3(1, 0, 1)).normalized().dot(ahead) > 0.8:
			least = to.length()
			best = to / (least / PENALTY.fast) + Vector3.UP * 4.9 * least / PENALTY.fast # makes up for falling
	return best

func trips(e: Node3D) -> void:
	if again > 0:
		return
	var near: Array = e.arena.near(e.position, TRIPS).filter(func(o: Node3D) -> bool: return o != e and o.rising <= 0 and not o.boss and not o.crawling and not o.thrown and o.health > 0)
	if near:
		var o: Node3D = near.pick_random()
		again = 0.35
		o.launch(o.position - e.position, 6)
		e.arena.play("collision", o.position, 1.1)

# Dead, and full of gas: the body hisses, swells green and bursts. Every player's machine shows that, and only the machine of the player who killed the enemy hurts enemies.
func swells(e: Node3D, mine: bool) -> void:
	bloats.append([e, GAS.waits + randf() * 0.2, e.position, mine])
	e.arena.play("gas_swells", e.position)

func watches(delta: float) -> void:
	for f in flung.duplicate():
		f[1] += delta
		if not is_instance_valid(f[0]) or f[0].health <= 0 or f[0].position.y < f[0].ground - 2 or f[1] > 4:
			flung.erase(f)
		elif f[1] > 0.3 and (f[0].position.y < f[0].ground + 0.4 or arena.near(f[0].position, 1.3).size() > 1):
			flung.erase(f)
			f[0].hurt(f[0].health)
			arena.blast(f[0].position + Vector3.UP * 0.4, MISSILE.reach, int(MISSILE.hurts * sqrt(arena.Enemy.toughness(maxi(arena.wave, 1)))))
	for k in kicked.duplicate():
		k[1] += delta
		if not is_instance_valid(k[0]) or k[1] > PENALTY.flies:
			kicked.erase(k)
			continue
		for e in arena.near(k[0].position + Vector3.DOWN * 0.9, 1.25):
			if e.rising <= 0:
				kicked.erase(k)
				e.hurt(int(PENALTY.hurts * sqrt(e.toughness(maxi(arena.wave, 1)))))
				e.launch(k[0].linear_velocity, PENALTY.power)
				arena.play_for_all("boot_ball", e.position)
				arena.hud.hit_marker(false)
				break
	for b in bloats.duplicate():
		b[1] -= delta
		if is_instance_valid(b[0]):
			b[2] = b[0].middle()
		if randf() < delta * 22:
			arena.untold(fumes.bind(b[2], 3))
		if b[1] <= 0:
			bloats.erase(b)
			bursts(b[2], b[3])

func fumes(at: Vector3, many: int) -> void:
	var puff = arena.burst(at, FOUL, many, 0.1)
	puff.direction = Vector3.UP
	puff.spread = 70
	puff.slowest = 0.4
	puff.fastest = 1.6
	puff.gravity = -0.4
	puff.life = 0.8
	puff.shine = 0.4
	puff.shrinks = true

func bursts(at: Vector3, mine: bool) -> void:
	arena.untold(fumes.bind(at, 40))
	arena.play("gas_skin", at) # the usual meat blast also tells friends how much wall breaks
	if mine:
		arena.blast(at, GAS.reach, int(GAS.hurts * sqrt(arena.Enemy.toughness(maxi(arena.wave, 1)))), true, "meat")
	if me.position.distance_to(at + Vector3.DOWN * 0.8) < GAS.near:
		me.hurt(GAS.you, at)
