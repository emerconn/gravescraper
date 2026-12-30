extends "res://test/test_chaos.gd"
# The fallen skyscraper (bridge.gd) in the middle of everything else: the bot of the chaos suite, on the floor with the bridge, mostly on the bridge.
#   -- crossing        three towers, for scripts/test.sh
#   -- crossing 7      one tower. After changing the bridge run a dozen
# docker run --rm -v "$PWD":/game godot-arm --headless --fixed-fps 60 --script test/test_crossing.gd -- crossing 7

const TOWERS := [3, 11, 24]
var fell_for := {} # who falls below the floor, and since when
var down := false # whether the tower has fallen into the street in this run
var stuck_for := {} # who stands on the bridge without getting anywhere: where, and since when

func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	Trials.file = "user://trials_of_crossing.cfg"
	Settings.path = "user://settings_of_crossing.cfg"
	for which: int in TOWERS if args.size() < 2 else args.slice(1).map(func(s: String) -> int: return int(s)):
		await crossing(which)
	await finish()

func crossing(which: int) -> void:
	who = which
	wrongs = {}
	down = false
	r.seed = which
	seed(which)
	await separate_game()
	dress_up()
	await steps(20)
	order("bridge")
	var secs := r.randi_range(16, 60)
	for part in secs / 4:
		if is_instance_valid(a) and not a.over:
			puts()
		await mayhem(60 * 4)
		if not is_instance_valid(a):
			return
		watches()
	if there():
		order("bridge") # and the bridge gives
	for part in 4:
		await mayhem(60 * 3)
		watches()
	if r.randf() < 0.5 and not a.over and not a.collapse: # the player goes one floor down and up again
		order("back")
		await steps(60 * 3)
		stands_right()
	await settles()
	stands_right()
	print("CROSSING %d: floor %d, slowest %d ms, deaths %d, climbed %d, wrong %s" % [which, a.wave, slowest, deaths, climbed, wrongs])
	let_all_go()
	a.free()
	await steps(2)
	check(wrongs.is_empty(), "tower %d: after everything on the bridge the floor ends, and the player goes on %s" % [which, wrongs if wrongs else ""])

func there() -> Node3D:
	return a.goal.bridge if is_instance_valid(a) and a.goal and a.goal.bridge and not a.over else null

func dies() -> void:
	down = false # another tower
	await super()

# The player is on the bridge, or in the gap, more often than chance would have the player there.
func puts() -> void:
	var b := there()
	if not b:
		if r.randf() < 0.6 and not a.collapse and not dying():
			order("bridge")
		return
	if b.is_open() and not dying() and p.edge.how == "" and p.flight.how == "" and p.holds.now().is_empty() and not p.suit and r.randf() < 0.75:
		var z := r.randf_range(-3, 24)
		p.position = b.deep_in(z, r.randf_range(-3, 3), 0.15) if z > 0 else b.middle() + b.out * z + Vector3.UP * 0.05
		p.velocity = Vector3.ZERO
		note("put %.0f m into the bridge" % z)
	if r.randf() < 0.2:
		order("ride")
	elif r.randf() < 0.1:
		p.hook.has = true

# Nobody falls for ever, and nobody stands against a wall in the offices for ever. On a floor that the bot has tipped with the console nobody gets up the bridge, and no floor with a bridge leans in the real game.
func watches() -> void:
	if not is_instance_valid(a) or a.over or a.collapse:
		return
	var b := there()
	down = b.torn >= 0 if b else down
	for e in get_nodes_in_group("enemies"):
		var id: int = e.get_instance_id()
		if e.health > 0 and e.position.y < a.floor_y(maxi(a.wave, 1)) - 30 and not a.rig:
			fell_for[id] = fell_for.get(id, 0) + 1
			if fell_for[id] == 5:
				wrong("an enemy falls for ever", "%s at %s" % [e.kind, e.position])
		if b and b.is_open() and a.lean.far < 12 and e.health > 0 and e.parts.is_empty() and b.is_on_bridge(e.position) and e.frozen <= 0 and e.volts == null and e.rising <= 0 and e.held <= 0 and not e.clutch and e.kind in ["walker", "runner", "brute"]:
			var was: Array = stuck_for.get(id, [Vector3.INF, 0])
			stuck_for[id] = [e.position, was[1] + 1 if was[0].distance_to(e.position) < 0.7 else 0]
			if stuck_for[id][1] == 4 and p.position.distance_to(e.position) > 3 and not dying() and not p.edge.how and not p.suit:
				wrong("an enemy is stuck on the bridge", "%s at %s, the player at %s" % [e.kind, b.seen(e.position), b.seen(p.position)])
		else:
			stuck_for.erase(id)
	if p.position.y < a.floor_y(maxi(a.wave, 1)) - 60 and a.wave > 0 and not dying() and p.edge.how == "" and not p.suit and not a.rig:
		wrong("the player falls for ever", "%s" % p.position)

# The tower next door stands, or only the stump: never whole again after the fall.
func stands_right() -> void:
	if not is_instance_valid(a) or a.over or a.collapse or not a.goal and a.wave == 0:
		return
	var n: int = a.Goals.Bridge.floor_of(a.tower_seed)
	if not n:
		return
	var way: Vector2i = a.Goals.Bridge.find(a.Floors.generate(a.tower_seed, n)).way
	var tower: Dictionary = a.city.tops[a.city.beside[way]]
	var whole: bool = tower.foot.y > a.floor_y(n)
	var b := there()
	print("   the tower stands: ", whole, " (", tower.foot.y, " m), torn ", b.torn if b else -2.0, ", t ", b.t if b else -2.0, ", gone ", b.look.gone if b else false, ", floor with the bridge ", n, ", now ", a.wave)
	if whole and down and not (b and b.torn >= 0 and not b.look.gone): # the tower is still on the way down
		wrong("the tower is whole again after the fall")
