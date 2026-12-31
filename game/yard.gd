extends RefCounted
# The yard in front of the stairs at the end of a floor: the coffins like an altar, the stands beside the way to the steps, and which floor comes next.

const Arena := preload("res://game/arena.gd")
const Player := preload("res://game/player.gd")
const Floors := preload("res://game/floors.gd")
const Shop := preload("res://game/shop.gd")
const Perks := preload("res://game/perks.gd")
const Nails := preload("res://game/nails.gd")
const Guns := preload("res://game/guns.gd")
const Gore := preload("res://game/gore.gd")
const Mason := preload("res://game/mason.gd")
const Memory := preload("res://game/memory.gd")
const Toll := preload("res://game/toll.gd")
const Target := preload("res://game/target.gd")
const Bets := preload("res://game/bets.gd")

const ALTAR := Vector2(0.5, 5.2) # where the middle coffin stands: metres beside the way to the steps, and in front of the first step. Coffins, shovel, pocket item and sodas stand in front of the stairs in an arc and face the stairs (the user), and the stairs' corner and the stands along the side of the stairs close the yard

var arena: Arena
var coffins: Array[Shop] = []
var market: Array[Array] = [] # stands that are still to come up by the stairs
var picks := 0 # coffins you may still take
var deals := 0 # how often this floor's were dealt
var wants_lift := false # by the console
var missed := 0 # coffins more for floors that the lift went past (lift.gd)

func _init(from: Arena) -> void:
	arena = from

# The way to the steps is open, with a headstone for each next floor right at the two corners of the first step, like gateposts. In front of the stairs, facing
# the steps in an arc, stand the coffins, close together like an altar, with the shovel leaning against the last one, and then what's for your pockets and
# the sodas. The other stands are along the side of the stairs.
# left: how many you hadn't taken yet when you fell from here.
func open_market(left := -1) -> void:
	picks = (2 if arena.wave % Arena.BOSS_EVERY == 0 else 1) + int(arena.twist() == "restless") + 2 * int(arena.twist() == "charity") + int(arena.rush.won) + arena.bets.settles() + int(arena.bowels != null and arena.bowels.dead >= 0) + missed if left < 0 else left
	if left < 0:
		missed = 0
	deals = 0
	coffins.clear()
	if picks:
		deal_coffins()
	market.clear()
	if arena.slab and arena.slab.is_down(): # the stands are under the slab, and there's only room for the coffins
		return
	var rng := Arena.seeded(hash("%d/%d/market" % [arena.tower_seed, arena.wave]))
	var stands := ["gun", "ammo", "heal", "bench"]
	if not Floors.one_way(arena.wave + 1, arena.tower_seed) and not arena.memory.note(arena.wave + 1): # there's only one way to a boss, or back to a floor you've been on
		arena.mason.due = Mason.AHEAD
		for i in 2:
			market.append(["way", ["", "other"][i]] + before_stairs(2.8 * (i * 2 - 1), 0.7, 0.35 * (i * 2 - 1)) + [0.7 + i * 0.2])
	for i in stands.size():
		market.append([stands[i], Nails.inherits(arena.wave, Guns.for_floor(arena.wave + 1, rng)) if stands[i] == "gun" else "", arena.by_stairs(2.3, -1.5 - i * 2.2), PI / 2 * signf(arena.by_stairs(1, 0).x - arena.by_stairs(0, 0).x), 1.0 + i * 0.15])
	if picks:
		market.append(["redeal", ""] + beside_stairs(ALTAR.x + 2.35, ALTAR.y - 0.45, 0.3) + [1.4])
	if arena.wave >= Bets.FROM and not Floors.one_way(arena.wave + 1, arena.tower_seed) and not arena.memory.note(arena.wave + 1): # at the other end of the coffins, looking at the same place
		market.append(["bet", Bets.offer(arena, arena.wave + 1)] + beside_stairs(ALTAR.x - 3.35, ALTAR.y - 1.25, -0.75) + [1.3])
	market.append(["kit", Player.Kit.for_floor(arena.wave, rng)] + beside_stairs(ALTAR.x + 4.4, ALTAR.y - 0.5, 0.25) + [1.5])
	if arena.wave in Player.Kit.UNLOCKS:
		arena.get_tree().create_timer(3.4, false).timeout.connect(says_new.bind(arena.wave)) # once the floor's own announcement has been read
	market.append(["soda", ""] + beside_stairs(ALTAR.x + 6.8, ALTAR.y - 1.5, 0.6) + [1.65])
	if arena.wave % Arena.BOSS_EVERY == 0:
		Toll.hang(arena)
		arena.Lift.comes(arena)
		if arena.lift:
			arena.lift.asked = wants_lift
		wants_lift = false
	var bench: Array = market.filter(func(m: Array) -> bool: return m[0] == "bench")[0]
	Target.stands(arena, bench[2], bench[3])
	while Gore.at_once and market:
		set_up_stand()

# No function without a name here: such a function would keep the yard, and the timer goes on when the game starts over.
func says_new(from: int) -> void:
	if arena.next and arena.wave == from: # the player may have fallen to another floor meanwhile
		arena.hud.announce("NEW: %s\n%s" % [Player.Kit.ALL[Player.Kit.UNLOCKS[from]].name, "the first one is free"])

# One stand each frame, because all stands at once are too much for one frame. The stands are still deep in the ground.
func set_up_stand() -> void:
	stand.callv(market.pop_front())

func stand(kind: String, item: String, at: Vector3, turn: float, delay: float) -> Shop:
	var new_shop := Shop.new()
	new_shop.arena = arena
	new_shop.kind = kind
	new_shop.item = item
	new_shop.position = at
	new_shop.rotation.y = turn
	(arena.level if not arena.slab or not arena.slab.is_down() else arena.slab.pit).add_child(new_shop)
	new_shop.rise(delay)
	return new_shop

# The heart of THE BOWELS died after the floor was cleared.
func one_more() -> void:
	picks += 1
	if coffins.is_empty():
		deal_coffins()

func deal_coffins() -> void:
	var site := Mason.site_of(arena.level)
	for c: Variant in coffins + (site.coffins if site else []): # also the coffins that waited here since the player left
		if is_instance_valid(c):
			c.sink()
	if site:
		site.coffins.clear()
	coffins.clear()
	deals += 1
	var rng := Arena.seeded(hash("%d/%d/coffins %d" % [arena.tower_seed, arena.wave, deals]))
	var down: bool = arena.slab != null and arena.slab.is_down() # room for three
	var many := 3 + int(Nails.has("fourth") and not down)
	var dealt := Perks.deal(arena.player.perks + Nails.buried, many, rng)
	if dealt.size() < many: # everything else is buried
		Nails.buried.clear()
		dealt = Perks.deal(arena.player.perks, many, rng)
	for i in dealt.size():
		var four := dealt.size() > 3 # closer together, between the stone that bets and the shovel
		var off := (i - (dealt.size() - 1) / 2.0) * (1.0 if not four else 0.85)
		var place: Array = arena.slab.niche(off) if arena.slab and arena.slab.is_down() else beside_stairs(ALTAR.x + off * 1.42 - 0.45 * float(four), ALTAR.y - absf(off) * 0.42, off * 0.44) # the outer coffins look at the same place as the middle coffin
		var at: Vector3 = place[0]
		coffins.append(stand("coffin", dealt[i], at, place[1], 0.5 + i * 0.3 if deals == 1 else 0.9 + i * 0.15))
		arena.grid.set_point_solid(arena.cell_of(at))

func coffin_taken(c: Shop) -> void:
	picks -= 1
	coffins.erase(c)
	c.sink(0.6)
	if picks == 0:
		arena.memory.turned_down = coffins.map(Memory.what_stands)
		if Nails.has("peace"):
			Nails.buried.append_array(coffins.map(func(other: Shop) -> String: return other.item))
		for other in coffins:
			other.sink(0.2)
		coffins.clear()

# A stand in front of the stairs, looking at a player who comes: [where, how the stand is turned]. turned: that much more towards the way to the steps.
func before_stairs(aside: float, out: float, turned := 0.0) -> Array:
	return [arena.by_stairs(aside, out), (0.0 if Arena.stairs_of(arena.wave).up < 0 else PI) - turned]

# The same beside the way, but with the front to the rest of the floor, where the player comes from (the user: coffins, pocket items and the soda
# machine once showed the player the backs).
func beside_stairs(aside: float, out: float, turned := 0.0) -> Array:
	return [arena.by_stairs(aside, out), (PI if Arena.stairs_of(arena.wave).up < 0 else 0.0) + turned]
