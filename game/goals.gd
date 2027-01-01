extends Node3D
# Floors that want something else from the player than killing every enemy (the user: "just the same shit over and over"). As long as
# the goal isn't done enemies never stop coming, and when the goal is done, every enemy still there dies at once, but for one: the power of the goal runs into that enemy, and
# that enemy is the last enemy (rush.gd). Goal floors breathe like any other floor: every step of the goal brings a tide as big as any out of the dark, each
# bigger than the one before.
#   power   a building without light. Start three generators: stand by each until the generator runs, and that part of the floor lights up
#   blowout on every floor with a derrick. Shut three valves until the pressure tears the derrick off the tower (valves.gd, derrick.gd), because the next floor can only
#           come down when the derrick is gone
#   drill   on a rig without a derrick. A player has to stay in the ring until the drill is through, and then the drill strikes oil
#   marked  three zombies wear a light the player can see from anywhere. Only the marked count, and the marked are worse than other zombies. Each comes in the
#           middle of a tide, and the next marked zombie only once the last is dead
# One goal node hangs on such a floor ("goal"), and arena.goal is the goal of the player's floor, or null. With friends, the player who leads keeps
# count and tells the rest.

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Rig := preload("res://game/rig.gd")
const Valves := preload("res://game/valves.gd")
const Bridge := preload("res://game/bridge.gd")
const KINDS := {
	power = {name = "POWER CUT", tell = "pull the cords of the three generators"},
	blowout = {name = "BLOW THE RIG", tell = "shut the three red valves"}, # never by chance
	drill = {name = "HOLD THE DRILL", tell = "stay in the ring until the drill is through"},
	bridge = {name = "THE FALLEN SKYSCRAPER", tell = "something is wrong with the tower next door"}, # once in a run (bridge.gd)
	marked = {name = "THE MARKED", tell = "only the three with the light count"},
}
const LATE := 16 # every type of floor has an objective that only fits there (jobs.gd), and from this floor on, where the types come again, a power cut or the marked take the place now and then,
const OFTEN := 0.2 # on that share of the floors, and never two in a row
const STEPS := {power = 2, drill = 3, marked = 3, blowout = 3, bridge = 1} # tides
const PULLS := 6 # at the cord of a generator until the generator runs
const LAST_PULLS := 3 # when you've come back in the dark, and that gives you so many seconds of light
const LAST := 6.5
const SPARK := 1.42 # metres over the floor, where the current jumps out of a generator that catches (shock.gd)
const WEAKER := 0.62 # the old generators have less left inside each time, or the player could hold all enemies up for ever
const NEAR := 1.7 # metres
const ASIDE := 70.0 # degrees to each side of the front, from where the player still reaches a wheel or a cord, and never from behind (the user, 2026-12-30)
const CORD := Vector3(-0.1, 1.02, 0.4) # where the cord comes out
const DRILLS := 42.0 # seconds in the ring
const RING := 3.4
const BITES := [0.03, 0.36, 0.7] # how far the drill is when a tide comes for the drill
const MARKS := 3
const TOUGH := 3.2 # times as much as other zombies of the same kind

var arena: Node3D
var kind := ""
var number := 0
var spots: Array[Vector3] = [] # of the generators, or the middle of the ring
var shares: Array[float] = []
var rested: Array[float] = [] # seconds since a player pulled at each generator
var heard: Array[float] = [] # how far each was a moment ago
var turns: Array[float] = [] # how fast the generator's wheel goes round
var rigs: Array[Node3D] = [] # what stands there
var lights: Array[OmniLight3D] = []
var marks := {} # tag: the light on the marked zombie
var gone := 0 # of the marked
var done := false
var old := false # done long ago, and you're back there in the dark
var burns: Array[float] = [] # and for how many seconds each generator still runs then
var spent: Array[int] = [] # and how often each generator already has
var ends := 0.0 # seconds since
var clock := 0.0
var told := 0.0
var next_kill := 0.0
var close := false # a player is at a generator
var bites := 0 # of the drill, that enemies have noticed
var purse := 0 # how many more enemies this floor pays for: as many as would have come without a job (issue 59)
var valves: Valves # on a floor with a derrick
var bridge: Bridge # on the floor where the tower next door falls
var spared := false # one enemy is left on purpose, or has been sent

# Which kind a floor has, or "".
static func of(tower: int, n: int) -> String:
	if n in Floors.picked and Floors.plan_of(tower, n) not in Rig.DERRICKS: # a floor the player chose has a twist already
		return "drill" if is_rig(tower, n) else ""
	return "blowout" if Floors.plan_of(tower, n) in Rig.DERRICKS else usual(tower, n)

# An oil rig without a derrick: the one type of floor whose own objective is an old goal.
static func is_rig(tower: int, n: int) -> bool:
	return n > 1 and n % Arena.BOSS_EVERY != 0 and Floors.shell(tower, n) == "rig" and Floors.theme(tower, n).name == "THE RIG"

# And what goal the floor would have, whatever the player chose.
static func usual(tower: int, n: int) -> String:
	if n < 3 or n % Arena.BOSS_EVERY == 0 or n == Floors.LIFT or Floors.hoisted(tower, n) or Floors.slabbed(tower, n) or Floors.falls(tower, n) or Floors.on_air(tower, n) or Floors.lives(tower, n) or Floors.splits(tower, n):
		return ""
	if Floors.usual_plan(tower, n) in Rig.DERRICKS:
		return "blowout"
	if is_rig(tower, n) and not Bridge.is_due(tower, n):
		return "drill"
	if n < 5:
		return "power" if n == 4 else ""
	if Bridge.is_due(tower, n):
		return "bridge"
	if n < 10 and Bridge.may_be(tower, n + 1): # the floor before that one has a bell
		return ""
	if n < LATE:
		return ""
	var rng := Arena.seeded(hash("%d/%d/goal" % [tower, n]))
	var good := ["power", "marked"] if Floors.shell(tower, n) == "inside" else ["marked"]
	return good[rng.randi() % good.size()] if rng.randf() < OFTEN and usual(tower, n - 1) in ["", "drill", "blowout"] else ""

func setup(from: Node3D, floor_number: int, plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	arena = from
	number = floor_number
	name = "goal"
	kind = of(arena.tower_seed, number)
	var rng := Arena.seeded(hash("%d/%d/goal spots" % [arena.tower_seed, number]))
	match kind:
		"power":
			for at: Vector2i in places(plan, taken, rng, 3):
				taken[at] = Vector2i.ZERO # nothing else goes there
				spots.append(arena.cell_center(at.x, at.y))
				var ways := Floors.WAYS.filter(func(way: Vector2i) -> bool: return plan.get(at + way, " ") == "." and at + way not in taken) # the cord comes out where the player can stand
				var way: Vector2i = ways[rng.randi() % ways.size()] if ways else Vector2i.DOWN
				generator(spots[-1], atan2(way.x, way.y))
		"blowout":
			valves = Valves.new()
			await valves.setup(self, plan, taken, rng, b)
		"bridge":
			bridge = Bridge.new()
			add_child(bridge)
			bridge.setup(self, plan, taken)
		"drill":
			var rig: Dictionary = arena.Rig.of(arena.tower_seed, number)
			var hole: Rect2i = rig.holes[0]
			var best := Vector2i.MAX
			var most := 0
			for at: Vector2i in plan: # the most open place beside the shaft
				if plan[at] != "." or Floors.kept_clear(at, number) or hole.grow(4).has_point(at) != true or at in taken:
					continue
				var free := 0
				for x in range(-2, 3):
					for y in range(-2, 3):
						free += int(plan.get(at + Vector2i(x, y), " ") in ".S") * (3 if maxi(absi(x), absi(y)) < 2 else 1)
				if Vector3i(at.x, 1, at.y) in rig.decks: # the player would stand over the ring on a walkway and wonder
					free -= 20
				if free > most or free == most and rng.randf() < 0.2:
					most = free
					best = at
			if best == Vector2i.MAX:
				best = Vector2i(hole.position.x - 1, hole.get_center().y)
			spots.append(arena.cell_center(best.x, best.y))
			ring(spots[0])
	shares.resize(MARKS + int(valves != null) if valves or not spots else spots.size()) # the last share of a blowout is the time until the derrick blows
	if bridge:
		shares.resize(Bridge.FLEE + 1)
	shares.fill(0.0)
	for each: Array in [rested, heard, turns]:
		each.resize(shares.size())
		each.fill(0.0)

# A floor the player has come back to (memory.gd): the goal was done long ago, so everything only stands there. In the dark there's a last cough of
# diesel in each generator: pull the cord often enough, and for some seconds there's light around the generator.
func is_over(dark: bool) -> void:
	name = "was_goal"
	done = true
	old = dark
	if valves:
		get_parent().get_node("rig").derrick.is_over(dark)
	for i in rigs.size():
		lights[i].hide()
		rigs[i].get_node("dial").material_override = arena.slate
		if kind == "power" and dark:
			rigs[i].get_node("handle").material_override = Arena.glow(Color("ffb040").darkened(0.5), 0.5)
			burns.append(0.0)
			spent.append(0)
		elif kind == "power":
			rigs[i].get_node("handle").material_override = arena.slate

func play_old(delta: float) -> void:
	for i in burns.size():
		if burns[i] <= 0:
			shares[i] = maxf(shares[i] - delta * 0.04, 0)
			turns[i] = move_toward(turns[i], 0.0, delta * 30)
		else:
			burns[i] -= delta
			if burns[i] <= 0.5 and burns[i] + delta > 0.5:
				arena.play("starved", to_global(spots[i]))
			if burns[i] > 0:
				var failing := 1.0 - smoothstep(0, 0.6, burns[i])
				arena.sounds.engine(rigs[i], "spent_motor", 0.93 + 0.05 * sin(burns[i] * 15) - failing * 0.54, -9 * failing)
			turns[i] = 24.0
			glimmers(i, 0.0 if burns[i] <= 0 or randf() > burns[i] * 1.4 else 1.0 if randf() > 0.08 else 0.35)
			if burns[i] <= 0:
				shares[i] = 0.0
				arena.hush(rigs[i].get_node_or_null("motor_spent_motor"))
				arena.play("fuel_cut", to_global(spots[i]))
				cough(rigs[i].to_global(Vector3(-0.62, 1.9, 0.2)))
		rigs[i].get_node("wheel").rotation.x += delta * turns[i]
		rigs[i].position = spots[i] + Vector3(randfn(0, 0.0006), 0, randfn(0, 0.0006)) * turns[i]

# A pull at an old generator. The pull is loud, and the dead hear the pull.
func sputters(i: int) -> void:
	var here := to_global(spots[i])
	shares[i] += 1.0 / LAST_PULLS + 0.05
	turns[i] = 26.0
	arena.play("rust_start", here, lerpf(0.71, 1.1, shares[i]))
	cough(rigs[i].to_global(Vector3(-0.62, 1.9, 0.2)))
	if arena.vigil:
		arena.vigil.noise(1)
	if shares[i] >= 0.99:
		if arena.coop:
			arena.coop.net.tell("catches", [number, i])
		catches(i)

# The generator goes for a moment, and the last current inside jumps out, weaker each time.
func catches(i: int) -> void:
	if i < 0 or i >= burns.size() or burns[i] > 0:
		return
	shares[i] = 1.0
	burns[i] = LAST
	arena.play("afterfire", to_global(spots[i]))
	arena.shock.discharge(to_global(spots[i]) + Vector3.UP * SPARK, maxf(arena.Shock.LASTS * 0.85 * pow(WEAKER, spent[i]), 0.8), 7.0)
	arena.player.kit.thrown_off(self, i)
	spent[i] += 1

func glimmers(i: int, much: float) -> void:
	lights[i].visible = much > 0
	lights[i].light_color = Color("ffd890")
	lights[i].light_energy = 4.5 * much
	lights[i].omni_range = 13
	for l: Dictionary in arena.shell.lamps if arena.shell else []:
		if l.cell in arena.shell.covered and to_global(spots[i]).distance_to(to_global(l.at)) < 13:
			l.on.visible = much > 0
			l.off.visible = much <= 0
			l.light.light_energy = 2.4 * much

# Free cells beside a wall, as far apart as the floor allows.
func places(plan: Dictionary, taken: Dictionary, rng: RandomNumberGenerator, many: int) -> Array[Vector2i]:
	var free := plan.keys().filter(func(at: Vector2i) -> bool:
		return plan[at] == "." and at not in taken and not Floors.kept_clear(at, number) and Floors.WAYS.any(func(way: Vector2i) -> bool:
			var side := Vector2i(way.y, way.x)
			return plan.get(at + way, " ") == "#" and [at + side, at - side, at - way, at - way + side, at - way - side].all(func(c: Vector2i) -> bool: return plan.get(c, " ") == "."))) # there's always a way around the generator
	if free.size() < many:
		free = plan.keys().filter(func(at: Vector2i) -> bool: return plan[at] == "." and at not in taken and not Floors.kept_clear(at, number))
	var found: Array[Vector2i] = []
	for i in many:
		var best: Vector2i = free[rng.randi() % free.size()]
		var most := -1.0
		for tries in 40:
			var at: Vector2i = free[rng.randi() % free.size()]
			var room := 99.0
			for other: Vector2i in found + [Arena.stairs_of(number).cells.get_center()]:
				room = minf(room, Vector2(other - at).length())
			if room > most:
				most = room
				best = at
		found.append(best)
	return found

# --- What stands there ---

func light(at: Vector3, color: Color, reach: float) -> OmniLight3D:
	var lamp := Arena.lamp_of(color, reach, 1.0, at)
	add_child(lamp)
	lights.append(lamp)
	return lamp

# A diesel on a skid, that hasn't run for years: tank, cylinders, a flywheel, a pipe, and a lamp that says the diesel does not run.
func generator(at: Vector3, turn: float) -> void:
	var machine := Node3D.new()
	machine.position = at
	machine.rotation.y = snappedf(turn, PI / 2)
	add_child(machine)
	var paint := Arena.Dressing.new({}, 0)
	for b: Array in [[Vector3(1.5, 0.14, 0.9), Vector3(0, 0.07, 0), "1c1e20"], [Vector3(1.0, 0.62, 0.66), Vector3(-0.1, 0.46, 0), "8a5a1c"], [Vector3(0.8, 0.26, 0.5), Vector3(-0.1, 0.9, 0), "3c4146"], [Vector3(0.12, 0.3, 0.12), Vector3(-0.36, 1.14, 0), "565d64"], [Vector3(0.12, 0.3, 0.12), Vector3(-0.1, 1.14, 0), "565d64"], [Vector3(0.12, 0.3, 0.12), Vector3(0.16, 1.14, 0), "565d64"],
			[Vector3(0.1, 1.1, 0.1), Vector3(-0.62, 1.2, 0.2), "2a2e32"], [Vector3(0.16, 0.12, 0.16), Vector3(-0.62, 1.78, 0.2), "2a2e32"], [Vector3(0.3, 0.5, 0.3), Vector3(0.62, 0.4, 0.22), "5a6230"], [Vector3(0.5, 0.36, 0.06), Vector3(0.0, 0.56, 0.36), "15181a"]]:
		paint.add(b[0], b[1], paint.paint(b[2], 0.4))
	Arena.batch(machine, paint.boxes)
	var wheel := Node3D.new()
	wheel.name = "wheel"
	wheel.position = Vector3(0.5, 0.56, 0)
	machine.add_child(wheel)
	for k in 4:
		var spoke := Arena.mesh_box(Vector3(0.08 + k * 0.006, 0.86, 0.14), paint.paint("565d64", 0.8))
		spoke.rotation.x = k * PI / 4
		wheel.add_child(spoke)
	var dial := Arena.mesh_box(Vector3(0.4, 0.05, 0.02), Arena.glow(Color("ff3a1a"), 2.4), Vector3(0, 0.62, 0.4))
	dial.name = "dial"
	machine.add_child(dial)
	var handle := Arena.mesh_box(Vector3(0.2, 0.045, 0.045), Arena.glow(Color("ffb040"), 1.4), CORD + Vector3(0, -0.02, 0.05)) # of the cord: the handle wants to be pulled
	handle.name = "handle"
	machine.add_child(handle)
	Arena.hard(machine, [[Vector3(0, 0.07, 0), Vector3(1.5, 0.14, 0.9)], [Vector3(-0.1, 0.46, 0), Vector3(1.0, 0.62, 0.68)], [Vector3(-0.1, 0.9, 0), Vector3(0.8, 0.26, 0.5)], [Vector3(0.62, 0.4, 0.22), Vector3(0.3, 0.5, 0.3)], [Vector3(0.5, 0.56, 0), Vector3(0.1, 0.84, 0.84)]])
	rigs.append(machine)
	light(at + Vector3.UP * 2.1, Color("ff8a30"), 6.5)

# A ring painted on the floor, with posts of light, and the engine of the drill inside the ring.
func ring(at: Vector3) -> void:
	var drill := Node3D.new()
	drill.position = at
	add_child(drill)
	var paint := Arena.Dressing.new({}, 0)
	for k in 28:
		var way := TAU * k / 28
		paint.add(Vector3(0.5, 0.03, 0.18), Vector3(cos(way) * RING, 0.02, sin(way) * RING), paint.paint("d8a01c" if k % 2 else "1c1e20"), Vector3(0, -way + PI / 2, 0))
	for b: Array in [[Vector3(0.9, 0.7, 0.6), Vector3(0, 0.35, 0), "8a4a1c"], [Vector3(0.5, 0.5, 0.4), Vector3(0, 0.95, 0), "3c4146"], [Vector3(0.08, 1.4, 0.08), Vector3(0.36, 1.3, 0), "565d64"]]:
		paint.add(b[0], b[1], paint.paint(b[2], 0.5))
	Arena.batch(drill, paint.boxes)
	var dial := Arena.mesh_box(Vector3(0.6, 0.08, 0.02), Arena.glow(Color("ffb040"), 2.4), Vector3(0, 0.95, 0.21))
	dial.name = "dial"
	drill.add_child(dial)
	Arena.hard(drill, [[Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 0.6)], [Vector3(0, 0.95, 0), Vector3(0.5, 0.5, 0.4)], [Vector3(0.36, 1.3, 0), Vector3(0.08, 1.4, 0.08)]])
	rigs.append(drill)
	light(at + Vector3.UP * 2.4, Color("ffb040"), 9)

# --- Playing the goal ---

# What stands there is in the way of walkers.
func block() -> void:
	for s in spots:
		var at := Arena.cell_at(s)
		if valves and s.y > 1: # up on a walkway, and the floor below is free
			arena.rig.close(at, 1)
			continue
		arena.grid.set_point_solid(at)
		if arena.rig:
			arena.rig.close(at)

func begin() -> void:
	purse = arena.to_spawn + (arena.carriers.more() if arena.carriers.brings(number) == "bomb" else 0) - (MARKS if kind == "marked" else 0) # the marked enemies always pay
	for rare: String in arena.rare: # which come in pairs and flocks
		purse += arena.together(rare) - 1
	if kind == "power" and arena.shell:
		arena.shell.cut_power(true)

# Enemies never stop coming until the job is done, and a player who waits must not get rich that way. What climbs out of the grave comes only once on a floor, and pays on any floor.
func pays(e: Node3D) -> bool:
	return purse > 0 or e.tag in marks or e.kind == "heap"

# On every player's machine, also when a friend killed the enemy, so that all machines count the same. A parasite, a raised zombie and the heap are more than the enemies
# a floor has, with a job or without, so none of the three takes the pay of another enemy.
func counts(e: Node3D) -> void:
	if e.points and e.tag not in marks and e.kind not in ["leech", "heap"] and not e.raised:
		purse = maxi(purse - 1, 0)

func title() -> String:
	return "%s\n%s" % [KINDS[kind].name, KINDS[kind].tell]

func share() -> float:
	if bridge:
		return shares[Bridge.FLEE]
	return shares.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / shares.size()

func line() -> String:
	match kind:
		"bridge": return bridge.line()
		"power": return "START THE GENERATORS  %d OF 3 RUNNING" % shares.filter(func(s: float) -> bool: return s >= 1).size()
		"drill": return "DRILLING. STAY IN THE RING" if close else "GET INTO THE RING"
		"blowout": return "SHUT THE RED VALVES  %d OF 3 SHUT" % valves.shut() if valves.shut() < Valves.MANY else "GET AWAY FROM THE RIG  %d" % ceili((1 - shares[Valves.MANY]) * Valves.FLEES)
	return ("KILL THE ONE WITH THE LIGHT  %d OF 3" if marks else "ONE WITH A LIGHT IS COMING  %d OF 3") % gone

# The place the player should go to, or null: [where, what the place is called, how near the player is when the arrow isn't needed].
func next_place() -> Variant:
	if done or arena.wave != number:
		return null
	if bridge:
		return bridge.next_place()
	var all := []
	match kind:
		"power", "blowout":
			for i in spots.size():
				if shares[i] < 1:
					all.append(to_global(spots[i]) + Vector3.UP * 1.9)
		"drill":
			if not close:
				all.append(to_global(spots[0]) + Vector3.UP * 1.9)
		"marked":
			for tag: int in marks:
				if is_instance_valid(marks[tag]):
					all.append(marks[tag].global_position + Vector3.UP * 2.2)
	if all.is_empty():
		return null
	all.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_to(arena.player.position) < b.distance_to(arena.player.position))
	var what: String = {power = "GENERATOR", drill = "THE RING", marked = "MARKED", blowout = "VALVE"}[kind]
	return [all[0], what, 3.4]

# Which generator you're standing at, or -1.
func at_cord() -> int:
	if done and (not old or valves) or kind not in ["power", "blowout"] or arena.wave != number or arena.player.down:
		return -1
	for i in spots.size():
		var to: Vector3 = to_global(spots[i]) - arena.player.global_position
		if shares[i] < 1 and to.length() < NEAR and (to * Vector3(1, 0, 1)).normalized().dot(-arena.player.basis.z) > 0.8 and in_front(i):
			return i
	return -1

func in_front(i: int) -> bool:
	var off: Vector3 = rigs[i].to_local(arena.player.global_position) - (CORD if not valves else Valves.WHEEL)
	return absf(atan2(off.x, off.z)) < deg_to_rad(ASIDE)

func prompt() -> String:
	return "" if at_cord() < 0 else "[F] TURN THE VALVE" if valves else "[F] PULL THE CORD"

# The player, or a friend.
func pull(i: int) -> void:
	if i < 0 or i >= shares.size() or shares[i] >= 1:
		return
	if old:
		sputters(i)
		return
	if not leads():
		arena.coop.net.tell("pull", [number, i])
		return
	rested[i] = 0.0
	shares[i] = minf(shares[i] + 1.0 / (PULLS if not valves else Valves.NOTCHES) + 0.001, 1)
	if shares[i] >= 1:
		works(i)

# A generator runs, or a valve is shut.
func works(i: int) -> void:
	if not valves:
		runs(i)
	elif i < Valves.MANY:
		valves.shuts(i, clock < 0.5)

func show_line() -> void:
	if arena.hud.has_method("goal"):
		arena.hud.goal(line() if not done else "", bridge.share() if bridge else share() if not valves else shares.slice(0, Valves.MANY).reduce(func(a: float, b: float) -> float: return a + b) / Valves.MANY if valves.shut() < Valves.MANY else 1 - shares[-1])

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

func people() -> Array:
	var all := [arena.player] if not arena.player.down else []
	if arena.coop:
		all.append_array(arena.coop.mates.values().filter(func(m: Node3D) -> bool: return not m.down))
	return all

func _physics_process(delta: float) -> void:
	if old and arena.relic == self and not arena.over:
		play_old(delta)
	if arena.goal != self or arena.over:
		return
	# The player can arrive before the sound is ready, or while several motors
	# start on the same frame. Retry starts missed by the 30 ms sound limit.
	if kind == "power" and "idle_motor" in arena.Sfx.all:
		for i in rigs.size():
			if shares[i] >= 1 and not rigs[i].has_node("motor_idle_motor"):
				arena.sounds.engine(rigs[i], "idle_motor", 0.88 + 0.065 * i)
	clock += delta
	if done:
		finish_off(delta)
		return
	if arena.wave != number:
		return
	call("play_" + kind, delta)
	show_line()
	if not leads():
		return
	if arena.rush.mood != "stream": # a tide, or the breath before the tide
		pass
	elif arena.alive < arena.rush.stream(): # enemies never stop coming
		arena.to_spawn = maxi(arena.to_spawn, 1)
	else:
		arena.to_spawn = mini(arena.to_spawn, 1)
	told -= delta
	if arena.coop and told <= 0:
		told = 0.4
		arena.coop.net.tell("goal", [number, shares, gone])
	if share() >= 0.999:
		finish()

func hear(all: Array, dead: int) -> void:
	for i in mini(all.size(), shares.size()):
		if all[i] is float:
			var was: float = shares[i]
			shares[i] = clampf(all[i], 0, 1)
			if was < 1 and shares[i] >= 1 and kind in ["power", "blowout"]:
				works(i)
	gone = clampi(dead, 0, MARKS)
	if share() >= 0.999 and not done:
		finish()

# For a player who comes in the middle of the goal: how far the goal is, and nothing of what the goal was like.
func about() -> Array:
	return [shares, gone, done, float(clock), float(ends), purse, arena.rig.derrick.about() if valves else -1.0]

func catch_up(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_ARRAY, TYPE_INT, TYPE_BOOL, TYPE_FLOAT, TYPE_FLOAT, TYPE_INT, TYPE_FLOAT]):
		return
	purse = clampi(v[5], 0, arena.Coop.MOST)
	gone = clampi(v[1], 0, MARKS)
	clock = v[3]
	for i in mini(v[0].size(), shares.size()):
		if v[0][i] is float:
			shares[i] = clampf(v[0][i], 0, 1)
			heard[i] = shares[i]
			if kind == "power" and shares[i] >= 1:
				is_on(i, true)
			elif valves and i < Valves.MANY and shares[i] >= 1:
				valves.shuts(i, true)
	if valves:
		arena.rig.derrick.catch_up(v[6])
	if v[2] and not done: # every enemy that is left is dying at this moment
		done = true
		ends = v[4]
		if arena.rig:
			arena.rig.speed = 1.0
	show_line()

# In the tide that every step of the goal brings (rush.gd), each bigger than the tide before. All tides together are nearly a whole floor. On floor 4
# you do this for the first time, and in the dark.
func many_come() -> int:
	var step := gone if kind == "marked" else maxi(bites, running()) - 1
	if number == 4:
		return 5 + 2 * step
	var all := 0.0
	for k: int in STEPS[kind]:
		all += 1 + k * arena.rush.GAINS
	return maxi(roundi(arena.usual(number) * 0.85 * (1 + step * arena.rush.GAINS) / all), arena.rush.FEW)

# How many generators do.
func running() -> int:
	return shares.filter(func(s: float) -> bool: return s >= 1).size()

func play_power(delta: float) -> void:
	for i in spots.size():
		var here := to_global(spots[i])
		var machine := rigs[i]
		var on := shares[i] >= 1
		rested[i] += delta
		if not on:
			if leads() and rested[i] > 4: # the generator forgets, if the player leaves the generator alone
				shares[i] = maxf(shares[i] - delta * 0.04, 0)
			if shares[i] > heard[i] + 0.05: # a player pulled: the generator turns over, coughs, and dies again
				turns[i] = 26.0
				arena.play("sputter", here, lerpf(0.71, 1.26, shares[i]))
				arena.only_here(cough.bind(machine.to_global(Vector3(-0.62, 1.9, 0.2))))
			heard[i] = shares[i]
		turns[i] = move_toward(turns[i], 22.0 if on else 0.0, delta * (30.0 if on else lerpf(34, 12, shares[i])))
		machine.get_node("wheel").rotation.x += delta * turns[i]
		var shiver := 0.012 * (1.0 if on else turns[i] / 20)
		machine.position = spots[i] + Vector3(randfn(0, shiver), 0, randfn(0, shiver))
		var dial: MeshInstance3D = machine.get_node("dial")
		dial.scale.x = maxf(shares[i], 0.06)
		lights[i].light_energy = 3.0 if on else 1.2 + 1.2 * float(fmod(clock, 0.9) < 0.45)

func is_on(i: int, long_since := false) -> void:
	lights[i].light_color = Color("ffe0a0")
	rigs[i].get_node("dial").material_override = Arena.glow(Color("60ff70"), 2.4)
	if arena.shell:
		arena.shell.restore(to_global(spots[i]), spots.map(to_global), long_since)

# A generator runs: light, and everything the generator has goes into every enemy near the generator (shock.gd), so the player can get out of there.
func runs(i: int) -> void:
	var here := to_global(spots[i])
	is_on(i)
	arena.play("diesel", here)
	arena.player.rattle(0.6)
	arena.hud.announce("%d OF 3 RUNNING" % shares.filter(func(s: float) -> bool: return s >= 1).size() if share() < 0.999 else "LIGHTS")
	if share() < 0.999: # and all enemies have heard the generator
		arena.rush.surge(many_come(), 2.4)
	if clock > 0.5: # not one that ran already when you came back to this floor
		arena.shock.discharge(here + Vector3.UP * SPARK)
		arena.player.kit.thrown_off(self, i)

func play_blowout(delta: float) -> void:
	if leads() and valves.shut() == Valves.MANY:
		shares[Valves.MANY] = minf(shares[Valves.MANY] + delta / Valves.FLEES, 1)
	valves.step(delta)

func play_bridge(_delta: float) -> void: # bridge.gd has a clock of the bridge's own, which goes on after the job
	pass

func play_drill(delta: float) -> void:
	var here := to_global(spots[0])
	var many := people().filter(func(p: Node3D) -> bool: return absf(p.global_position.y - here.y) < 1.5 and (p.global_position - here).length() < RING + 0.3).size()
	close = many > 0
	while not leads() and bites < BITES.size() and shares[0] >= BITES[bites]: # the bites so far count as done, in case this player has to go on with the drill
		bites += 1
	if leads():
		if bites < BITES.size() and shares[0] >= BITES[bites]:
			bites += 1
			arena.rush.surge(many_come(), 0.4)
		shares[0] = clampf(shares[0] + (delta / DRILLS * (1 + 0.25 * (many - 1)) if many else -delta / DRILLS * 0.4), 0, 1)
	rigs[0].get_node("dial").scale.x = maxf(shares[0], 0.05)
	lights[0].light_color = Color("ffb040") if close else Color("ff7020")
	lights[0].light_energy = 3.5 if close else 2.0 + 2.0 * float(fmod(clock, 0.5) < 0.25)
	if arena.rig:
		arena.rig.speed = 3.0 if close else 0.15
	if close:
		arena.player.rattle(0.13 + 0.12 * shares[0])
		if fmod(clock, 0.42) < delta:
			arena.play("bore", here, 0.94 + 0.17 * shares[0], randf_range(-2, 1))
			var hole: Vector3 = drill_head()
			arena.only_here(spit.bind(hole))

# Every player's machine shows the smoke, the mud and the oil alone.
func cough(at: Vector3) -> void:
	var smoke = arena.burst(at, Color("2a2622"), 6, 0.2)
	smoke.direction = Vector3.UP
	smoke.fastest = 2.5
	smoke.gravity = 1.0
	smoke.life = 1.2

func spit(at: Vector3) -> void:
	var mud = arena.burst(at, Color("3a2418").lerp(Color(arena.Rig.OIL[0]), shares[0]), 12, 0.18)
	mud.direction = Vector3.UP
	mud.spread = 40
	mud.slowest = 3
	mud.fastest = 6 + 6 * shares[0]

func gush(head: Vector3) -> void:
	if Engine.get_physics_frames() % 2 == 0: # as high as the derrick, and the oil comes down again on everything
		var high := randi() % 3
		var jet = arena.burst(head + Vector3.UP * (1 + high * 6), Color(arena.Rig.OIL[high]), 26, 0.6)
		jet.direction = Vector3.UP
		jet.spread = 6 + high * 9
		jet.slowest = 14
		jet.fastest = 27
		jet.life = 2.0
		jet.smallest = 0.4
	if Engine.get_physics_frames() % 3 == 0:
		arena.Rig.oils(arena, head + Vector3(randfn(0, 6), 12, randfn(0, 6)), Vector3.DOWN, 2.5)

func drill_head() -> Vector3:
	var hole: Rect2i = arena.rig.rig.holes[0]
	return Vector3((hole.position.x + hole.size.x / 2.0) * Arena.CELL, global_position.y - 2.5, (hole.position.y + hole.size.y / 2.0) * Arena.CELL)

func play_marked(_delta: float) -> void:
	var came := gone + marks.size() # worked out each time, so the player who leads next knows the number too
	if leads() and came == gone and came < MARKS and clock > 4 and arena.rush.mood == "stream" and not arena.rush.swell:
		arena.rush.surge(many_come(), 0.0 if came == 0 else 4.0)
	if leads() and came == gone and came < MARKS and arena.rush.mood == "tide" and arena.rush.tide > gone and arena.rush.left_in <= arena.rush.swell / 2: # one tide for each marked zombie, with half of the tide before the marked zombie
		var what: String = ["runner", "spitter", "walker", "host"][randi() % 4] if number < 7 or came != MARKS - 1 else "brute"
		var before := arena.get_tree().get_nodes_in_group("enemies")
		arena.spawn_enemy(what)
		for e in arena.get_tree().get_nodes_in_group("enemies"):
			if e not in before and e.kind == what:
				mark(e)
				if arena.coop:
					arena.coop.net.tell("marked", [e.tag])
				break
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if e.tag in marks and is_instance_valid(marks[e.tag]):
			marks[e.tag].global_position = e.middle() + Vector3.UP * 0.2
	for tag: int in marks.keys():
		var alive := arena.get_tree().get_nodes_in_group("enemies").any(func(e: Node3D) -> bool: return e.tag == tag)
		if not alive:
			Arena.rid(marks[tag])
			marks.erase(tag)
			gone += 1
			if gone <= MARKS:
				shares[gone - 1] = 1.0
				if gone < MARKS:
					arena.hud.announce("%d OF 3 DOWN" % gone)
				arena.play("unmarked", arena.player.position, 0.81 + gone * 0.12)

func mark(e: Node3D) -> void:
	e.max_health = int(e.max_health * TOUGH)
	e.health = e.max_health
	e.speed *= 1.25
	e.excite(0.5)
	wear(e.tag)

# The light a marked zombie wears: a thin beam into the sky, and a glow around the zombie.
func wear(tag: int) -> void:
	if tag in marks:
		return
	var beacon := Node3D.new()
	beacon.top_level = true
	beacon.add_child(Arena.mesh_box(Vector3(0.1, 70, 0.1), Arena.glow(Color("fff0b0"), 2.0), Vector3(0, 36, 0)))
	beacon.get_child(0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := Arena.lamp_of(Color("ffe08a"), 6, 3)
	beacon.add_child(lamp)
	add_child(beacon)
	marks[tag] = beacon

# --- The end ---

func finish(quietly := false) -> void:
	if done:
		return
	done = true
	arena.to_spawn = 0
	arena.waking = 0
	shares.fill(1.0)
	if not quietly and arena.coop and leads(): # or the goal would end without a reason for the friends
		gone = MARKS if kind == "marked" else gone
		arena.coop.net.tell("goal", [number, shares, gone])
	show_line()
	for beacon: Node3D in marks.values():
		Arena.rid(beacon)
	marks.clear()
	if arena.rig:
		arena.rig.speed = 1.0
	if quietly:
		ends = 9.0 # and nothing spouts out of the ground
		if kind == "power" and arena.shell:
			arena.shell.cut_power(false)
		return
	arena.hud.announce({power = "THE CURRENT IS BACK", drill = "THE DRILL STRUCK OIL", marked = "ALL OTHER ENEMIES FALL TOO", blowout = "BLOWOUT", bridge = "THE BRIDGE IS DOWN"}[kind], valves != null or bridge != null)
	arena.play({power = "current", drill = "oil_spit", marked = "reckoning", blowout = "well_burst", bridge = "crown_break"}[kind])
	if valves and arena.rig and arena.rig.derrick:
		arena.rig.derrick.blows()
	arena.player.rattle(1.0)
	arena.city.bolt.glow(0.8)

# Every enemy that is left dies, one after another, each in the way of this floor. All but one, and that enemy gets everything the other enemies had.
func finish_off(delta: float) -> void:
	ends += delta
	if kind == "drill" and ends < 6 and arena.rig:
		arena.only_here(gush.bind(drill_head()))
		arena.player.rattle(0.35)
	if arena.next or not leads():
		return
	next_kill -= delta
	if next_kill > 0 or ends < (0.5 if kind != "power" else 1.3): # the enemies are in the current of the third generator, and the player wants to see that current
		return
	next_kill = 0.11
	var left := arena.get_tree().get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool: return e.health > 0 and not e.is_queued_for_deletion())
	if left.is_empty():
		if not spared and ends < 9: # no enemy was here to be the last
			spared = true
			arena.spawn_enemy("runner")
		elif arena.alive == 0 and arena.to_spawn == 0 and lets_go() and not arena.is_awed() and not arena.rest.unfinished():
			arena.floor_cleared()
		return
	if is_instance_valid(arena.rush.last_one) and arena.rush.last_one in left:
		left.erase(arena.rush.last_one) # the last enemy is the player's to kill
		if left.is_empty():
			return
	elif ends < 9:
		var good := left.filter(func(e: Node3D) -> bool: return e.kind in arena.rush.PLAIN and not e.lurks)
		if good:
			spared = true
			good.sort_custom(func(a: Node3D, b: Node3D) -> bool: return is_near(a) < is_near(b))
			left.erase(good[0])
			if left.is_empty():
				if ends > 1.2: # as soon as the last enemy stands
					arena.rush.pick_last()
				return
	var e = left[0]
	if kind == "power" and not e.volts: # an enemy in the current goes off alone
		arena.tracer(e.middle() + Vector3(randfn(0, 1), 2.4, randfn(0, 1)), e.middle(), Color("a0e0ff"), 0.07, 0.15)
		arena.burst(e.middle(), Color("c0f0ff"), 30)
		arena.play("livewire", e.position, randf_range(0.86, 1.17))
	arena.slay(e)

# Whether the last enemy has been here, and the player has seen what there is to see, before the next floor comes down over the goal.
func lets_go() -> bool:
	return done and (spared or ends >= 9) and ends > (5.0 if kind == "drill" else 1.5) and (not valves or arena.rig == null or arena.rig.derrick.is_down()) and (not bridge or bridge.is_down())

# How good one is to be the last: some way off, and in front of you. Less is better.
func is_near(e: Node3D) -> float:
	var off: Vector3 = (e.position - arena.player.position) * Vector3(1, 0, 1)
	return absf(off.length() - 9) - 5 * off.normalized().dot(-arena.player.basis.z) + 30 * float(not e.parts.is_empty() or e.frozen > 0)
