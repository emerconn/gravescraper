extends Node3D
# What every objective of a floor has in common. An objective is a node "job" on the floor, `arena.job` for the player's floor, or null. Which floor has which: jobs.gd.
# Unlike the old goals (goals.gd) an objective doesn't change the fight: tides, bell, worm and enemies who climb back come as on any floor. Only the way up waits until
# the enemies are dead and the objective is done. Each quarter of the objective wakes a crowd, and so does time once all of the floor's own enemies have come: each crowd is bigger than the
# crowd before (the user, 2026-12-31: "as objectives persist, the zombies should be more numerous").
# With friends the machine of the player who leads decides everything: what a player does goes there with `acts`, arrives in `does`, and `about` brings the outcome back to all (`catch_up`).

const Arena := preload("res://game/arena.gd")
const Floors := preload("res://game/floors.gd")
const Jobs := preload("res://game/jobs.gd")
const TELLS := 0.35 # seconds between two reports to friends
const QUARTERS := 4.01 # so many crowds come for what the player gets done
# On floor 2, and from floor 12 on. Every floor between is a little harder than the floor before (the user, 2026-12-31: "the difficulty should scale by floor, not just immediately be insane"):
const LONELY := [14.0, 4.0] # seconds without any enemy until the next crowd comes,
const WAITS := [45.0, 18.0] # and with some enemies left,
const FEW := [3.0, 9.0] # fewer than that
const MORE := 4 # enemies in the first crowd from floor 12 on, and half as many on floor 2,
const WORSE := [0.5, 2.0] # so many more in each crowd after that,
const FULL := [5.0, 14.0] # and never more than that
const LONGEST := 9.0 # seconds after the end that the next floor waits for the show at most

var arena: Node3D
var more := MORE # an objective that needs enemies asks for more
var crowds := 0 # have come already
var quarter := -1 # how many quarters are done
var longest := LONGEST
var number := 0 # the floor
var key := "" # in Jobs.ALL
var rng := RandomNumberGenerator.new() # the same on every machine: only for `builds`
var done := false
var old := false # the floor was over long ago, and the player is back there
var clock := 0.0 # seconds the player has been on this floor
var since := 0.0 # seconds since the objective was done
var using := false # F is down on something of this objective
var told := 0.0
var alone := 0.0 # seconds since the last of the floor's enemies or of a crowd came
var lured := {} # who runs to a noise of this objective: until when
var solid: Array[Vector2i] = [] # cells that enemies have to walk around

# --- What each objective writes ---

# What stands on the floor. plan: the map, taken: cells that belong to something (write the cells you use in there: taken[at] = Vector2i.ZERO), b: say `if b.tired(): await b.go` in loops.
# Only rng, and never arena.level, map or wave: the player is on another floor meanwhile.
func builds(_plan: Dictionary, _taken: Dictionary, _b: Arena.Mason.Site) -> void: pass
func begins() -> void: pass # the floor's first moment, on every machine
func runs(_delta: float) -> void: pass # every step until the objective is done, on every machine. Only `leads()` decides, and calls `finish`
func line() -> String: return "" # what the player has to do, and how far the player is: LIGHT THE ALTARS  1 OF 3
func share() -> float: return 0.0 # 0 to 1
func next_place() -> Variant: return null # [where in the world, WHAT THE PLACE IS, how near in metres the arrow is no longer needed]
func prompt() -> String: return "" # what F does here, "[F] LIGHT THE CANDLES", or "" when the player isn't at anything
func wants(_thing: String) -> bool: return false # the player has that in the hand (loose.gd), and F is for the objective here: the thing isn't put down
func use() -> void: pass # F went down while there was a prompt. For F kept down ask `holds_on()` in `runs`
func does(_v: Array) -> void: pass # what a player did, on the machine that leads (`acts`). The values come from other computers: check each value
func enemy_died(_e: Node3D) -> void: pass
func shot(_what: Node, _at: Vector3, _damage: float, _dir: Vector3) -> void: pass # a shot, an arrow or the axe met a body with the meta "job" (`soft`), on the machine of the player who shot
func met(_what: Object, _at: Vector3, _damage: float) -> void: pass # a bullet, a blade or a thrown thing has met something solid there (a wall, a lever), on the machine of the player who did that
func shock(_at: Vector3, _reach: float, _share: float) -> void: pass # an explosion (share 1) or a blow (0.1 to 0.3) shakes what is fixed there, on the machine of the player who did that
func blasted(_at: Vector3, _reach: float, _damage: int) -> void: pass # an explosion, on the machine that made the explosion
func heated(_at: Vector3, _reach: float) -> void: pass # something hot: an explosion, a burning enemy, oil or petrol (`heat` in blaze.gd). May come on several machines
func struck(_reach: float, _cuts: bool) -> void: pass # V lands, or the scythe (cuts)
func went_over(_e: Node3D) -> void: pass # an enemy of this machine has fallen off the edge alive (goes_over in deaths.gd)
func ends() -> void: pass # the moment the objective is done: the big show, on every machine
func after(_delta: float) -> void: pass # every step from then on
func shown() -> bool: return since > 1.5 # after the end: whether the player has seen what there is to see, and the next floor may come
func about() -> Array: return [] # how far everything is, for friends and for a player who falls down and comes back: only numbers, texts, places and lists
func catch_up(_v: Array) -> void: pass # the same list, on another machine or later. May come again and again. Check each value
func hears(_v: Array) -> void: pass # on the machines of friends: what the machine that leads says with tells("show", [...]), also after the end
func is_over() -> void: pass # the player is back on a floor that was over long ago (old, done): show the objective the way the end left everything, without light and noise

# --- What the game calls ---

func setup(from: Node3D, floor_number: int, plan: Dictionary, taken: Dictionary, b: Arena.Mason.Site) -> void:
	arena = from
	number = floor_number
	name = "job"
	key = Jobs.of(arena.tower_seed, number)
	rng.seed = hash("%d/%d/job" % [arena.tower_seed, number])
	await builds(plan, taken, b)

func title() -> String:
	return "%s\n%s" % [Jobs.ALL[key][1], Jobs.ALL[key][2]]

func block() -> void:
	for at in solid:
		arena.in_the_way(arena.cell_center(at.x, at.y))

func was_over() -> void:
	old = true
	done = true
	since = 99.0
	is_over()

func lets_go() -> bool:
	return done and (since > longest or shown())

func _physics_process(delta: float) -> void:
	if arena.job != self or arena.over or old or arena.wave != number or arena.collapse:
		return
	if arena.slab and arena.slab.is_down() and not done: # the next floor has come down on everything here (slab.gd)
		if leads():
			finish(true)
		return
	clock += delta
	for id: int in lured.keys():
		if clock > lured[id]:
			lured.erase(id)
			var e := instance_from_id(id)
			if e and e is Arena.Enemy:
				e.called = Vector3.INF
	using = using and Input.is_action_pressed("use") and not arena.player.down
	if done:
		since += delta
		after(delta)
		return
	runs(delta)
	arena.hud.goal(line() if not done else "", share())
	if not leads() or done:
		return
	told -= delta
	if arena.coop and told <= 0:
		told = TELLS
		tells("state", about())
	presses(delta)

# The objective gets harder: a crowd for each quarter, and a crowd whenever the floor goes quiet.
func presses(delta: float) -> void:
	var now := int(share() * QUARTERS)
	if quarter < 0: # the player fell, and is back on a floor with half of the objective done
		quarter = now
	if now > quarter: # an altar that goes out and burns again brings nobody
		quarter = now
		crowd(true)
		return
	alone = alone + delta if arena.to_spawn <= 0 and not arena.is_cleared() else 0.0 # the crane may be on the way home already
	if alone > by_floor(LONELY if arena.alive <= 0 else WAITS) and arena.alive < by_floor(FEW):
		crowd(false)

func by_floor(of: Array) -> float:
	return lerpf(of[0], of[1], clampf((number - 2) / 10.0, 0, 1))

# pays: waiting must not make the player rich, but each quarter only comes once.
func crowd(pays: bool) -> void:
	alone = 0.0
	var many := next_crowd()
	crowds += 1
	brings(arena.coop.more(many) if arena.coop else many, pays)

func next_crowd() -> int:
	return roundi(minf(by_floor([more / 2.0, more]) + crowds * by_floor(WORSE), by_floor(FULL)))

# So many enemies come out of the graves now.
func brings(many: int, pays := false) -> void:
	arena.worthless += 0 if pays else many
	arena.to_spawn += many
	arena.waking += many

# --- For the objectives ---

func leads() -> bool:
	return not arena.coop or arena.coop.leads()

# The objective is done. Only the machine that leads calls this. quietly: nobody did the objective (console, a floor cleared in another way).
func finish(quietly := false) -> void:
	if done:
		return
	done = true
	using = false
	arena.hud.goal("")
	if arena.coop and leads():
		tells("done", [quietly])
	if quietly:
		since = 99.0
		is_over()
		return
	ends()

# What this player does, for the machine that leads.
func acts(v: Array) -> void:
	if leads():
		does(v)
	else:
		tells("act", v)

func tells(what: String, v: Array) -> void:
	if arena.coop:
		arena.coop.net.tell("job", [number, what, v])

func hear(v: Array) -> void:
	if not arena.Coop.fits(v, [TYPE_INT, TYPE_STRING, TYPE_ARRAY]) or v[0] != number or old:
		return
	match v[1]:
		"act" when leads() and not done: does(v[2])
		"state" when not leads() and not done: catch_up(v[2])
		"done" when not leads(): finish(v[2] == [true])
		"show" when not leads(): hears(v[2])

# Whether F is still down on what the player began to use.
func holds_on() -> bool:
	return using and prompt() != ""

func takes_use() -> void:
	using = true
	use()

# What shots meet: [where, size] for each box. Shots at such a body arrive in `shot`. Nobody stands on the body, and nobody is stopped by the body.
func soft(on: Node3D, all: Array) -> StaticBody3D:
	var body := Arena.hard(on, all)
	body.collision_layer = Arena.ENEMY
	body.set_meta("job", true)
	return body

# Whether the player stands before a place and looks there. ahead: 1 is exactly where the player looks, 0 beside the player.
func is_at(there: Vector3, near := 1.8, ahead := 0.6) -> bool:
	var me: Node3D = arena.player
	var off := (there - me.global_position) * Vector3(1, 0, 1)
	return not me.down and absf(there.y - me.global_position.y) < 2.2 and off.length() < near and (off.length() < 0.3 or off.normalized().dot(-me.basis.z) > ahead)

# Enemies of this machine go to that noise first, and forget the noise a second after the last call, or the floor would wait for good. Call twice a second as long as there is the noise.
# spread: how far the places lie apart that the enemies run to. wary: an enemy who sees the player that near doesn't care about the noise (`minds` in enemy.gd), and a wounded enemy neither.
# Without a number only a player right beside an enemy counts: for a noise that the player makes to get rid of enemies. share: 2 is every other enemy.
func lures(there: Vector3, reach: float, hurry := 1.0, spread := Vector3.ZERO, wary := 0.0, share := 1) -> void:
	for e: Arena.Enemy in arena.near(there, reach):
		if e.tag % share or wary and (e.health < e.max_health or e.minds(arena.player.position, wary + 3)):
			continue
		if e.health <= 0 or e.boss or e.giant or e.rising > 0 or e.parts or not e.lives_here() or not arena.is_ours(e) or e.kind in ["crow", "leech", "gargoyle", "floater"] or e.called != Vector3.INF and e.get_instance_id() not in lured:
			continue
		e.called = (there + spread * ((e.tag % 9) / 4.0 - 1)) * Vector3(1, 0, 1) + Vector3.UP * e.position.y
		e.wary = maxf(wary, Arena.Enemy.BESIDE)
		lured[e.get_instance_id()] = clock + 1.0
		if hurry > 1:
			e.pacing = hurry
			e.pacing_left = 1.0

# Everybody who stands: this player and the friends.
func people() -> Array:
	var all := [arena.player] if not arena.player.down else []
	if arena.coop:
		all.append_array(arena.coop.mates.values().filter(func(m: Node3D) -> bool: return not m.down))
	return all

# Free cells as far apart as the floor allows, and away from the stairs. by_wall: with a wall behind. Each cell keeps a way around, and goes into `taken`.
func places(plan: Dictionary, taken: Dictionary, many: int, by_wall := false) -> Array[Vector2i]:
	var free := plan.keys().filter(func(at: Vector2i) -> bool:
		return plan[at] == "." and at not in taken and not Floors.kept_clear(at, number) and range(9).all(func(k: int) -> bool:
			var c := at + Vector2i(k % 3 - 1, k / 3 - 1)
			return plan.get(c, " ") in ".SP" or by_wall and plan.get(c, " ") == "#"))
	if by_wall:
		var walled := free.filter(func(at: Vector2i) -> bool: return wall_by(plan, at) != Vector2i.ZERO)
		free = walled if walled.size() >= many else free
	if free.size() < many:
		free = plan.keys().filter(func(at: Vector2i) -> bool: return plan[at] == "." and at not in taken and not Floors.kept_clear(at, number))
	var found: Array[Vector2i] = []
	for i in mini(many, free.size()):
		var best: Vector2i = free[rng.randi() % free.size()]
		var most := -1.0
		for tries in 50:
			var at: Vector2i = free[rng.randi() % free.size()]
			var room := 99.0
			for other: Vector2i in found + [Arena.stairs_of(number).cells.get_center()]:
				room = minf(room, Vector2(other - at).length())
			if room > most and at not in found:
				most = room
				best = at
		found.append(best)
		taken[best] = Vector2i.ZERO
	return found

# The floor gets a real hole: the slab there is laid again in four pieces around the hole.
func opens(hole: Rect2) -> void:
	var root := get_parent()
	for shape: CollisionShape3D in root.get_node("solid%d" % Arena.WORLD).get_children():
		var size: Vector3 = shape.shape.size
		var all := Rect2(shape.position.x - size.x / 2, shape.position.z - size.z / 2, size.x, size.z)
		if shape.position.y > 0 or not is_equal_approx(size.y, Arena.SLAB_H) or not all.encloses(hole):
			continue
		for m in root.get_children():
			if m is MeshInstance3D and m.position.is_equal_approx(shape.position) and m.mesh == Arena.box_mesh(size):
				for r: Rect2 in [Rect2(all.position, Vector2(all.size.x, hole.position.y - all.position.y)), Rect2(Vector2(all.position.x, hole.end.y), Vector2(all.size.x, all.end.y - hole.end.y)),
						Rect2(all.position.x, hole.position.y, hole.position.x - all.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, all.end.x - hole.end.x, hole.size.y)]:
					if r.size.x > 0.01 and r.size.y > 0.01:
						arena.builder.slab(root, r, m.material_override)
				m.free()
				break
		shape.free()
		return

# Which way the wall beside a cell is, with free floor on the other three sides, or ZERO.
static func wall_by(plan: Dictionary, at: Vector2i) -> Vector2i:
	var walls := Floors.WAYS.filter(func(way: Vector2i) -> bool: return plan.get(at + way, " ") == "#")
	return walls[0] if walls.size() == 1 else Vector2i.ZERO
