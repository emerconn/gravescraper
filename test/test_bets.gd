extends "res://test/test_fps.gd"
# Bets with the dead: which bets the stone offers, how each bet is broken and won, and what the player gets.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_bets.gd -- bets

const Bets := preload("res://game/bets.gd")

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["bets"]: await bets()
		_: check(false, "pass bets after --")
	await finish()

# A bet that counts from now on, on the floor the player is on.
func runs(a, id: String) -> void:
	a.cash = 1000
	a.bets.begins(id, a.wave)
	a.bets.on.t = a.bets.BREATH
	await frames(3)

func bets() -> void:
	var a: Node3D = await on_the_range()
	var p = a.player
	var b = a.bets
	p.guns.assign([a.Guns.make("pistol"), a.Guns.make("rifle")])
	p.loadout.equip(0)
	await offers(a, p)
	p.god = false

	# Every bet that forbids something is lost by exactly what the stone forbids.
	var breaks := {
		dry = func() -> void: p.reloading = 1.0,
		hand = func() -> void: p.weapon().ammo -= 1,
		clean = func() -> void: p.hurt(5, p.position + Vector3.BACK),
		one = func() -> void: p.loadout.equip(1 - p.slot),
		feet = func() -> void: p.dodging = 0.2,
		clock = func() -> void:
			b.did("clock")
			b.on.left = 0.01,
	}
	for id: String in breaks:
		stand_at(a, p, Vector3(18, 0, 12))
		p.loadout.equip(0)
		p.reloading = 0.0
		p.weapon().ammo = 5
		await runs(a, id)
		var fine: bool = b.on.stage == "runs" and a.cash == 1000 - b.on.stake
		await frames(20)
		fine = fine and b.on.stage == "runs"
		breaks[id].call()
		await frames(3)
		p.reloading = 0.0
		check(fine and b.on.stage == "lost" and a.cash == 1000 - b.on.stake, "%s: the bet holds until the player breaks the bet, and the stone keeps the money (%s, $%d)" % [b.ALL[id].name, b.on.stage, a.cash])

	# Standing still is allowed for a while, and the cracks on the display grow
	stand_at(a, p, Vector3(18, 0, 12))
	await runs(a, "still")
	await frames(90)
	var half: float = b.on.risk
	var kept: bool = b.on.stage == "runs"
	await frames(120)
	check(kept and half > 0.3 and half < 0.7 and b.on.stage == "lost", "NEVER STAND STILL gives the player three seconds (%.2f after half of the time, then %s)" % [half, b.on.stage])

	# An empty gun isn't loaded behind the player's back
	stand_at(a, p, Vector3(18, 0, 12))
	p.loadout.equip(0)
	await runs(a, "dry")
	p.weapon().ammo = 0
	await frames(60)
	check(b.on.stage == "runs" and p.reloading <= 0, "NO RELOADING: an empty gun stays empty until the player presses R")
	b.on = {}
	await frames(5)
	check(p.reloading > 0, "and without a bet an empty gun is loaded as ever")
	p.reloading = 0.0
	p.weapon().ammo = 5
	await wins(a, p)
	await stone(a, p)
	a.free()

func offers(a, p) -> void:
	var seen := {}
	var twice := []
	var last := ""
	for n in range(3, 40):
		var id: String = a.Bets.offer(a, n)
		if id == last:
			twice.append(n)
		last = id
		seen[id] = true
		if a.Bets.ALL[id].has("many") and a.Bets.needs(a, id, n) < 2 or not a.Bets.possible(a, id, n):
			check(false, "the player can win %s on floor %d" % [id, n])
	check(seen.size() >= 10 and twice.is_empty(), "the stones offer %d different bets, and never one twice in a row %s" % [seen.size(), twice])
	var two: Array = p.guns.duplicate()
	p.guns.assign([a.Guns.make("scythe")])
	var bad := range(3, 40).filter(func(n: int) -> bool: return a.Bets.offer(a, n) in ["dry", "hand", "heads", "hip", "one"])
	check(bad.is_empty(), "a player with only a scythe is offered no bet about bullets %s" % [bad])
	p.guns.assign(two)

func wins(a, p) -> void:
	var b = a.bets
	# By killing
	stand_at(a, p, Vector3(18, 0, 12))
	await runs(a, "close")
	b.on.need = 2
	var far = dummy(a, p.position + Vector3(0, 0, 9))
	var near_by = dummy(a, p.position + Vector3(0, 0, 1.6))
	await frames(3)
	a.slay(far)
	await frames(3)
	var only_near: bool = b.on.done == 0
	a.slay(near_by)
	await frames(3)
	only_near = only_near and b.on.done == 1
	var other = dummy(a, p.position + Vector3(0.4, 0, 1.6))
	await frames(3)
	a.untold(a.slay.bind(other))
	await frames(3)
	check(only_near and b.on.done == 1, "EYE TO EYE counts who dies close to the player, and no enemy that a friend has killed (%d)" % b.on.done)
	var had: int = a.cash
	b.did("close")
	check(b.on.stage == "won" and a.cash == had + b.on.stake, "the money comes back as soon as the bet is won ($%d)" % a.cash)
	await frames(20)
	var shows: Array = a.game.get_children().filter(func(n: Node) -> bool: return n is Bets.Scene and n.how == "won")
	check(shows.size() == 1 and a.is_roof(shows[0].position) and shows[0].position.distance_to(p.position) > 1.5, "the stone breaks out of the floor before the player %s" % [shows])
	await frames(300)
	check(a.game.get_children().all(func(n: Node) -> bool: return not n is Bets.Scene), "and is gone some seconds later")
	# By throwing an enemy off, once for each enemy
	await runs(a, "edge")
	b.on.need = 5
	var over = dummy(a, p.position + Vector3(3, 0, 0))
	await frames(2)
	for k in 3:
		a.debt.over(over)
	check(b.on.done == 1, "A LONG WAY DOWN counts every enemy once (%d)" % b.on.done)
	clear(a)
	# What friends say is checked
	for v: Array in [[], ["won"], ["won", Vector3.ZERO, "x"], ["lots", Vector3.ZERO, 0.0], [3, Vector3.ZERO, 0.0]]:
		b.hear(v)
	await frames(2)
	check(a.game.get_children().all(func(n: Node) -> bool: return not n is Bets.Scene), "nonsense from the line shows nothing")
	b.hear(["lost", p.position + Vector3(0, 0, 4), 0.0])
	await frames(2)
	check(a.game.get_children().any(func(n: Node) -> bool: return n is Bets.Scene) and b.on.stage == "runs", "a friend's stone shows, and says nothing about the player's bet")
	b.on = {}

# From one floor to the next: the stand by the stairs, the hand, and one coffin more.
func stone(a, p) -> void:
	var b = a.bets
	p.god = true
	a.tower_seed = no_derrick(a, 3)
	a.Floors.picked.clear()
	a.go_to_floor(3)
	a.to_spawn = 0
	a.timer = INF
	over_at_once(a)
	await frames(200)
	var stands := get_nodes_in_group("shops").filter(func(s): return s.kind == "bet" and s.get_parent() == a.level)
	check(stands.size() == 1, "one stone with a bet stands by the stairs (%d)" % stands.size())
	if stands.size() != 1:
		return
	var st = stands[0]
	check(a.map.get(a.cell_of(st.position)) == "." and not a.stairwell(3).grow(1.0).has_point(Vector2(st.position.x, st.position.z)) and get_nodes_in_group("shops").all(func(s): return s == st or s.position.distance_to(st.position) > 1.5), "with room around the stone, and not on the stairs")
	p.position = st.to_global(Vector3(0, 0.05, 1.5))
	p.velocity = Vector3.ZERO
	p.look_at(Vector3(st.global_position.x, p.position.y, st.global_position.z))
	a.cash = 40
	await frames(3)
	check(a.shop == st and "want to see" in st.prompt(), "without money there is no bet: %s" % st.prompt())
	a.cash = 3000
	await frames(3)
	check(st.get_node("stake").text == "$1000" and st.prompt().begins_with("[F]"), "the stone wants a third of the player's money (%s)" % st.get_node("stake").text)
	st.use()
	await frames(20)
	check(a.cash == 2000 and b.on.id == st.item and p.limbs.place == b.grip, "the player shakes the dead hand, and the money is gone")
	await frames(90)
	check(not p.limbs.place.is_valid() and "is on" in st.prompt() and b.on.stage == "waits", "the hand lets go, and nobody can bet twice: %s" % st.prompt())
	for part: Node in st.get_children(): # as the mason takes a floor apart: the stone still stands, without the writing and the arm
		part.free()
	b.shaking = {stand = st, t = 0.0, given = false}
	await frames(5)
	check(b.shaking.is_empty(), "a stone that is taken apart harms nobody")
	# Up, and the bet is won when the floor is over
	b.on.merge({id = "clean", need = 0}, true)
	a.go_to_floor(4)
	a.to_spawn = 0
	a.timer = INF
	await frames(60)
	check(b.on.stage == "waits", "on the new floor the player gets some seconds first")
	await frames(60 * 7)
	check(b.on.stage == "runs", "and then the bet counts")
	over_at_once(a)
	if a.goal:
		a.goal.finish(true)
	await frames(30)
	check(b.on.stage == "won" and a.yard.picks == 2, "the floor is over without a blow: one coffin more (%s, %d coffins)" % [b.on.get("stage"), a.yard.picks])
	# What isn't done when the floor ends is lost, and a floor that goes by without an end costs nothing
	b.begins("heads", a.wave)
	b.on.t = b.BREATH
	await frames(3)
	check(b.settles() == 0 and b.on.stage == "lost", "a bet that isn't done at the end of the floor is lost")
	a.cash = 1000
	b.begins("heads", a.wave - 1)
	await frames(3)
	check(b.on.is_empty() and a.cash == 1000, "and a bet for a floor that is long gone gives the money back")
