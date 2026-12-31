extends RefCounted
# What the headstones in the lobby tell about a player's last climb (lobby.gd): the highest floor, the best shot, and the stupidest death. Counted while the
# player climbs, kept in the settings file, and sent to friends as three numbers, so no friend's computer can put words on a headstone.

const DEATHS := ["", "EATEN BY THE SLOWEST ONE", "NOT FAST ENOUGH", "SWALLOWED ACID", "HUGGED A HOST", "FOLLOWED A PRIEST", "MET THE FLOCK OF FOUR", "ARGUED WITH A BRUTE", "KISSED A PARASITE", "HIT BY A STATUE",
	"WENT TO A FUNERAL", "THE TOWER FELL ON TOP", "NOBODY WAS NEAR", "STOOD UNDER A BALLOON", "KILLED BY A BIRD", "FORGOT THE EDGE", "STOOD UNDER THE NEXT FLOOR", "FED THE WORM", "RODE THE BOMB HOME"] # the further down, the more stupid: of several falls in one climb the most stupid counts
const BY := {walker = 1, runner = 2, spitter = 3, host = 4, summoner = 5, necromancer = 5, wheel = 6, brute = 7, leech = 8, gargoyle = 9, boss = 10, hurler = 10, tailor = 10, climber = 10, heap = 10, floater = 13, crow = 14}
const BURIED := 11
const ALONE := 12
const EDGE := 15
const CRUSHED := 16
const EATEN := 17
const RODE := 18
const NEAR := 3.2 # metres from where a blow came to the enemy who struck the blow
const MOST := {floor = 9999, far = 5000} # nobody climbs higher, and no shot goes further (in tenths of a metre)

static var floor_now := 0
static var far := 0 # tenths of a metre
static var death := 0
static var hit_by := 0 # who struck the player last

static func begins() -> void:
	floor_now = 0
	far = 0
	death = 0
	hit_by = 0

# An enemy has died by this player's hand. Only shots count: a shot is a moment old at most.
static func kills(arena: Node3D, e: Node3D) -> void:
	if arena.player.limbs.quiet < 0.3 and e.global_position.y > arena.player.global_position.y - 9:
		far = maxi(far, mini(roundi(e.global_position.distance_to(arena.player.global_position) * 10), MOST.far))

# A blow from there has hit the player.
static func hurts(arena: Node3D, from: Vector3) -> void:
	hit_by = ALONE
	var least := NEAR
	for e: Node3D in arena.get_tree().get_nodes_in_group("enemies"):
		var off := e.global_position.distance_to(from)
		if off < least:
			least = off
			hit_by = BY.get(e.kind, ALONE)

# The player is down, or dead.
static func falls(arena: Node3D) -> void:
	var p = arena.player
	var how := RODE if p.holds.has("rodeo") else BURIED if arena.collapse and arena.collapse.how == "buried" else EDGE if p.edge.how == "falls" or p.last.how == "falls" or p.suit and p.suit.over.falls() else hit_by
	death = maxi(death, how if not arena.collapse or arena.collapse.how != "out" else 0)

static func ends(arena: Node3D) -> void:
	falls(arena)
	floor_now = maxi(floor_now, arena.wave)
	arena.Nails.ends(arena)
	if DisplayServer.get_name() == "headless" or arena.Trials.helps(): # no test and no console writes on the player's headstone
		return
	arena.hud.config.set_value("last", "climb", [floor_now, far, death])
	arena.hud.config.set_value("last", "tower", arena.tower_seed)
	arena.hud.Settings.saves()

# The three numbers of the last climb.
static func last(arena: Node3D) -> Array:
	if floor_now > 0 and arena.over:
		return [floor_now, far, death]
	var kept: Variant = arena.hud.config.get_value("last", "climb", []) # the player may have changed the file by hand
	return kept if kept is Array and kept.size() == 3 and kept.all(func(n: Variant) -> bool: return n is int) else [floor_now, far, death]

# As lines for the headstone. "" for what there is nothing to say about.
static func says(of: Array) -> Array:
	if of[0] <= 0:
		return ["NEVER CLIMBED", "YET", ""]
	return ["REACHED FLOOR %d" % mini(of[0], MOST.floor), "BEST SHOT %d M" % roundi(mini(of[1], MOST.far) / 10.0) if of[1] > 0 else "NEVER HIT ANYTHING", DEATHS[clampi(of[2], 0, DEATHS.size() - 1)]]
