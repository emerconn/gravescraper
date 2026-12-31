extends Node3D
# Bets with the dead (issue 84, `arena.bets`). When a floor is cleared, a gravestone with two dice stands by the stairs, and a dead hand comes out of the earth before
# the stone. F shakes that hand: the hand takes the money, and on the next floor the bet is on. Won, the money comes back and the player takes one coffin more. Lost,
# the stone keeps the money. Every player bets alone, because money, coffins and hands are every player's own: a friend's mistake never costs the player anything.

const Arena := preload("res://game/arena.gd")
const Shop := preload("res://game/shop.gd")
const Dressing := preload("res://game/dressing.gd")

# A new bet is a line here, a line in `possible`, and a line in `breaks` or `counts`. many: the bet is won as soon as so many are done. Without `many` the bet is
# won when the floor is cleared and nothing has broken the bet.
const ALL := {
	dry = {name = "NO RELOADING", what = "until %d are dead", many = true},
	hand = {name = "ONLY THE LEFT HAND", what = "not one shot until %d are dead", many = true},
	clock = {name = "NINETY SECONDS", what = "to kill %d, from the first kill on", many = true},
	clean = {name = "NOBODY HITS YOU", what = "until the floor is cleared"},
	heads = {name = "OFF WITH THE HEAD", what = "%d shots in the head that kill", many = true},
	edge = {name = "A LONG WAY DOWN", what = "throw %d off the tower", many = true},
	close = {name = "EYE TO EYE", what = "kill %d from two steps away", many = true},
	walk = {name = "WALK LIKE THE DEAD", what = "no running until the floor is cleared"},
	hip = {name = "FROM THE HIP", what = "no aiming until the floor is cleared"},
	feet = {name = "FEET ON THE GROUND", what = "no jump and no dodge until the floor is cleared"},
	still = {name = "NEVER STAND STILL", what = "not for three seconds, until the floor is cleared"},
	one = {name = "ONE GUN", what = "the other gun stays away until the floor is cleared"},
}
const FROM := 2 # the first floor that offers a bet, for the floor after
const BREATH := 6.0 # seconds on the new floor before the bet counts: time to load the gun
const SECS := 90.0
const REST := 3.0 # seconds that the player may stand still
const SLIP := 0.35 # and may run or aim, because a finger slips
const NEAR := 3.4 # metres from the player's eyes to the enemy's chest
const SHAKES := 1.25 # seconds that the player and the dead hand shake
const GREEN := Color("a8ff62")
const DEAD_SKIN := Color("8c8f7c")
const EARTH := ["2e2419", "3a2d1f", "251d14"]

var arena: Node3D
var on := {} # the bet: {id, stake, floor, need, done, stage: waits, runs, won or lost, t: seconds in that stage, left, risk: how close to broken, 0-1, seen, slot}
var was := {} # what the gun and the player were a step ago
var shaking := {} # {stand, t, given} while the player shakes the hand
var written := [] # the stake and the prize on the stone for the next floor

# --- Which bet ---

# What the stone offers this player for floor n: always the same bet, unless the player gets other guns, and never the bet of the floor before.
static func offer(a: Node3D, n: int) -> String:
	var last := offer(a, n - 1) if n > FROM + 1 else ""
	var all: Array = a.Floors.shuffled(ALL.keys(), "%d bets %d" % [a.tower_seed, n / ALL.size()])
	for i in all.size():
		var id: String = all[(n + i) % all.size()]
		if id != last and possible(a, id, n):
			return id
	return "clean"

# Whether the player can win that bet with what the player carries, on that floor.
static func possible(a: Node3D, id: String, n: int) -> bool:
	var guns: Array = a.player.guns
	match id:
		"dry": return kills_loaded(a, n) >= 4
		"hand", "heads", "hip": return guns.all(func(g: Dictionary) -> bool: return g.stats.mag > 0)
		"one": return guns.size() > 1
		"edge": return a.Floors.shell(a.tower_seed, n) == "open"
	return true

# About how many enemies the rounds in the player's guns can kill, when every third round misses.
static func kills_loaded(a: Node3D, n: int) -> int:
	var sum := 0.0
	for g: Dictionary in a.player.guns:
		if g.stats.mag <= 0:
			return 0
		sum += g.stats.mag * g.stats.get("damage", 40) * g.stats.get("pellets", 1)
	return int(sum * 0.66 / (a.Enemy.KINDS.walker.health * a.Enemy.toughness(n)))

static func needs(a: Node3D, id: String, n: int) -> int:
	var crowd: int = a.usual(n)
	match id:
		"dry": return clampi(kills_loaded(a, n), 4, crowd / 2)
		"hand": return clampi(3 + n / 3, 3, 8)
		"clock": return crowd / 2
		"heads": return clampi(4 + n / 2, 5, 12)
		"edge": return clampi(2 + n / 5, 2, 5)
		"close": return clampi(4 + n / 2, 5, 10)
	return 0

# A third of the player's money, and never less than a new bandage costs.
static func stake(a: Node3D) -> int:
	return maxi(200 + 50 * a.wave, a.cash / 150 * 50)

static func words(id: String, need: int) -> String:
	return ALL[id].what % need if ALL[id].has("many") else ALL[id].what

# --- How the bet goes ---

func _physics_process(delta: float) -> void:
	shakes_on(delta)
	reads()
	if not on:
		return
	on.t += delta
	on.beat = maxf(on.beat - delta * 3, 0)
	if on.stage in ["waits", "runs"] and (arena.wave > on.floor or arena.collapse): # the floor went by without an end, and nobody has lost
		arena.cash += on.stake
		on = {}
		return
	match on.stage:
		"waits":
			if arena.wave < on.floor:
				on.t = 0.0
			elif on.t > BREATH:
				on.merge({stage = "runs", t = 0.0, slot = arena.player.slot}, true)
				was = {}
		"runs":
			if arena.wave == on.floor and not arena.next and not arena.over and breaks(delta):
				ends("lost")
		"lost", "won":
			if on.t > 6.0 and (on.stage == "lost" or arena.yard.picks == 0) or arena.wave > on.floor:
				on = {}

# Whether the player has just broken the bet.
func breaks(delta: float) -> bool:
	var p = arena.player
	var g: Dictionary = p.weapon()
	var before := was
	was = {health = p.health, ammo = g.ammo, gun = g.id, slot = p.slot}
	if not before:
		return false
	match on.id:
		"dry": return p.reloading > 0
		"hand": return before.gun == g.id and before.slot == p.slot and g.ammo < before.ammo
		"clean": return p.health < before.health
		"one": return p.slot != on.slot
		"feet": return p.dodging > 0 or p.edge.jumped and p.velocity.y > 5
		"clock":
			on.left -= delta * float(on.done > 0)
			warn_crack(1 - on.left / 20.0)
			on.risk = clampf(1 - on.left / 20.0, 0, 0.99)
			return on.left <= 0
		"walk": return slips(p.sprinting, delta / SLIP)
		"hip": return slips(p.aim > 0.3, delta / SLIP)
		"still": return slips(Vector2(p.velocity.x, p.velocity.z).length() < 0.6 and not p.fall.helpless(), delta / REST)
	return false

# Whether an empty gun must not be loaded without the player's doing.
func is_dry() -> bool:
	return on.get("id", "") == "dry" and on.stage == "runs"

func warn_crack(risk: float) -> void:
	if risk > on.risk and risk < 1.0 and floori(risk * 4) > floori(on.risk * 4):
		arena.play("bet_risk", null, 0.77 + 0.56 * on.risk, 7.0 * on.risk)

func slips(bad: bool, much: float) -> bool:
	if bad:
		warn_crack(on.risk + much)
	on.risk = on.risk + much if bad else maxf(on.risk - much * 2, 0)
	return on.risk >= 1

# An enemy has died by this player's hand.
func died(e: Node3D) -> void:
	for what: String in ["dry", "hand", "clock"]:
		did(what)
	if e.middle().distance_to(arena.player.camera.global_position) < NEAR:
		did("close")

# An enemy has gone over the edge. The same enemy falls past the edge in many steps.
func went_over(e: Node3D) -> void:
	if on and not e.unpaid and e.tag not in on.seen:
		on.seen[e.tag] = true
		did("edge")

func did(what: String) -> void:
	if not on or on.id != what or on.stage != "runs" or arena.quiet or arena.wave != on.floor:
		return
	on.done += 1
	on.beat = 1.0
	if on.done >= on.need:
		ends("won")

# The floor is cleared: what the player hasn't broken is won, and what isn't done is lost. Returns how many coffins more that makes.
func settles() -> int:
	if on and on.floor == arena.wave and on.stage in ["waits", "runs"]:
		ends("lost" if ALL[on.id].has("many") else "won")
	return int(on.get("stage", "") == "won" and on.floor == arena.wave)

func ends(how: String) -> void:
	on.merge({stage = how, t = 0.0, risk = 1.0 if how == "lost" else 0.0}, true)
	if how == "won":
		arena.cash += on.stake
	var p = arena.player
	var at: Vector3 = arena.hud.console.before_you()
	var ground: Dictionary = arena.ray(at + Vector3.UP * 1.2, at + Vector3.DOWN * 3, Arena.SOLID)
	if not ground or p.suit or p.edge.how or at.distance_to(p.position) < 1.5: # no room for the stone before the player: the player only hears the stone
		arena.play("bet_won" if how == "won" else "bet_lost")
		return
	var turn := atan2(p.position.x - at.x, p.position.z - at.z)
	shows(how, ground.position, turn)
	if arena.coop:
		arena.coop.net.tell("bet", [how, ground.position, turn])

# What a friend's stone does.
func hear(v: Array) -> void:
	if arena.Coop.fits(v, [TYPE_STRING, TYPE_VECTOR3, TYPE_FLOAT]) and v[0] in ["won", "lost"]:
		shows(v[0], v[1], v[2], true)

# --- The handshake ---

# Why the player can't bet, or "".
func refuses() -> String:
	if on and on.stage == "waits":
		return "The bet is on: %s" % ALL[on.id].name.to_lower()
	return "" if arena.cash >= stake(arena) else "The dead want to see $%d" % stake(arena)

func begins(id: String, n: int) -> void:
	on = {id = id, stake = stake(arena), floor = n, need = needs(arena, id, n), done = 0, stage = "waits", t = 0.0, left = SECS, risk = 0.0, seen = {}, slot = 0, beat = 1.0}
	arena.cash -= on.stake

func takes(stand: Shop) -> void:
	arena.hud.did("bet")
	begins(stand.item, arena.wave + 1)
	var p = arena.player
	shaking = {stand = stand, t = 0.0, given = false}
	if p.threshold.hand_free():
		p.limbs.hold_on(grip, "fist")
	arena.play("bet_hand", stand.global_position)

# Where the two hands meet: before the player, at the player's chest, and up and down while the hands shake.
func meets() -> Vector3:
	return arena.player.to_global(Vector3(-0.09, 1.2, -0.66)) + Vector3.UP * 0.075 * sin(shaking.get("t", 0.0) * 15) * float(shaking.get("t", 0.0) > 0.25)

func grip() -> Transform3D:
	return arena.player.limbs.clenched(meets(), -arena.player.global_basis.z)

func shakes_on(delta: float) -> void:
	if not shaking:
		return
	shaking.t += delta
	var p = arena.player
	if shaking.given or not is_instance_valid(shaking.stand) or not is_instance_valid(shaking.stand.shown):
		if p.limbs.place == grip:
			p.limbs.lets_go()
		shaking = {}
		return
	var arm: Arm = shaking.stand.shown
	var near: bool = arm.global_position.distance_to(meets()) < Arm.LONG * 2.1
	if near and shaking.t < SHAKES:
		arm.to = meets()
		if shaking.t >= 0.25 and fmod(shaking.t - 0.25, 0.42) < delta:
			arena.play("cold_grip", arm.to, randf_range(0.89, 1.04) - shaking.t * 0.1)
		return
	shaking.given = true # also when the player walks off in the middle
	arm.takes(false)
	arena.play("stake_down", arm.global_position)
	arena.only_here(arena.dig.bind(arm.global_position, 0.7))

# A dead arm that comes out of the earth. The node stands where the arm leaves the earth, the arm only ever turns around that place, and `to` is where the hand is. No
# fingers: the hand is one block.
class Arm extends Node3D:
	const LONG := 0.64 # of the arm above and below the elbow
	var to := Vector3.INF # in the world
	var now := Vector3.INF
	var upper := Node3D.new()
	var fore := Node3D.new()
	var open := Node3D.new()
	var fist := Node3D.new()
	var money := Node3D.new()
	var gone := -1.0 # seconds since the hand began to pull the money under the earth
	var angry := false # the hand shakes the money first
	var big := 1.0
	var sunk := 0.0 # how far the arm has slid down into the earth
	var t := randf() * 9

	func _init() -> void:
		for limb: Array in [[upper, 0.115, 0.5], [fore, 0.1, -0.5]]: # the torn sleeve ends below the elbow
			var skin: float = limb[1]
			var parts := [[Vector3.ZERO, Vector3(skin, skin, 1.0), DEAD_SKIN], [Vector3(0, 0, -0.18 * limb[2]), Vector3(skin * 0.7, skin + 0.012, 0.16), Color("4a1512")], [Vector3(skin * 0.3, 0, 0.2 * limb[2]), Vector3(skin * 0.5, skin * 0.6, 0.12), Color("a39f88")]]
			parts.append([Vector3(0, 0, 0.0 if limb[0] == upper else 0.36), Vector3(skin + 0.045, skin + 0.045, 1.0 if limb[0] == upper else 0.3), Color("2b2a2e")])
			boxes(limb[0], parts)
		boxes(open, [[Vector3(0, 0, -0.1), Vector3(0.15, 0.05, 0.2), DEAD_SKIN], [Vector3(0, 0.02, -0.215), Vector3(0.145, 0.05, 0.05), Color("7a7d6b")], [Vector3(0, 0.028, -0.09), Vector3(0.1, 0.008, 0.11), Color("5a2a24")]])
		boxes(fist, [[Vector3(0, 0, -0.08), Vector3(0.145, 0.135, 0.16), DEAD_SKIN], [Vector3(0, 0.02, -0.165), Vector3(0.13, 0.08, 0.02), Color("6d705f")]])
		boxes(money, [[Vector3(0, 0, -0.08), Vector3(0.33, 0.055, 0.12), Color("8fae76")], [Vector3(0, 0.004, -0.08), Vector3(0.05, 0.062, 0.126), Color("e6dcbc")], [Vector3(0.05, 0.03, -0.1), Vector3(0.3, 0.012, 0.13), Color("a9c48c")], [Vector3(-0.04, -0.034, -0.07), Vector3(0.31, 0.012, 0.13), Color("7d9a66")]])
		for part: Node3D in [upper, fore, open, fist]:
			add_child(part)
		fist.add_child(money)
		fist.hide()

	static func boxes(on_: Node3D, parts: Array) -> void:
		Arena.batch(on_, parts.map(func(b: Array) -> Array: return [Transform3D(Basis(), b[0]), b[1], Arena.matte(b[2])]))

	# The hand closes round the money. shakes: the hand holds the money up first, for the player to see.
	func takes(shakes: bool) -> void:
		open.hide()
		fist.show()
		angry = shakes
		gone = 0.0

	func _process(delta: float) -> void:
		t += delta
		var front := global_basis.z
		var goal := to if to != Vector3.INF else global_position + front * (0.42 + 0.05 * sin(t * 1.3)) + Vector3.UP * (0.6 + 0.03 * sin(t * 1.9)) # waits, and beckons a little
		var down := -1.0 # seconds on the way down
		if gone >= 0:
			gone += delta
			down = gone - (1.25 if angry else 0.12)
		sunk = big * (9 * down * down + down) if down > 0 else lerpf(sunk, LONG * 2 * big + 0.3 if goal.y < global_position.y else 0.0, 1 - exp(-delta * 22))
		if gone >= 0:
			goal = global_position + Vector3.UP * maxf(LONG * 2 * big - sunk, 0.1) + global_basis.x * (0.24 * big * sin(gone * 17) if angry and gone > 0.2 and down < 0 else 0.0)
			if down > 0.7:
				hide()
		now = goal if now == Vector3.INF else now.lerp(goal, 1 - exp(-delta * 22))
		var off := now - global_position
		off.y = maxf(off.y, 0.05)
		var way := off.normalized()
		var bend := global_basis.x * 0.8 + Vector3.UP * 0.55 - front * 0.15 # the elbow goes up and to the side
		bend = (bend - way * bend.dot(way)).normalized()
		var over := LONG * big - sunk # so much of the upper arm is out of the earth, and below 0 the elbow is under the earth
		var far := minf(maxf(off.length(), absf(over - LONG * big) + 0.02), over + LONG * big)
		var share := clampf((over * over + far * far - LONG * LONG * big * big) / (2 * (over if absf(over) > 0.01 else 0.01) * far), -1, 1)
		share = clampf(1 - over / big * 1.2, share, 1) # the elbow never bends down into the earth
		far = over * share + sqrt(LONG * LONG * big * big - over * over * (1 - share * share))
		var first := way * share + bend * sqrt(1 - share * share)
		var elbow := global_position + first * over
		var hand := global_position + way * far
		Arena.stretch_out(upper, elbow - first * (LONG + 0.2) * big, elbow)
		Arena.stretch_out(fore, hand, elbow)
		for limb: Node3D in [upper, fore]:
			limb.scale *= Vector3(big, big, 1)
		var ahead := (hand - elbow).normalized()
		fist.global_transform = Transform3D(Basis.looking_at(ahead, front if absf(ahead.y) > 0.9 else Vector3.UP).scaled(Vector3.ONE * big), hand)
		ahead = (ahead * 0.4 + front).normalized() # the open palm lies nearly flat, and shows the player what the palm wants
		open.global_transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), hand)

# --- The stone ---

const ROWS := [[1.1, 0.06], [1.12, -0.05], [1.12, 0.1], [1.1, -0.03], [1.04, 0.08], [0.86, -0.07], [0.54, 0.02]] # from below: how wide each part of the stone is, and where the stone will crack
const HIGH := 0.25 # of each part

# Both halves of the stone, each a node with the outer lower corner as the middle, so that a half falls over that corner.
static func halves(on_: Node3D) -> Array:
	var all := []
	for side: float in [-1.0, 1.0]:
		var half := Node3D.new()
		half.position.x = side * 0.56
		var parts := []
		for k in ROWS.size():
			var out: float = ROWS[k][0] / 2 * side
			var into: float = ROWS[k][1]
			parts.append([Vector3((out + into) / 2 - half.position.x, (k + 0.5) * HIGH, 0), Vector3(absf(out - into), HIGH, 0.25 - 0.012 * (k % 2)), Color(["585f5b", "5f6661", "545b57"][(k + int(side > 0)) % 3])])
			if k % 3 == 1: # moss on the edge, and the rain of many years
				parts.append([Vector3(out * 0.97 - half.position.x, (k + 0.3) * HIGH, 0.02), Vector3(0.09, 0.13, 0.24), Color("4a5236")])
			if k < 6 and ROWS[k + 1][0] < ROWS[k][0]: # a carved edge on every step of the round top
				parts.append([Vector3((out + ROWS[k + 1][0] / 2 * side) / 2 - half.position.x, (k + 1) * HIGH + 0.012, 0), Vector3((ROWS[k][0] - ROWS[k + 1][0]) / 2 + 0.03, 0.03, 0.29), Color("757c76")])
		parts.append([Vector3(0.3 * side - half.position.x, 0.06, 0), Vector3(0.62, 0.12, 0.4), Color("4b524e")]) # the foot
		Arm.boxes(half, parts)
		on_.add_child(half)
		all.append(half)
	return all

func builds(stand: Shop) -> void:
	written.clear()
	halves(stand)
	Arena.hard(stand, [[Vector3(0, 0.87, 0), Vector3(1.12, 1.75, 0.25)]])
	var parts := []
	for k in 13: # the earth that the arm has pushed up
		var a := k * 2.4
		parts.append([Vector3(cos(a) * (0.1 + 0.022 * k), 0.03 + 0.09 * (1 - k / 13.0), 0.42 + sin(a) * (0.07 + 0.014 * k)), Vector3(0.17, 0.1 + 0.03 * (k % 3), 0.15), Color(EARTH[k % 3])])
	for k in 4: # and what others have lost
		parts.append([Vector3(-0.42 + 0.29 * k, 0.012, 0.5 + 0.1 * (k % 2)), Vector3(0.05, 0.014, 0.05), Color("c89a3c")])
	Arm.boxes(stand, parts)
	for die: Array in [[Vector3(-0.13, 1.84, 0.0), 0.5], [Vector3(0.12, 1.835, 0.02), -0.35]]: # two dice of bone: who sees the dice from afar knows what the stone wants
		var cube := Node3D.new()
		cube.position = die[0]
		cube.rotation.y = die[1]
		var dots := [[Vector3.ZERO, Vector3.ONE * 0.18, Color("d8cfb4")]]
		for at: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(0, 0)] if die[1] > 0 else [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(0, 0)]:
			dots.append([Vector3(at.x * 0.05, at.y * 0.05, 0.09), Vector3(0.032, 0.032, 0.008), Color("1a1512")])
			dots.append([Vector3(at.x * 0.05, 0.09, at.y * 0.05), Vector3(0.032, 0.008, 0.032), Color("1a1512")])
		Arm.boxes(cube, dots)
		stand.add_child(cube)
	for x: float in [-0.5, 0.47]: # candles that burn green
		stand.add_child(Arena.mesh_box(Vector3(0.06, 0.15, 0.06), Arena.matte(Color("cfc6ae")), Vector3(x, 0.075, 0.3)))
		stand.add_child(Arena.mesh_box(Vector3(0.028, 0.065, 0.028), Arena.glow(Color("8dff4a"), 5), Vector3(x, 0.185, 0.3)))
	stand.shown = Arm.new()
	stand.shown.position = Vector3(0.0, 0, 0.46)
	stand.add_child(stand.shown)
	var bet: Dictionary = ALL[stand.item]
	for line: Array in [["name", bet.name, 1.3, 0.0037, Color("f0e8d0")], ["what", words(stand.item, needs(arena, stand.item, arena.wave + 1)), 1.03, 0.0024, Color("d8d0b8")], ["stake", "", 0.77, 0.005, Color("ffc860")], ["prize", "against one more coffin", 0.6, 0.0022, Color("d8d0b8")]]:
		var text := stand.label(line[1], line[4], Vector3(0, line[2], 0.14), true)
		text.name = line[0]
		text.pixel_size = line[3]
		text.width = 0.94 / line[3]
		text.line_spacing = -10
		if line[0] in ["stake", "prize"]:
			written.append(text)
	stand.light(Color("c8ff9a"), Vector3(0, 1.3, 1.1))

# What is written on the stone follows the player's money and the player's guns, until the bet is on.
func reads() -> void:
	if written.size() < 2 or not written.all(is_instance_valid): # the mason takes an old floor apart bit by bit, and the writing goes before the stone
		return
	var is_on: bool = on.get("stage", "") == "waits"
	written[0].text = "$%d" % (on.stake if is_on else stake(arena))
	written[1].text = "the bet is on" if is_on else "against one more coffin"

# --- Won or lost: the stone comes to the player ---

func shows(how: String, at: Vector3, turn: float, distant_catch := false) -> void:
	var s := Scene.new()
	s.distant_catch = distant_catch
	s.arena = arena
	s.how = how
	if how == "won":
		s.parts = halves(s.stone)
	s.position = at
	s.rotation.y = turn
	arena.game.add_child(s)

class Scene extends Node3D:
	var arena: Node3D
	var distant_catch := false
	var how := ""
	var t := 0.0
	var done := 0
	var arm := Arm.new()
	var stone := Node3D.new()
	var parts := []
	var crack := []
	var money := Node3D.new()

	func _ready() -> void:
		add_child(Arena.lamp_of(Color("b8ff8a") if how == "won" else Color("ff7a4a"), 4.4, 1.6, Vector3(0, 1.4, 0.9)))
		for part: Node3D in [arm, stone, money]:
			add_child(part)
		money.hide()
		arm.big = 1.75 if how == "lost" else 1.0
		arm.sunk = 3.0 # the arm shoots up out of the earth
		var earth := []
		for k in 15: # what the arm or the stone has pushed up
			var a := k * 2.4
			earth.append([Vector3(cos(a) * (0.12 + 0.045 * k), 0.02 + 0.13 * (1 - k / 15.0), sin(a) * (0.1 + 0.03 * k)), Vector3(0.24, 0.14 + 0.04 * (k % 3), 0.2), Color(EARTH[k % 3])])
		Arm.boxes(self, earth)
		arm.takes(how == "lost")
		if how == "won":
			arm.gone = -1.0
			arm.position.z = -0.05
			arm.to = global_position + Vector3.DOWN
			stone.position.y = -2.1
			for k in ROWS.size(): # light shows where the stone is about to break
				var line := Arena.mesh_box(Vector3(0.022, HIGH, 0.27), Arena.glow(Color("c8ff8a"), 4), Vector3(ROWS[k][1], (k + 0.5) * HIGH, 0))
				line.hide()
				stone.add_child(line)
				crack.append(line)
			for b: Node in arm.money.get_children():
				money.add_child(b.duplicate())
		arena.only_here(arena.dig.bind(global_position, 1.3))
		arena.play("stone_up" if how == "won" else "lost_hand", global_position)

	func _process(delta: float) -> void:
		t += delta
		if how == "lost":
			loses()
		else:
			wins(delta)

	# Once, at that second.
	func at(n: int, secs: float) -> bool:
		if done != n or t < secs:
			return false
		done += 1
		return true

	# The hand shoots up with the money, shakes the money before the player's eyes, and pulls the money under.
	func loses() -> void:
		if at(0, 0.35):
			arena.play("mock_coins", global_position + Vector3.UP)
		elif at(1, 1.32):
			arena.only_here(arena.dig.bind(global_position, 1.0))
			arena.play("bet_lost", global_position)
			arena.only_here(arena.burst.bind(global_position + Vector3.UP * 0.3, Color("9ab97e"), 14, 0.06))
			if arena.player.position.distance_to(global_position) < 9:
				arena.player.rattle(0.35)
		elif t > 2.4:
			queue_free()

	# The stone breaks out of the floor, light runs up the crack, both halves fall apart, and the hand between the halves throws the money back.
	func wins(delta: float) -> void:
		var up := clampf(t / 0.4, 0, 1)
		stone.position = Vector3(0, -2.1 * pow(1 - up, 2), 0)
		if t > 0.6 and done < 1:
			if t - delta <= 0.6:
				arena.play("wager_split", global_position + Vector3.UP)
			for k in crack.size():
				crack[k].visible = t > 0.6 + k * 0.07
			stone.position.x = randf_range(-1, 1) * 0.02 * (t - 0.6)
		if at(0, 1.2):
			arena.play("bet_won", global_position + Vector3.UP)
			for line: Node3D in crack:
				line.hide()
			for big: bool in [false, true]:
				var chips = arena.burst(global_position + Vector3.UP, Color("6b726c"), 14 if big else 60, 0.13 if big else 0.05)
				chips.fastest = 7
			arena.burst(global_position + Vector3.UP * 0.9, Color("c8ff8a"), 50)
			arm.to = global_position + global_basis * Vector3(0, 1.22, -0.35)
		if t > 1.2: # each half falls over the outer corner and sinks into the earth
			var fell := t - 1.2
			for i in 2:
				parts[i].rotation.z = minf(2.1 * fell * fell + 0.35 * fell, PI / 2) * (1 if i == 0 else -1)
				parts[i].position.y = 0.125 * smoothstep(0.2, 0.8, fell) - maxf(fell - 1.6, 0) * 0.35
		if at(1, 1.95):
			arena.play("bet_slabs", global_position)
			arm.to = global_position + global_basis * Vector3(0, 0.95, 0.6)
			money.global_transform = arm.fist.global_transform
			arm.money.hide()
			money.show()
		if done >= 2 and money.visible: # in a high arc into the player's hands
			var u := (t - 1.95) / 0.6
			var goal: Vector3 = arena.player.camera.global_position + Vector3.DOWN * 0.35
			money.global_position = money.global_position.lerp(goal, clampf(delta / maxf(0.6 * (1 - u), 0.001), 0, 1)) + Vector3.UP * 2.6 * delta * cos(PI * clampf(u, 0, 1))
			money.rotate_object_local(Vector3.RIGHT, delta * 14)
			if u >= 0.95:
				money.hide()
				arena.play("wad_catch", global_position + Vector3.UP if distant_catch else null)
		if at(2, 2.5):
			arm.takes(false)
		elif t > 4.1:
			queue_free()

# --- On the display ---

# A small gravestone under the player's money: how many are done, or how much time is left, and cracks that grow while the player is about to break the bet.
func paint(hud: Node) -> void:
	if not on:
		return
	var over: float = 0.0 if on.stage in ["waits", "runs"] else on.t
	var fade := 1.0 - clampf((over - 4.5) / 1.0, 0, 1) if on.stage == "lost" else 1.0
	if fade <= 0:
		return
	var trial: Rect2 = hud.signs.there.get("trial", Rect2(0, 0, 0, 66))
	var at := Vector2(22, trial.end.y + 10)
	var bad: float = on.risk
	var tone := Color("8b938c").lerp(Color("c23a24"), bad).lerp(Color("c8ff8a"), float(on.stage == "won") * 0.8 + 0.5 * on.beat)
	var drop := 60 * pow(maxf(over - 0.7, 0), 2) if on.stage == "lost" else 0.0 # the lost stone breaks, and the halves fall
	var shake := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 2.5 * bad * float(on.stage == "runs")
	for side: float in [-1.0, 1.0]:
		var mid := at + shake + Vector2(20 + side * (drop * 0.12 if on.stage == "lost" else 0.0), drop)
		var shape := PackedVector2Array([mid + Vector2(2, 0), mid + Vector2(-3, 14), mid + Vector2(3, 27), mid + Vector2(-1, 46), mid + Vector2(side * 20, 46), mid + Vector2(side * 20, 11), mid + Vector2(side * 14, 3)])
		hud.ink.draw_colored_polygon(shape, Color(tone.darkened(0.12 if side < 0 else 0.0), 0.92 * fade))
	if bad > 0.05:
		hud.ink.draw_polyline(PackedVector2Array([at + shake + Vector2(22, 0), at + shake + Vector2(17, 14), at + shake + Vector2(23, 27), at + shake + Vector2(19, 46)]).slice(0, 2 + int(bad * 2.01)), Color(0.05, 0.03, 0.03, fade), 2.5)
	var number := "" if on.stage != "runs" else str(ceili(on.left)) if on.id == "clock" and on.done else str(on.need - on.done) if on.need else ""
	if number:
		hud.text(at + shake + Vector2(20, 34), number, 24, Color("15110e"), 0, hud.heavy, 0)
	var wide: float = hud.text(at + Vector2(50, 19), ALL[on.id].name, 17, Color(hud.BONE, fade), -1, hud.plain, 5)
	wide = maxf(wide, hud.text(at + Vector2(50, 39), stands(), 14, Color(hud.AMBER if on.stage != "lost" else Color("ff5a3c"), fade), -1, hud.plain, 5))
	hud.signs.takes("bet", Rect2(at - Vector2(2, 2), Vector2(56 + wide, 52)))

func stands() -> String:
	match on.stage:
		"waits": return "$%d on the next floor" % on.stake if arena.wave < on.floor else "counts in %d" % ceili(BREATH - on.t)
		"won": return "won: one more coffin"
		"lost": return "lost: the stone keeps $%d" % on.stake
	return "$%d, %s" % [on.stake, "%d of %d" % [on.done, on.need] if on.need else "hold out"]
