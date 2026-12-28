extends RefCounted
# A zombie at the edge the player hangs from (edge.gd). Some zombies climb onto the stone, stand over the player and lift a boot, and the player sees the boot coming: shoot
# the zombie, hit the zombie's shins (V), move the hand (A, D), or take the zombie by that ankle (F) and pull the zombie past the player into the street. While the zombie stands on
# both feet the zombie is too heavy for that. On one leg, or off balance, any pull brings the zombie down, over the player's head. Other zombies lie over the stone and
# claw down at the player's face, also zombies without legs, and spitters let acid run down on the player. The brute comes over the stone with head and fists,
# and if the brute's fist misses the player, the brute hangs there for a moment and can be dragged over. No zombie hurts the player from where the player can't see the zombie.
# One in four of the zombies that go past the player alive get hold of the player's leg, and climb up the leg.
# enemy.gd calls `step` instead of the zombie's own step, through `clutch`, like throat.gd. The whole zombie turns around the hips here (`place`), and since
# the turn is part of the zombie's pose, friends see the turn.

const Arena := preload("res://game/arena.gd")
const Ragdoll := preload("res://game/ragdoll.gd")
const FLAT := Vector3(1, 0, 1)
const STANDS := ["walker", "runner", "host"]
const LEANS := ["spitter", "summoner", "necromancer"] # and spitters, summoners and necromancers only lie over the stone
const MOST := {stands = 2, leans = 2}
const HIP := 0.7 # how high the zombie's hips are over the feet, times the zombie's size
const HOP := 0.72 # seconds to climb onto the stone
const LIFTS := 0.74 # seconds the zombie's boot is in the air before the boot comes down
const DOWN := 0.09
const GRINDS := 0.42 # and how long the boot stays on the player's hand
const RESTS := [0.9, 1.7]
const ROCKS := 1.0 # seconds the zombie leans back after a hit from the player, with both feet still in place
const LOOSE := 0.5 # how far off balance (wobble) the zombie has to be for the player to bring the zombie down off both feet
const FIST := {heaves = 0.8, lifts = 0.9, down = 0.1, hangs = 1.5, hurts = 24, wide = 0.42} # the brute's: seconds until the brute is over the stone, the fist is in the air and comes down, and the brute hangs over the edge if the fist hit nothing
const BESIDE := 0.98 # metres from the player's face that the brute then hangs, and goes past
const ACID := {brews = 0.95, sure = 0.5, runs = 0.8, wide = 0.28, hurts = 4} # a spitter's: seconds until the acid runs, share of that time after which the acid's place is fixed, and seconds the acid runs
const DRAWS := 0.55 # seconds the zombie draws back the claws
const CLAWS := [0.9, 2.0] # seconds between two strikes of the claws
const PULL := {hand = 0.12, sits = 0.34, back = 0.47, over = 0.92} # seconds: the player's hand is on the zombie's ankle, the zombie sits down hard, the player's hand is on the stone again, the zombie is below the player
const GRABS := 0.25 # how many of the zombies that fall past the player alive get hold of the player
const GRABS_BACK := 0.4 # and of the zombies the player had by the arm
const CLIMBS := 1.7 # seconds for each heave up your leg
const BITES := 1.1
const HURTS := {stamp = 10, claw = 0.6, bite = 0.6}

var edge: RefCounted
var me: CharacterBody3D
var arena: Node3D
var e: CharacterBody3D
var mood := "goes" # goes, hops, looms, lifts, stamps, grinds, tugged, leans, draws, brews, runs, heaves, hulks, raises, pounds, hangs, pulled, falls, clings, back
var t := 0.0
var clock := randf() * 9
var x := 0.0 # where along the edge
var stands := false # on the stone, not bent over the stone
var next := 0.0
var wobble := 0.0 # at 1 the zombie goes over
var foot := 0 # the foot the zombie stamps with: 0 left
var claw := 0 # and the arm the zombie strikes with
var aims := 0.0 # where the zombie's boot comes down
var pivot := Vector3.ZERO # the zombie's hips
var tilt := 0.0
var from := Vector3.ZERO
var from_tilt := 0.0
var was := 0 # health
var skull := 0
var yaw := 0.0
var hangs_on := false # the zombie will get the player's leg
var rung := 0.0 # how far up the leg the zombie is: 0 the player's boot, 1 the knee, 2 the belt
var knocks := 0
var lost_grip := 0.0
var rocks := 0.0 # seconds the zombie still leans back
var heavy := false # a brute
var hip := HIP
var legless := false # already, when the zombie came
var lies := false # over the stone
var was_hit := false # the spitter's acid got the player

static func can(who: Node3D, at: RefCounted) -> bool:
	return (who.kind in STANDS or who.kind in LEANS or who.kind == "brute") and who.lives_here() and who.health > 0 and not who.clutch and who.parts.is_empty() and who.rising <= 0 and who.below <= 0 and not who.clinging and not who.upset and who.slipping.is_empty() and who.arena.lean.far < who.arena.lean.holds(who) and not who.stake and who.dying <= 0 and who.toppling <= 0 and who.getting_up <= 0 \
		and who.frozen <= 0 and who.reeling <= 0 and who.pinned <= 0 and who.held <= 0 and who.casting < 0 and who.pieces.size() >= who.own and not (who.armless(3) and (who.armless(5) or not who.crawling)) and (who.crawling or not who.is_lost(2)) and absf(who.position.y - at.foot.y) < 0.7 \
		and (who.gear == null or who.gear.what != "bomb" and who.gear.act < 0 and not who.gear.pulled) \
		and (who.kind != "brute" or who.teeter <= 0 and (who.rage <= 0 or who.rage > who.TANTRUM))

# A free place for the zombie: {x, stands}, or nothing.
static func spot_for(who: Node3D, at: RefCounted) -> Dictionary:
	var up := 0
	for w in at.above:
		up += int(w.stands)
	if who.kind == "brute": # there's only room for one brute, and the brute doesn't care which other zombies are there
		var here: float = at.s + 0.16
		var free: bool = not at.above.any(func(w: RefCounted) -> bool: return w.heavy) and at.stands(at.cell_at(here), at.floor_no) and at.has_room(here)
		return {x = here, stands = false} if free and ((who.position - at.inside(here)) * FLAT).length() < 2.2 else {}
	if at.above.any(func(w: RefCounted) -> bool: return w.heavy):
		return {}
	var all: Array = [] # [where, on the stone]
	if up < MOST.stands and who.kind in STANDS and not who.crawling:
		all += [[at.s + 0.3, true], [at.s - 0.34, true]]
	if at.above.size() - up < MOST.leans:
		all += [[at.s - 0.55, false], [at.s + 0.85, false], [at.s - 0.95, false]]
		if at.above.is_empty() and (who.get_instance_id() % 4 == 0 or not who.kind in STANDS): # right over the player's hand. Otherwise that place is kept for a boot
			all.append([at.s + 0.24, false])
	var best := {}
	var least := 1.6
	for perch: Array in all:
		if at.above.any(func(w: RefCounted) -> bool: return absf(w.x - perch[0]) < (0.5 if w.stands or perch[1] else 0.62)):
			continue
		var far: float = ((who.position - at.inside(perch[0])) * FLAT).length()
		if perch[1]:
			far *= 0.55
		if far < least and at.stands(at.cell_at(perch[0]), at.floor_no) and at.has_room(perch[0]):
			best = {x = perch[0], stands = perch[1]}
			least = far * 0.9 # the first places are better
	return best

func _init(on: RefCounted, who: CharacterBody3D, where: float, up: bool) -> void:
	edge = on
	me = on.me
	arena = on.arena
	e = who
	x = where
	stands = up
	e.clutch = self
	e.strike = 9.0
	e.rotation = Vector3(0, e.rotation.y, 0)
	e.trip = 0
	was = e.health
	heavy = e.kind == "brute"
	hip = HIP * e.size
	legless = e.crawling
	if heavy:
		e.wild = 0.0
		e.guard = -9.0
	skull = e.pieces[1].get("left", 0)
	pivot = e.position + Vector3.UP * (hip if not legless else 0.16 * e.size)
	yaw = atan2(-edge.off.x, -edge.off.z)
	next = randf_range(0.5, 0.9)

func still() -> bool:
	return is_instance_valid(e) and e.clutch == self and e.health > 0 and e.parts.is_empty()

# On the stone, or lying over the stone, and near the player's hand: the player can't get up past the zombie.
func in_the_way() -> bool:
	return mood not in ["goes", "back", "falls", "clings"] and absf(x - edge.s) < (0.75 if stands else 0.6 if not heavy else 1.1)

func treads_on() -> bool:
	return mood == "grinds" and absf(x - edge.s) < 0.6

# Near enough for your hand.
func is_near() -> bool:
	return is_instance_valid(e) and absf(x - edge.s) < (0.72 if stands else 0.98 if not heavy else 1.45) and mood not in ["goes", "hops", "back", "falls", "clings", "pulled", "tugged", "heaves"] and e.frozen <= 0 and not (stands and e.is_lost(7) and e.is_lost(9))

# And the zombie would come: the zombie has only one foot on the stone, or sways, or lies over the stone anyway.
func can_be_pulled() -> bool:
	if not is_near():
		return false
	return mood == "hangs" if heavy else not stands or mood in ["lifts", "stamps", "grinds"] or wobble > LOOSE

# What the tag says about that.
func offer() -> String:
	return "[F] Take that ankle" if stands else "[F] Drag the enemy over" if heavy else "[F] Pull the enemy over by the arm"

# What's coming down on your hand, or on you.
func warns() -> String:
	return "acid" if mood in ["brews", "runs"] else "boot" if mood in ["raises", "lifts"] or mood in ["looms", "hulks"] and absf(x - edge.s) < 0.6 else ""

# Acid, spat at the zombie by a spitter that a friend holds by the throat (orb.gd). True: the acid hit the zombie.
func catches(_damage: int, _at: Vector3) -> bool:
	struck(0.5)
	return true

# Fire, from a grate under the zombie (vents.gd).
func smarts() -> void:
	e.hurt(int(30 * e.toughness(arena.wave)))
	if still():
		struck(0.4)

# From here on enemy.gd moves the zombie again. falls: always false, throat.gd needs the argument.
func let_go(_falls := true) -> void:
	if not is_instance_valid(e) or e.clutch != self:
		return
	e.clutch = null
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.transform = Transform3D(Basis.from_euler(Vector3(tilt, 0, 0)), Vector3(0, HIP, 0) - Basis.from_euler(Vector3(tilt, 0, 0)) * Vector3(0, HIP, 0)) * pelvis.transform
	e.body.transform = Transform3D(Basis.from_scale(Vector3.ONE * e.size), Vector3.ZERO)
	if e.crawling and e.health > 0:
		e.set_hull()
		if mood in ["goes", "back"] or tilt < -1.2:
			pelvis.position.y = 0.16
	e.spots.fill(Vector3.INF)
	e.think = 0
	e.attack = maxf(e.attack, 0.8)
	if e.health <= 0 and mood not in ["goes", "back"]:
		edge.quiet = maxf(edge.quiet, edge.RESTS)
	if e.health <= 0 and mood not in ["goes", "back"] and e.kick == Vector3.ZERO:
		e.kick = edge.off * 0.6 if mood == "clings" else edge.off * randf_range(1.8, 2.8) + Vector3.UP * 0.5 if stands else edge.off * randf_range(4.2, 5.2) + Vector3.UP * 1.8 # over your head, and past you

# The player is gone from under the zombie.
func leaves() -> void:
	if not still():
		return
	if edge.taken == self:
		edge.taken = null
	if mood == "falls" and not arena.over: # that needs nobody
		return
	if mood == "pulled" and (pivot - edge.foot).dot(edge.off) < 0: # the zombie isn't over the stone yet
		turn_to("back")
	elif mood in ["falls", "pulled", "clings", "hangs"]:
		drops()
	elif mood == "goes" or not stands and edge.high < 0.6:
		settle()
	else:
		turn_to("back")

func settle() -> void:
	var at: Vector3 = edge.inside(x) - edge.off * 0.35
	e.position = Vector3(at.x, edge.foot.y + 0.02, at.z) if mood != "goes" else e.position
	tilt = 0.0 if not e.crawling else -1.3
	let_go()

func turn_to(what: String) -> void:
	mood = what
	t = 0.0
	from = pivot
	from_tilt = tilt

# --- Sixty times a second ---

func step(delta: float) -> void:
	t += delta
	clock += delta
	e.velocity = Vector3.ZERO
	e.flinch = move_toward(e.flinch, 0, 0.07)
	e.jolt = e.jolt.lerp(Vector3.ZERO, 0.1)
	e.tighten(delta)
	if e.frozen > 0 and mood in ["falls", "pulled"]: # stiff, and on the way down
		drops(Vector3.DOWN * 4.0 + edge.off * 1.5)
		return
	if e.frozen > 0:
		e.frozen -= delta
		if e.frozen <= 0:
			e.tint()
		return
	if edge.arena.over or edge.how in ["", "falls"] and mood not in ["back", "falls"]:
		leaves()
		return
	notices()
	if arena.lean.far > arena.lean.holds(e): # the floor leans, and the zombie can't stand there any more
		struck(2.0)
	wobble = maxf(wobble - delta * 0.35, 0)
	rocks = maxf(rocks - delta, 0)
	call(mood, delta)

# The zombie has been hit.
func notices() -> void:
	var lost: int = was - e.health
	was = e.health
	var face: bool = e.pieces[1].get("left", 0) < skull
	skull = e.pieces[1].get("left", 0)
	if mood in ["goes", "back", "falls", "pulled"]:
		return
	if mood == "clings":
		if e.armless(3) and e.armless(5):
			drops()
		return
	if not legless and (e.is_lost(2) or e.is_lost(4) or e.is_lost(7) or e.is_lost(9)) or e.armless(3) and e.armless(5) or e.reeling > 0 or e.pinned > 0:
		struck(2.0)
	elif lost > 0:
		struck((0.14 if not heavy else 0.03) + 1.5 * lost / e.max_health + 0.5 * float(face) * (1.0 if not heavy else 0.4))

# much: 1 throws the zombie off for sure. On one leg half of that is enough, and a weaker hit at least buys the player a second.
func struck(much: float) -> void:
	if mood in ["falls", "pulled", "clings", "back", "goes"]:
		return
	wobble += much * (2.2 if mood in ["lifts", "stamps", "hangs"] else 1.0)
	e.flinch = 1.0
	e.trunk.speed += Vector3(4, randf_range(-3, 3), 0)
	rocks = ROCKS
	next = maxf(next, randf_range(1.0, 1.5) * (1.0 if not heavy else 0.4))
	if wobble >= 1:
		goes_over()
	elif mood in ["lifts", "draws", "brews"] or mood == "raises" and much > 0.12:
		turn_to("looms" if stands else "leans" if not heavy else "hulks")
	arena.play("rim_stagger", pivot, 1.07 if not heavy else 0.74)

# The player's boots in the zombie's face. An enemy that isn't up on the stone yet would go right through the stone, so the enemy lands face up on the roof.
func booted() -> void:
	if mood in ["goes", "hops", "back"]:
		let_go()
		if e.health > 0:
			e.launch(-edge.off, 9)
		return
	goes_over()
	hangs_on = false

# Head first over the player's head, and the zombie takes hold of any zombie that stands beside.
func goes_over() -> void:
	hangs_on = will_grab(GRABS)
	stands = true
	turn_to("falls")
	arena.play("brute_over" if heavy else "past_ear", pivot, e.throat, 0, e)
	edge.quiet = maxf(edge.quiet, edge.RESTS)
	for w: RefCounted in edge.above.duplicate():
		if w != self and w.stands and absf(w.x - x) < 0.95 and w.mood not in ["goes", "hops"]:
			w.struck(randf_range(0.55, 1.15))

func will_grab(often: float) -> bool:
	return randf() < often and not heavy and edge.below.size() < 2 and not (e.armless(3) or e.armless(5))

# The zombie's hips are there, and the whole zombie is turned around the hips.
func place(at: Vector3, turned: float) -> void:
	pivot = at
	tilt = turned
	e.rotation.y = lerp_angle(e.rotation.y, yaw, 0.25)
	var turn := Basis.from_euler(Vector3(tilt, 0, 0))
	e.body.transform = Transform3D(turn.scaled_local(Vector3.ONE * e.size), Vector3(0, hip, 0) - turn * Vector3(0, hip, 0))
	e.position = at - Vector3.UP * hip
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pelvis.position = pelvis.position.lerp(Vector3(0, HIP - 0.02, 0), 0.4)
	e.turn(e.HIPS, 0, 0, 0, 0.3)

# A foot or a hand, there in the world.
func puts(i: int, at: Vector3, bend: Vector3, quick := 0.45) -> void:
	e.reach(i, e.body.global_transform.affine_inverse() * at, bend, quick)

func on_top(at: float, back: float) -> Vector3:
	return edge.top(at) - edge.off * back

# --- What the zombie does ---

# The last steps to the zombie's place.
func goes(delta: float) -> void:
	var to: Vector3 = (edge.inside(x) + edge.off * 0.02 - e.position) * FLAT
	var far := to.length()
	if far < 0.16 or t > 1.6:
		if legless: # the zombie lies there already: from here on the whole zombie is turned, and not the hips
			var pelvis: Node3D = e.pieces[e.HIPS].node
			tilt = -1.3
			pelvis.quaternion = Quaternion.IDENTITY
			pelvis.position = Vector3(0, HIP - 0.02, 0)
		turn_to("hops" if stands else "leans" if not heavy else "heaves")
		if heavy:
			e.going = Vector3.ZERO
			arena.play("brute_reach", pivot, e.throat)
		else:
			arena.play("rim_knuckles", on_top(x, 0.1))
		return
	var fast: float = maxf(e.speed, 1.5)
	e.velocity = to / maxf(far, 0.01) * minf(fast, far / delta)
	e.position += e.velocity * delta
	e.position.y = move_toward(e.position.y, edge.foot.y, delta * 2)
	pivot = e.position + Vector3.UP * (hip if not legless else 0.16 * e.size)
	e.close = true
	e.rotation.y = lerp_angle(e.rotation.y, yaw, 0.12)
	if legless:
		e.stride += e.velocity.length() * delta * 5.0
		e.crawl()
	else:
		e.stride += e.velocity.length() * delta * TAU / e.two_steps()
		e.walk()

# Hands on the stone, a knee, and the zombie stands over the player.
func hops(_delta: float) -> void:
	var u := clampf(t / HOP, 0, 1)
	var end := on_top(x, 0.2 if edge.deep else 0.24) + Vector3.UP * hip
	var at := from.lerp(end, smoothstep(0.25, 1, u))
	at.y = lerpf(from.y, end.y, smoothstep(0, 0.7, u)) + (0.55 if edge.high < 0.6 and edge.high > 0.1 else 0.12) * sin(u * PI)
	place(at, -0.75 * sin(u * PI))
	for k in 2:
		var aside: Vector3 = edge.along * (0.5 - k) * 0.55
		puts(3 + k * 2, on_top(x, 0.32) + aside + Vector3.UP * 0.04, Vector3(k * 2 - 1, 0.6, 0.4), 0.5 * (1 - smoothstep(0.55, 0.8, u)) + 0.05)
	puts(2, on_top(x, 0.24) + edge.along * 0.13 + Vector3.UP * 0.08 if u > 0.3 else e.position + Vector3.UP * 0.05, Vector3.FORWARD, 0.35)
	puts(4, on_top(x, 0.24) - edge.along * 0.13 + Vector3.UP * 0.08 if u > 0.62 else at + Vector3.DOWN * 0.62 - edge.off * 0.2, Vector3.FORWARD, 0.35)
	e.turn(0, -0.35, 0, 0)
	e.turn(1, -0.1, 0, e.tilt * 0.5)
	if u >= 1:
		turn_to("looms")
		next = randf_range(0.45, 0.8)
		arena.play("sole_up", on_top(x, 0.08))
		edge.crumbs(on_top(x, 0.0), 14, edge.off, 1.6)
		arena.play(Arena.Sfx.Foley.STRIKE.get(e.kind, "snarl"), e.mouth(), e.throat * 0.95)

# Both feet on the rim, bent over the player. The zombie follows the player's hand.
func stands_there(delta: float, lifted := -1) -> void:
	var want: float = clampf(edge.s + 0.27 * signf(x - edge.s), x - 1, x + 1)
	if lifted < 0 and edge.has_room(want):
		x = move_toward(x, want, delta * 0.6)
	var sways := sin(clock * 2.3) * 0.05 + wobble * sin(clock * 11) * 0.2
	var back := smoothstep(0, 0.35, rocks) # the player has hit the zombie
	var at: Vector3 = on_top(x, (0.17 if edge.deep else 0.22) + 0.1 * back) + Vector3.UP * (hip - 0.05 - 0.05 * wobble - 0.05 * back) + edge.along * (sways * 0.4 + (0.05 if lifted == 0 else -0.05 if lifted == 1 else 0.0))
	place(pivot.lerp(at, 0.25), lerpf(tilt, -0.12 + sways * 0.5 + 0.42 * back, 0.2))
	for k in 2:
		if k != lifted:
			puts(2 + k * 2, on_top(x, 0.2) + edge.along * (0.5 - k) * 0.27 + Vector3.UP * 0.07, Vector3(0, 0, -1), 0.6)
	e.turn(0, -0.62 + 0.1 * sin(clock * 1.7) - e.flinch * -0.5, sin(clock * 1.3) * 0.15, sways * 2, 0.2)
	e.turn(1, -0.55 + e.flinch * 0.8, sin(clock * 2.1) * 0.2, e.tilt * 0.6, 0.25)
	for k in 2: # reaching for you, or for something to hold on to
		var side := k * 2 - 1.0
		if wobble > 0.25 or lifted >= 0 or rocks > 0.2:
			e.turn(3 + k * 2, 0.9 + sin(clock * 13 + k * 2) * 0.6, 0, side * (1.0 + sin(clock * 9 + k) * 0.3), 0.3)
			e.turn(8 + k * 2, 0.4, 0, 0, 0.3)
		else:
			e.turn(3 + k * 2, 1.0 + sin(clock * 3.1 + k * 2) * 0.35, 0, side * 0.1, 0.2)
			e.turn(8 + k * 2, 0.35 + sin(clock * 4.3 + k) * 0.25, 0, 0, 0.2)

func looms(delta: float) -> void:
	stands_there(delta)
	next -= delta
	if next <= 0 and rocks <= 0 and absf(x - edge.s) < 0.5 and not edge.above.any(func(w: RefCounted) -> bool: return w.mood in ["lifts", "stamps", "grinds"]): # one boot at a time
		turn_to("lifts")
		foot = 0 if x < edge.s else 1 # the foot nearer to the player's hand. The zombie's left is the player's right
		arena.play("raised_boot", e.mouth())
	elif t > 6: # the player has gone where the zombie can't follow
		turn_to("back")

# The player pulls at the zombie's ankle while the zombie stands on both feet. The pull gives the zombie a fright, no more. And the zombie is angry.
func tugs() -> void:
	turn_to("tugged")
	foot = 0 if x < edge.s else 1

func tugged(delta: float) -> void:
	stands_there(delta) if stands else lies_there(delta) if not heavy else hulks_there(delta)
	if t - delta < PULL.hand and t >= PULL.hand:
		arena.play("snatch_ankle", null, 1.12)
		me.body.speed.y -= 0.8
		edge.drop.speed.y -= 1.8
		wobble = minf(wobble + 0.4, 0.95)
		rocks = 0.8
		e.flinch = 1.0
		arena.play("rim_stagger", pivot, 1.15)
	if t >= PULL.back:
		if edge.taken == self:
			edge.taken = null
			edge.catches()
			edge.jerks(0.45)
		turn_to("looms" if stands else "leans" if not heavy else "hulks")
		next = randf_range(0.5, 0.9)

# Up the boot comes, over the player's hand, and the player sees the sole.
func lifts(delta: float) -> void:
	stands_there(delta, foot)
	var u := t / LIFTS
	if u < 0.34: # from there on the zombie can't aim elsewhere
		aims = clampf(edge.hand_now(), x - 0.5, x + 0.5)
	var over: Vector3 = on_top(aims, 0.06) + Vector3.UP * (0.12 + 0.5 * smoothstep(0, 0.55, u) + 0.05 * sin(u * 20) * smoothstep(0.6, 1, u))
	puts(2 + foot * 2, over, Vector3(0, 0.2, -1), 0.3)
	if u >= 1:
		turn_to("stamps")
		arena.play("boot_arc", pivot)

func stamps(delta: float) -> void:
	stands_there(delta, foot)
	puts(2 + foot * 2, on_top(aims, 0.07) + Vector3.UP * 0.09, Vector3(0, 0.2, -1), 0.75)
	if t < DOWN:
		return
	var at := on_top(aims, 0.05)
	edge.crumbs(at, 16, edge.off, 2.6)
	if absf(edge.hand_now() - aims) < 0.2 and edge.hangs() and not edge.taken and edge.by < 0:
		arena.play("crush_glove", at)
		arena.spray(at + Vector3.UP * 0.05, edge.off, 0.5)
		edge.hit_by(self, HURTS.stamp + arena.wave / 3, edge.COSTS.stamp)
		if edge.hangs():
			edge.drop.speed.y -= 1.6
			me.shake = maxf(me.shake, 1.1)
		turn_to("grinds")
	else: # only stone, and the zombie put all the zombie's weight into the stamp
		arena.hud.learn.call("boot")
		arena.play("sole_stone", at)
		turn_to("looms")
		wobble = maxf(wobble, 0.55)
		next = randf_range(RESTS[0], RESTS[1]) + 0.4

func grinds(delta: float) -> void:
	stands_there(delta, foot)
	puts(2 + foot * 2, on_top(aims, 0.07) + Vector3.UP * 0.1 + edge.along * sin(t * 24) * 0.015, Vector3(0, 0.2, -1), 0.8)
	if t > GRINDS:
		turn_to("looms")
		next = randf_range(RESTS[0], RESTS[1])

# Face down over the stone, with the zombie's face over the player's. The zombie crawls along the stone towards the player, on both elbows.
func lies_there(delta: float) -> void:
	var comes := (0.45 if not legless else 0.85) # seconds
	var into := smoothstep(0, comes, t) if mood == "leans" and not lies else 1.0
	lies = lies or into >= 1
	var want: float = edge.s + 0.55 * signf(x - edge.s)
	if lies and absf(x - want) > 0.05 and mood == "leans" and absf(x - edge.s) > 0.6 and edge.has_room(want) and not edge.above.any(func(w: RefCounted) -> bool: return w != self and absf(w.x - x) < 0.6 and signf(w.x - x) == signf(edge.s - x)):
		x = move_toward(x, want, delta * 0.4 * (0.4 + absf(sin(clock * 3.1))))
	var heaves := sin(clock * 2.6) * 0.03
	var at := on_top(x, minf(edge.deep, 0.6) + 0.16 - wobble * 0.2) + Vector3.UP * (0.15 + heaves)
	place((from if into < 1 else pivot).lerp(at, into if into < 1 else 0.2), lerpf(from_tilt, -1.38 + heaves * 2, into) if into < 1 else lerpf(tilt, -1.38 + heaves * 2 - wobble * 0.15, 0.2))
	var hang := lerpf(0.15, 1.25, clampf(edge.high / 1.2, 0, 1))
	for k in 2:
		e.turn(2 + k * 2, hang + sin(clock * 3.3 + k * 2.5) * 0.25, 0, (k * 2 - 1) * 0.12, 0.2)
		e.turn(7 + k * 2, -0.35 - maxf(sin(clock * 3.3 + k * 2.5), 0) * 0.5, 0, 0, 0.2)
	e.turn(0, 0.05 + e.flinch * 0.5, sin(clock * 1.9) * 0.12, sin(clock * 1.4) * 0.1, 0.25)
	sees_you(0.25)

func paws(k: int, at: Vector3, quick := 0.3) -> void:
	puts(3 + k * 2, at, Vector3(k * 2 - 1, 0.3, 0.5), quick)

func leans(delta: float) -> void:
	lies_there(delta)
	for k in 2: # the zombie's arms feel for the player
		paws(k, me.camera.global_position + edge.along * ((0.5 - k) * 0.5 + sin(clock * 2.9 + k * 2) * 0.12) + edge.off * (0.05 + 0.1 * sin(clock * 3.7 + k)) + Vector3.UP * (0.16 + 0.12 * sin(clock * 4.6 + k * 1.7)), 0.16)
	next -= delta
	if next <= 0 and lies and t > 0.5 and rocks <= 0 and e.kind == "spitter":
		turn_to("brews")
		was_hit = false
		arena.play("acid_swells", e.mouth())
	elif next <= 0 and lies and t > 0.5 and rocks <= 0:
		turn_to("draws")
		claw = 0 if not e.armless(3) and (e.armless(5) or randf() < 0.5) else 1
		arena.play(Arena.Sfx.Foley.STRIKE.get(e.kind, "snarl"), e.mouth(), e.throat)
	elif absf(x - edge.s) > 1.6: # you've moved on
		turn_to("back")

# Up and back, and then across your face.
func draws(delta: float) -> void:
	lies_there(delta)
	from_tilt = -1.0
	var face: Vector3 = me.camera.global_position - me.camera.global_basis.z * 0.12
	paws(1 - claw, on_top(x, -0.02) + edge.along * (claw - 0.5) * 0.5 + Vector3.DOWN * 0.05, 0.3) # the other one holds on
	if t < DRAWS:
		paws(claw, on_top(x, -0.42) + edge.along * (0.5 - claw) * 0.9 + Vector3.UP * 0.45, 0.3)
		return
	paws(claw, face + edge.along * lerpf((0.5 - claw) * 0.5, (claw - 0.5) * 0.6, clampf((t - DRAWS) / 0.16, 0, 1)), 0.75)
	if t - delta < DRAWS + 0.07 and t >= DRAWS + 0.07 and edge.hangs():
		if e.pieces[0].mesh.global_position.distance_to(me.camera.global_position) < 1.3:
			edge.hit_by(self, maxi(int(e.damage * HURTS.claw * e.strength()), 1), edge.COSTS.claw)
	if t > DRAWS + 0.3:
		turn_to("leans")
		next = randf_range(CLAWS[0], CLAWS[1])

# A spitter: the spitter's head goes back, acid glows in the throat, and then the acid runs down past the stone. The acid doesn't follow the player.
func brews(delta: float) -> void:
	lies_there(delta)
	var u := t / ACID.brews
	if u < ACID.sure and edge.holds_at(edge.eyes_along()):
		x = move_toward(x, edge.eyes_along(), delta * 0.8)
	var mouth: Vector3 = e.mouth()
	e.turn(1, lerpf(0.9, -0.5, smoothstep(0.7, 1, u)) + randfn(0, 0.12) * u, 0, 0, 0.3)
	for k in 2: # the spitter holds on
		paws(k, on_top(x, -0.02) + edge.along * (0.5 - k) * 0.5 + Vector3.DOWN * 0.05, 0.3)
	if Engine.get_physics_frames() % 4 == 0:
		arena.burst(mouth, Arena.Enemy.Orb.ACID, 1 + int(3 * u), 0.03 + 0.03 * u).fastest = 0.6
	if u >= 1:
		turn_to("runs")
		arena.play("rim_acid", mouth)

func runs(delta: float) -> void:
	lies_there(delta)
	e.turn(1, -0.6 + randfn(0, 0.1), 0, 0, 0.4)
	var mouth: Vector3 = e.mouth()
	aims = (mouth - edge.foot).dot(edge.along)
	var spit = arena.burst(mouth + edge.off * maxf(0.4 - (mouth - edge.top(aims)).dot(edge.off), 0) * 0.7, Arena.Enemy.Orb.ACID, 7, 0.075)
	spit.direction = Vector3.DOWN + edge.off * 0.1
	spit.spread = 9
	spit.slowest = 3.0
	spit.fastest = 6.0
	spit.gravity = -12
	spit.life = 0.9
	spit.shine = 1.4
	if int(t / 0.2) != int((t - delta) / 0.2) and edge.hangs() and absf(edge.eyes_along() - aims) < ACID.wide:
		was_hit = true
		edge.hit_by(self, ACID.hurts, edge.COSTS.acid)
	if t > ACID.runs:
		if not was_hit:
			arena.hud.learn.call("acid")
		turn_to("leans")
		next = randf_range(1.6, 2.6)

# --- The brute: head and both fists come over the stone ---

func heaves(delta: float) -> void:
	var u := clampf(t / FIST.heaves, 0, 1)
	hulks_there(delta, smoothstep(0, 1, u))
	if t - delta < FIST.heaves * 0.55 and t >= FIST.heaves * 0.55: # the fists come down on the stone, and a zombie that is there goes over
		arena.play("brute_grip", on_top(x, 0.1))
		edge.crumbs(on_top(x, 0.0), 40, edge.off, 3.4)
		edge.jerks(0.5)
		me.shake = maxf(me.shake, 1.2)
		for w: RefCounted in edge.above.duplicate():
			if w != self and absf(w.x - x) < 1.0:
				w.struck(2.0)
	if u >= 1:
		turn_to("hulks")
		next = randf_range(0.7, 1.2)

# The brute leans over the stone on both fists. up: how far the brute has come. lifted: the fist in the air, how high (0-1) or coming down.
func hulks_there(delta: float, up := 1.0, lifted := -1, height := 0.0) -> void:
	var want: float = edge.s + 0.16
	if lifted < 0 and edge.has_room(want):
		x = move_toward(x, want, delta * 0.5)
	var breath := sin(clock * 2.2) * 0.03
	var back := smoothstep(0, 0.35, rocks)
	var low: float = maxf(edge.high - 0.25, 0.5)
	var at: Vector3 = on_top(x, edge.deep + 0.32 + 0.16 * back) * FLAT + Vector3.UP * (edge.foot.y + lerpf(hip, low, up) + breath) + edge.along * sin(clock * 1.1) * 0.05
	place(from.lerp(at, up) if up < 1 else pivot.lerp(at, 0.2), lerpf(from_tilt, -0.98, up) if up < 1 else lerpf(tilt, -0.98 + breath + 0.35 * back + 0.45 * height - 0.3 * float(mood == "pounds"), 0.2 if mood != "pounds" else 0.45))
	for k in 2: # the brute's feet are on the roof
		puts(2 + k * 2, edge.inside(x) - edge.off * 0.3 + edge.along * (0.5 - k) * 0.6, Vector3(0, 0, -1), 0.4)
	e.turn(0, 0.1 + 0.12 * sin(clock * 1.7) + e.flinch * 0.4, sin(clock * 1.3) * 0.12 + (0.0 if lifted < 0 else (lifted - 0.5) * 0.9 * height), 0, 0.2)
	sees_you(0.25)
	for k in 2:
		if k == lifted:
			continue
		puts(3 + k * 2, on_top(x, 0.12) + edge.along * (0.5 - k) * 0.95 + Vector3.UP * lerpf(0.9, 0.09, smoothstep(0.35, 0.55, up)), Vector3(k * 2 - 1, 0.5, 0.4), 0.45)

func hulks(delta: float) -> void:
	hulks_there(delta)
	next -= delta
	if next <= 0 and rocks <= 0 and not (e.armless(3) and e.armless(5)):
		turn_to("raises")
		claw = 1 if e.armless(3) or randf() < 0.5 and not e.armless(5) else 0
		arena.play("fist_high", e.mouth())
	elif absf(x - edge.s) > 2.0:
		turn_to("back")

# One fist goes up over the brute's head, and the player sees where the fist will come down.
func raises(delta: float) -> void:
	var u := t / FIST.lifts
	if u < 0.5:
		aims = clampf(edge.hand_now(), x - 0.6, x + 0.6)
	var high := smoothstep(0, 0.6, u)
	hulks_there(delta, 1.0, claw, high)
	puts(3 + claw * 2, on_top(aims, 0.1 + 0.2 * high) + edge.along * (0.5 - claw) * 1.1 * high + Vector3.UP * (0.2 + 0.85 * high + 0.05 * sin(clock * 26) * smoothstep(0.6, 1, u)), Vector3(claw * 2 - 1, 0.6, 0.6), 0.35)
	if u >= 1:
		turn_to("pounds")
		arena.play("fist_arc", pivot)

func pounds(delta: float) -> void:
	hulks_there(delta, 1.0, claw, 0.0)
	puts(3 + claw * 2, on_top(aims, 0.06) + Vector3.UP * 0.08, Vector3(claw * 2 - 1, 0.6, 0.6), 0.9)
	if t < FIST.down:
		return
	var at := on_top(aims, 0.04)
	arena.play("rim_quake", at)
	edge.crumbs(at, 60, edge.off + Vector3.UP * 0.4, 5.0)
	var lumps = arena.burst(at, Color("8d8578").darkened(0.3), 16, 0.13) # a piece of the stone goes down past the player
	lumps.shine = 0
	lumps.direction = edge.off + Vector3.UP * 0.5
	lumps.spread = 50
	lumps.slowest = 1.0
	lumps.fastest = 4.0
	lumps.life = 1.4
	for k in 5:
		arena.splat(at + edge.along * randf_range(-0.4, 0.4) - edge.off * randf_range(0, 0.35) + Vector3.UP * 0.01, Vector3.UP, randf_range(0.3, 0.6), Color("0b0a09"), 0.03)
	me.shake = maxf(me.shake, 2.0)
	if absf(edge.hand_now() - aims) < FIST.wide and edge.hangs() and not edge.taken and edge.by < 0:
		arena.play("crush_glove", at, 0.86, 1)
		arena.spray(at + Vector3.UP * 0.05, edge.off, 0.9)
		edge.hit_by(self, FIST.hurts + arena.wave / 2, edge.COSTS.fist)
		if edge.hangs():
			edge.jerks(1.1)
		turn_to("hulks")
		next = randf_range(1.3, 2.0)
	else: # nothing there, and all that weight goes after the fist
		arena.hud.learn.call("boot")
		edge.jerks(0.5)
		turn_to("hangs")
		arena.play("rim_stagger", pivot, 0.62, 3)

# The brute lies over the stone beside the player, as far out as possible without falling, with both feet off the roof, and any pull brings the brute down.
func hangs(delta: float) -> void:
	var u := clampf(t / FIST.hangs, 0, 1)
	var rocking := sin(clock * 9) * 0.06
	var aside: float = edge.eyes_along() + BESIDE * (1.0 if x > edge.eyes_along() else -1.0) # or the player would see nothing but the brute
	x = move_toward(x, aside, delta * 2.4)
	var at: Vector3 = on_top(x, edge.deep + 0.24) * FLAT + Vector3.UP * (edge.foot.y + maxf(edge.high + 0.3, 0.5)) + edge.along * rocking
	place(pivot.lerp(at, 0.14), lerpf(tilt, -1.6 + rocking, 0.14))
	for k in 2:
		e.turn(2 + k * 2, -0.3 + sin(clock * 9 + k * 2.6) * 0.5, 0, (k * 2 - 1) * 0.2, 0.3)
		e.turn(7 + k * 2, -0.5, 0, 0, 0.3)
	sees_you(0.4)
	e.turn(0, 0.1, 0, 0, 0.25)
	var yours := int(x > edge.eyes_along()) # the arm on your side clings to the stone, right beside your hand, and the other one goes round
	puts(3 + yours * 2, on_top(x, 0.46) + edge.along * (0.5 - yours) * 1.1 + Vector3.UP * 0.06, Vector3((yours * 2 - 1) * 0.3, 0.1, 1.0), 0.5)
	e.turn(5 - yours * 2, 1.9 + sin(clock * 13) * 0.9, 0, (1 - yours * 2) * (1.1 + 0.4 * sin(clock * 11)), 0.4)
	e.turn(10 - yours * 2, 0.4 + 0.3 * sin(clock * 15), 0, 0, 0.4)
	if u >= 1:
		turn_to("heaves")
		t = FIST.heaves * 0.6 # the brute's fists are there already
		arena.play("brute_reach", e.mouth(), e.throat * 0.8)

func sees_you(quick: float) -> void:
	var to: Vector3 = e.pieces[1].node.global_position.direction_to(me.camera.global_position)
	var mine: Vector3 = (e.body.global_basis.orthonormalized() * e.pieces[0].node.basis).inverse() * to
	e.turn(1, clampf(asin(clampf(mine.y, -1, 1)), -0.9, 0.9) + e.flinch * 0.7, clampf(atan2(-mine.x, -mine.z), -1.1, 1.1), e.tilt * 0.4, quick)

# --- Down with the zombie ---

# The player has the zombie by the ankle, or by the arm if the zombie lies there, and all the player's weight is on that limb.
func pulled(_delta := 0.0) -> void:
	if mood != "pulled":
		hangs_on = will_grab(GRABS if stands else GRABS_BACK)
		turn_to("pulled")
		edge.quiet = maxf(edge.quiet, 1.2)
		foot = 0 if x < edge.s else 1
		aims = clampf(x, edge.s - 0.4, edge.s + 0.55)
		return
	var u := clampf((t - PULL.hand) / (PULL.sits - PULL.hand), 0, 1)
	var fell := maxf(t - PULL.sits, 0)
	var beside: float = edge.eyes_along() + (0.46 if x > edge.s else -0.62)
	if heavy: # there's no room for the brute and the player
		beside = edge.eyes_along() + BESIDE * (1.05 if x > edge.s else -1.05)
	if t - _delta < PULL.hand and t >= PULL.hand:
		arena.play("snatch_ankle" if stands else "wrist_lock", null, 0.74 if heavy else 1.0, 3 if heavy else 0)
		me.body.speed.y -= 1.2
		edge.drop.speed.y -= 2.4 * (1.0 if not heavy else 1.7)
		edge.swing.speed += edge.off * 0.9
		if heavy: # the player's whole body swings out of the brute's way
			edge.swing.speed += edge.along * signf(edge.s - x) * 2.8 + edge.off * 0.6
		me.shake = maxf(me.shake, 0.6 if not heavy else 1.6)
	if t - _delta < PULL.sits and t >= PULL.sits:
		arena.play("rim_quake" if heavy else "rim_tailbone", pivot, 1.0 if stands else 0.87)
		arena.play("brute_over" if heavy else "past_ear", pivot, e.throat, 0, e)
		edge.crumbs(on_top(x, 0.0), 26, edge.off, 3.0)
	if stands: # the zombie's leg slips away, the zombie sits down hard, and slides over the rim, past the player's face
		var sits: Vector3 = on_top(x, 0.3) + Vector3.UP * 0.16
		var at := from.lerp(sits, u * u)
		if fell > 0:
			at = sits + edge.off * 0.78 * smoothstep(0, 0.2, fell) + Vector3.DOWN * (1.0 * fell + 11.0 * fell * fell) + edge.along * (beside - x) * smoothstep(0, 0.24, fell)
		place(at, lerpf(lerpf(from_tilt, 1.25, smoothstep(0, 1, u)), 0.12, smoothstep(0.06, 0.32, fell)))
	else: # head first, by the zombie's arm
		var rim: Vector3 = on_top(x, 0.12) + Vector3.UP * (0.2 if not heavy else 0.36)
		var at := from.lerp(rim, u * u)
		if fell > 0:
			at = rim + edge.off * (0.85 if not heavy else 0.44) * smoothstep(0, 0.24, fell) + Vector3.DOWN * (0.6 * fell + 11.0 * fell * fell) + edge.along * (beside - x) * smoothstep(0, 0.24, fell)
		place(at, lerpf(from_tilt, -2.9, smoothstep(0.1, 0.5, fell)))
	var held_leg := 2 + foot * 2
	if stands and t < PULL.sits + 0.05:
		puts(held_leg, on_top(lerpf(x, edge.s, 0.4), 0.06 - 0.42 * u) + Vector3.UP * (0.08 - 0.34 * u), Vector3(0, 0, -1), 0.7)
		puts(6 - held_leg, on_top(x, 0.2 + 0.2 * u) + Vector3.UP * (0.07 + 0.5 * u), Vector3(0, 0, -1), 0.4)
	else:
		for k in 2:
			e.turn(2 + k * 2, 0.5 + sin(clock * 11 + k * 2.6) * 0.7, 0, (k * 2 - 1) * 0.15, 0.3)
			e.turn(7 + k * 2, -0.6 - sin(clock * 13 + k * 2) * 0.4, 0, 0, 0.3)
	wheels(fell)
	if t >= PULL.back and edge.taken == self:
		edge.taken = null
		edge.catches()
		edge.jerks(0.45)
	if t > PULL.over:
		falls_on()

# The zombie's arms go round, and then for the player, and the zombie never looks away from the player.
func wheels(near: float) -> void:
	e.turn(0, 0.1, 0, 0, 0.25)
	var to: Vector3 = e.pieces[1].node.global_position.direction_to(me.camera.global_position)
	var mine: Vector3 = (e.body.global_basis.orthonormalized() * e.pieces[0].node.basis).inverse() * to
	e.turn(1, clampf(asin(clampf(mine.y, -1, 1)), -0.8, 0.8), clampf(atan2(-mine.x, -mine.z), -1.4, 1.4), e.tilt * 0.3, 0.4)
	for k in 2:
		if near > 0.08 and near < 0.4 and e.pieces[0].mesh.global_position.distance_to(me.camera.global_position) < 0.9:
			paws(k, me.camera.global_position - me.camera.global_basis.z * 0.25 + edge.along * (0.5 - k) * 0.2, 0.4)
		else:
			e.turn(3 + k * 2, 1.9 + sin(clock * 15 + k * 2) * 0.9, 0, (k * 2 - 1) * (0.9 + 0.4 * sin(clock * 12 + k)), 0.4)
			e.turn(8 + k * 2, 0.4 + 0.3 * sin(clock * 17), 0, 0, 0.4)

# Where the player's left hand is during the pull: from the stone to the zombie's ankle, down with the ankle, and back onto the stone.
func where_my_hand_is(on: Transform3D) -> Transform3D:
	var i: int = 7 + foot * 2 if stands else 8 if not e.armless(3) else 10
	if stands and e.is_lost(i):
		i = 16 - i
	var at: Vector3 = e.pieces[i].node.global_transform * Vector3(0, -0.2, 0)
	var way: Vector3 = (at - me.camera.global_transform * Vector3(-0.2, -0.05, 0.0)).normalized()
	var fist := Transform3D(Basis.looking_at(way, edge.off), at - way * 0.09)
	if t < PULL.sits:
		return on.interpolate_with(fist, smoothstep(0, 1, t / PULL.hand))
	var u := smoothstep(0, 1, (t - PULL.sits) / (PULL.back - PULL.sits))
	return fist.interpolate_with(on, u) if u < 1 else on

func falls(_delta: float) -> void:
	var out := -0.17 + 2.6 * t
	place(from + edge.off * 2.7 * t + Vector3.UP * (0.9 * t - 9.5 * t * t), from_tilt - 0.4 * smoothstep(0, 0.15, t) - 4.6 * t)
	for k in 2:
		e.turn(2 + k * 2, 0.4 + sin(clock * 11 + k * 2.6) * 0.8, 0, (k * 2 - 1) * 0.2, 0.3)
		e.turn(7 + k * 2, -0.6, 0, 0, 0.3)
	wheels(0.0)
	if t > 0.62 and out > 0:
		falls_on()

# The zombie is past the player: on the player's leg, or on the way down.
func falls_on() -> void:
	if hangs_on and edge.hangs() and edge.below.size() < 2:
		edge.below.append(self)
		turn_to("clings")
		rung = 0.0
		knocks = 0
		arena.play("leg_latch", pivot, e.throat, 0, e)
		edge.jerks(0.7)
		edge.loses(0.06)
		return
	drops(Vector3.DOWN * 10.0 + edge.off * 1.6)

# The zombie comes up the wall under the player, and there's the player's boot.
func takes_your_leg() -> void:
	var pelvis: Node3D = e.pieces[e.HIPS].node
	pivot = pelvis.global_position
	tilt = 0.27
	arena.debt.up_over(e) # the zombie isn't lying along the wall any more
	e.blends = 0.0
	e.below = 0.0
	e.vaults = Vector3.ZERO
	e.rising = 0.0
	pelvis.quaternion = Quaternion.IDENTITY
	pelvis.position = Vector3(0, HIP - 0.02, 0)
	e.rotation = Vector3(0, atan2(edge.off.x, edge.off.z), 0) # facing the wall
	turn_to("clings")
	arena.play("leg_latch", pivot, e.throat * 0.85, 2, e)
	edge.jerks(0.8)
	edge.loses(0.05)

func drops(speed := Vector3.DOWN * 2.0) -> void:
	e.velocity = speed
	mood = "falls"
	e.limp()
	Ragdoll.slips_through(e) # until now nothing solid was in the zombie's way, so the zombie may be right inside a wall
	e.thrown = e.health > 0

# --- On your leg ---

# Both the zombie's arms are round the leg, the zombie swings under the player, and hand over hand the zombie comes up.
func clings(delta: float) -> void:
	var first: bool = edge.below[0] == self if edge.below else true
	if not first and (edge.below.is_empty() or not edge.below[0].still()):
		drops()
		return
	var boots: Vector3 = me.limbs.feet[1].at + Vector3.UP * 0.12
	var hip: Vector3 = edge.hips()
	var holds := boots.lerp(hip, rung * 0.42)
	if not first:
		var over: Node3D = edge.below[0].e.pieces[7].node
		holds = over.global_transform * Vector3(0, -0.12, 0)
	var u := fposmod(t, CLIMBS) / CLIMBS
	var most := 2.0 if first else 0.0
	if first and rung < most:
		rung = minf(rung + delta / CLIMBS * 2.4 * sin(u * PI) ** 4, most)
		if t - delta > 0 and int(t / CLIMBS) != int((t - delta) / CLIMBS):
			arena.play("leg_climb", e.mouth(), e.throat, 2 * rung, e)
			edge.drop.speed.y -= 0.9
			edge.swing.speed += edge.along * randf_range(-0.5, 0.5)
	yaw = me.rotation.y + PI # face to face
	lost_grip = move_toward(lost_grip, 0, delta * 2)
	var bends := sin(clock * 3.1) * 0.16 + lost_grip * sin(clock * 21) * 0.35
	var at: Vector3 = holds + Vector3.DOWN * (1.12 - 0.12 * u - 0.1 * rung) + me.basis * Vector3(0, 0, -0.2 - 0.12 * rung) + edge.along * bends * 0.3
	place(pivot.lerp(at, 0.35 if t > 0.12 else 0.6), lerpf(tilt, 0.06 + bends * 0.3, 0.3))
	e.turn(0, 0.12, bends, bends * 0.6, 0.3)
	e.turn(1, 1.05 - 0.2 * rung, -bends, e.tilt * 0.3, 0.3)
	for k in 2:
		var up := 0.1 + 0.16 * float((int(t / CLIMBS) + k) % 2) * smoothstep(0.3, 0.8, u)
		if k == 1 and lost_grip > 0.3: # one hand has come off
			e.turn(5, 1.2 + sin(clock * 15), 0, 1.0, 0.4)
		else:
			puts(3 + k * 2, holds + Vector3.UP * (up - 0.05) + me.basis.x * (0.5 - k) * 0.14, Vector3(k * 2 - 1, 0, 0.6), 0.7)
		e.turn(2 + k * 2, 0.35 + sin(clock * 6.1 + k * PI) * 0.6, 0, (k * 2 - 1) * 0.1, 0.25)
		e.turn(7 + k * 2, -0.5 + sin(clock * 6.1 + k * PI + 1) * 0.5, 0, 0, 0.25)
	if rung >= most and first:
		next -= delta
		if next <= 0:
			next = BITES
			arena.play("leg_bite", e.mouth(), e.throat)
			edge.hit_by(self, maxi(int(e.damage * HURTS.bite), 1), 0.03)

# The player's boot in the zombie's face.
func kicked() -> void:
	arena.play("boot_face", e.mouth())
	if e.pieces.size() >= 11 and not e.pieces[1].has("gone"):
		e.wound(1, Vector3(randf_range(-0.08, 0.08), 0.02, -0.16), 50)
	e.hurt(30)
	if not still():
		return
	rung -= 1.0
	lost_grip = 1.0
	edge.drop.speed.y -= 0.8
	if rung < -0.1 or knocks > 1:
		arena.play("past_ear", pivot, e.throat, 0, e)
		drops()
	rung = maxf(rung, 0)
	knocks += 1

# --- And back down on the roof ---

func back(_delta: float) -> void:
	var u := clampf(t / 0.6, 0, 1)
	var end: Vector3 = edge.inside(x) - edge.off * 0.4 + Vector3.UP * (hip if not legless else 0.16)
	place(from.lerp(end, smoothstep(0, 1, u)) + Vector3.UP * (0.45 if stands and edge.high < 0.6 else 0.15) * sin(u * PI), lerpf(from_tilt, 0 if not legless else -1.3, u))
	for k in 2:
		e.turn(2 + k * 2, 0.3 * sin(u * PI), 0, 0, 0.3)
		e.turn(7 + k * 2, -0.4 * sin(u * PI), 0, 0, 0.3)
		e.turn(3 + k * 2, 0.6, 0, 0, 0.2)
	if u >= 1:
		settle()
