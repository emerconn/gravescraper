extends SceneTree
# What all test scripts share: a game for a test, an enemy that stands still, aiming, waiting, the bot, and the end with the search for forgotten nodes.

const Brink := preload("res://game/brink.gd")
const Wounds := preload("res://game/wounds.gd")

var failed := false

# Making all the sounds is two thirds of what a suite costs a processor, and all the suites on a machine wait for each other. So only the suites
# that check sounds make sounds. For the rest each sound is a second of nothing: the game plays, stops and counts the empty sound as ever.
const HEARS := ["noises", "threads"]
func _init() -> void:
	load("res://game/rot.gd").chance = 0.0 # the player's left hand goes bad by chance, and would do something in the middle of any other suite
	var args := OS.get_cmdline_user_args()
	if args and args[0] in HEARS or not get_script().resource_path.get_file().begins_with("test_"): # check_sounds.gd builds on this one, too
		return
	deaf()

func deaf() -> void:
	var sfx = load("res://game/sfx.gd")
	var nothing := AudioStreamWAV.new()
	nothing.format = AudioStreamWAV.FORMAT_16_BITS
	nothing.mix_rate = 11025
	var still := PackedByteArray()
	still.resize(22050)
	nothing.data = still
	sfx.started = true
	sfx.setup_buses()
	for n: String in sfx.recipes():
		sfx.all[n] = [nothing]

# In a suite that is deaf: only the sounds with such names are real. All sounds together take minutes on a busy machine.
func makes_real(names: Array) -> void:
	var sfx = load("res://game/sfx.gd")
	sfx.bank.resize(sfx.BANDS)
	for b in sfx.BANDS:
		sfx.bank[b] = sfx.make_band(b)
	var list: Dictionary = sfx.recipes()
	for n: String in names:
		sfx.all[n] = (list[n] if list[n] is Array else [list[n]]).map(func(r: Dictionary) -> AudioStreamWAV: return sfx.render(n, r))

func finish() -> void:
	await frames(3)
	var forgotten := Node.get_orphan_node_ids().map(func(id): return instance_from_id(id)).filter(func(n): return n and n != root and not n.get_parent()).map(func(n): return n.get_class() + " " + n.name)
	check(forgotten.is_empty(), "nothing is left behind in memory %s" % [forgotten.slice(0, 6)])
	# Quitting while other threads are still making sounds hangs.
	var sfx = load("res://game/sfx.gd")
	while sfx.started and (sfx.all.is_empty() or sfx.pending > 0):
		OS.delay_msec(20)
		await process_frame
	for i in 200 if sfx.bands_ready else 0: # and the last variants
		OS.delay_msec(5)
		await process_frame
	await load("res://game/gore.gd").line_ends(self)
	quit(1 if failed else 0)

func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func new_game(bare := false) -> Node3D:
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.Arrival.off = true # no helicopter, unless a test asks for the helicopter
	a.Jobs.off = true # nor an objective (jobs.gd), or no floor would be over when every enemy is dead
	a.tower_seed = 1
	a.Gore.at_once = true
	if bare:
		strip(a)
		a.holes.pits = 0 # explosions leave the range whole
	root.add_child(a)
	await frames(5)
	return a

# No walls or crates on the first floor, so nothing stands in the way. Only until a few other floors have been made.
func strip(a) -> void:
	var map: Dictionary = a.Floors.make(1, 1)
	for at in map:
		if map[at] in "#c":
			map[at] = "."
	a.Floors.made.clear()
	a.Floors.made[Vector3i(1, 1, 0)] = map

# The first tower without a derrick on floor n. A floor with a derrick has a job, and the derrick falls before the next floor comes (derrick.gd).
func no_derrick(a, n: int) -> int:
	return range(1, 99).filter(func(t: int) -> bool: return a.Floors.usual_plan(t, n) not in a.Rig.DERRICKS)[0]

# The floor is over at once, on a floor with a derrick too.
func over_at_once(a) -> void:
	if a.rig and a.rig.derrick:
		a.rig.derrick.is_over()
	a.floor_cleared()

func aim(p, at: Vector3) -> void:
	var to: Vector3 = at - p.camera.global_position
	var off: Vector3 = p.drift if p.aim < 0.5 else Vector3.ZERO # as anybody would, by the crosshair
	p.rotation.y = atan2(-to.x, -to.z) - off.y
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length()) - off.x

# The cell in front of the bottom step.
func stairs_foot(a, n: int) -> Vector3:
	var st: Dictionary = a.stairs_of(n)
	return a.cell_center(st.cells.position.x, st.cells.position.y - 1 if st.up > 0 else st.cells.end.y)

func click() -> void:
	Input.action_release("shoot")
	await frames(2)
	Input.action_press("shoot")
	await frames(11)
	Input.action_release("shoot")

# Puts you somewhere with nothing going on.
func stand_at(a, p, at: Vector3) -> void:
	clear(a)
	if p.edge.how: # something before this threw you off the roof
		p.edge.ends()
	p.flight.ends()
	p.edge.flung_for = 0.0
	p.edge.left_at = Vector3.ZERO
	p.position = at
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.health = 100
	p.safe = 0
	p.dodged = 9.0
	p.god = false

# A wall, a crate or the edge with nothing in front: the middle of the wall, crate or edge, and the way there.
func lane(a, what: String) -> Array:
	for at: Vector2i in a.map:
		if a.map[at] != what:
			continue
		for way: Vector2i in a.Floors.WAYS:
			if range(1, 6).all(func(k: int) -> bool: return a.map.get(at - way * k) == "." and a.map.get(at + way * k, " ") == " " or what != " " and a.map.get(at - way * k) == ".") and (what != "c" or a.map.get(at + way) == "."):
				return [a.cell_center(at.x, at.y) + Vector3.UP * a.level.position.y, Vector3(way.x, 0, way.y)]
	return []

# Something to hide behind, that can be taken away again.
func what_stands(a) -> Node3D:
	if not a.game.has_node("stands"):
		var stands_root := Node3D.new()
		stands_root.name = "stands"
		a.game.add_child(stands_root)
	return a.game.get_node("stands")

func dummy(a, at: Vector3, kind := "walker"):
	var e = a.make_enemy(kind)
	e.position = at
	a.game.add_child(e)
	a.alive += 1
	e.rising = 0
	e.position = at
	e.speed = 0
	e.health = 100000
	e.max_health = 100000
	return e

func clear(a) -> void:
	a.player.last.stops()
	for b in get_nodes_in_group("gibs"):
		for m: Node in b.find_children("*", "MeshInstance3D", true, false):
			if m.material_override in a.Player.Near.usual: # near.gd
				check(false, "nothing that has left the player's hands is seen through walls (%s)" % b.get_path_to(m))
	for e in get_nodes_in_group("enemies"):
		e.remove_from_group("enemies")
		e.free()
	a.alive = 1 # so the floor never counts as cleared

# On the first floor, with everything that stood in between cleared away.
func on_the_range() -> Node3D:
	var a: Node3D = await new_game(true)
	a.timer = INF
	a.wave = 1
	a.alive = 1
	a.player.position = Vector3(18, 0, 3)
	# Clear the floor in between.
	for thing in a.level.get_children():
		if thing is StaticBody3D and thing.position.y > 0.3 and Rect2(3, 3, 30, 26).has_point(Vector2(thing.position.x, thing.position.z)):
			thing.free()
	await frames(3)
	return a

# At every edge of real floors the player's free hand finds the parapet or the railing, but never the invisible fence above the parapet or railing.
# --- What the gunsmith fits ---

# With this gun in your hands and nobody there, looking ahead over an empty roof.
func with(a, p, fit: String, level := 0) -> void:
	clear(a)
	for e in get_nodes_in_group("bodies"):
		e.free()
	Input.action_release("shoot")
	Input.action_release("aim")
	p.guns.assign([a.Guns.make(a.Guns.FITS[fit].gun, level, fit)])
	p.loadout.equip(0)
	p.drawn = 9.0
	p.cooldown = 0
	p.position = Vector3(18, 0, 3)
	p.velocity = Vector3.ZERO
	p.rotation.y = PI
	p.camera.rotation = Vector3.ZERO
	p.health = p.max_health
	p.stamina = 1.0
	await frames(3)

# An edge with nothing below and room in front: [where the player stands right at the edge, which way is out].
func an_edge(a, wide := 2) -> Array:
	a.debt.edges.clear()
	a.debt.survey()
	for e in a.debt.edges:
		var side := Vector2i(e[1].y, e[1].x)
		if range(-wide, wide + 1).all(func(k: int) -> bool: return a.map.get(e[0] + side * k, " ") == "." and a.debt.open_air(e[0] + side * k, e[1])) and range(1, 4).all(func(k: int) -> bool: return a.map.get(e[0] - e[1] * k, " ") == "."):
			var out := Vector3(e[1].x, 0, e[1].y)
			return [e[2] - out * 0.45 + Vector3.UP * 0.02, out]
	return []

func look_along(p, way: Vector3, down := 0.0) -> void:
	p.rotation.y = atan2(-way.x, -way.z)
	p.camera.rotation.x = -down

# --- A floor that leans, and the one that hangs from a crane ---

func hang(a, k := 0) -> void: # the crane floor is out there already
	a.go_to_floor(7)
	a.to_spawn = 0
	a.timer = INF
	a.alive = 1000
	a.crane.mood = "goes"
	a.crane.t = 9.6
	await frames(20 + k)

func zombie_at(a, kind: String, at: Vector3):
	a.spawn_enemy(kind)
	var e = get_nodes_in_group("enemies")[-1]
	e.vaults = Vector3.ZERO
	e.rising = 0.0
	e.ground = a.level.position.y
	e.position = Vector3(at.x, e.ground, at.z)
	return e

# --- The way down (collapse.gd) ---

func release() -> void:
	for key: String in ["forward", "sprint", "left", "right", "shoot", "dodge", "jump", "melee"]:
		Input.action_release(key)

# Runs like a player who sees the lamps: the way the lamps go, looking where the lamps go.
func run_down(a, p, most := 60 * 150) -> Dictionary:
	var said := {steps = 0, floors = {}, stuck = 0, deepest = 0.0, kinds = {}, wrong = 0, kept = []}
	a.hud.keep_out = func(n: int) -> void: said.kept.append(n) # not in the settings, which the other suites use at the same time
	a.hud.keep_best = func() -> void: pass
	var was: Vector3 = p.position
	var still := 0
	while a.collapse and a.collapse.how in ["run", "slide"] and not a.over and said.steps < most:
		said.steps += 1
		var c = a.collapse
		if c.how == "run" and a.wave in c.plans:
			said.floors[a.wave] = said.floors.get(a.wave, 0) + 1
			var plan: Dictionary = c.plans[a.wave]
			var here: Vector2i = a.cell_of(p.position)
			var goal: Vector3 = p.position
			if here in plan.dist:
				var w: Dictionary = plan.ways[plan.whose[here]]
				said.kinds[w.kind] = said.kinds.get(w.kind, 0) + 1
				var best := here
				for way: Vector2i in a.Floors.WAYS:
					if plan.dist.get(here + way, 999) < plan.dist[best]:
						best = here + way
				goal = a.cell_center(best.x, best.y)
				if best == here:
					goal = w.at + Vector3(0, 0, -1) if w.kind == "out" else a.cell_center(here.x, here.y) + Vector3(c.towards(w, here).x, 0, c.towards(w, here).y) * 6
			elif here in plan.blocked: # on the stairs, or falling
				for w: Dictionary in plan.ways:
					if w.cells.has_point(here):
						goal = p.position + Vector3(w.way.x, 0, w.way.y) * 3
			else:
				for near: Vector2i in a.Collapse.around(Rect2i(here, Vector2i.ONE)):
					if near in plan.dist:
						goal = a.cell_center(near.x, near.y)
			if goal.distance_to(p.position) > 0.1 and p.is_on_floor():
				p.rotation.y = atan2(p.position.x - goal.x, p.position.z - goal.z)
				p.camera.rotation.x = 0
			Input.action_press("forward")
			Input.action_press("sprint")
			still = still + 1 if p.position.distance_to(was) < 0.01 else 0
			if still in range(20, 24) or p.edge.how == "hangs" and still % 20 < 10: # over a crate, or back up over the edge
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			said.stuck = maxi(said.stuck, still)
			if p.edge.how == "hangs" and still % 60 == 30 and a.wave > 1: # the zombies don't let the player up
				Input.action_press("dodge")
			else:
				Input.action_release("dodge")
			if said.floors[a.wave] == 60 * 9: # by now anybody would have been down
				print("SLOW on floor %d at %s, cell %s, wants %s, %s, edge '%s', fall '%s'" % [a.wave, p.position, here, goal, a.Floors.theme(a.tower_seed, a.wave).name, p.edge.how, p.fall.how])
			said.wrong += int(p.position.y < a.floor_y(a.wave) - 9)
		was = p.position
		await physics_frame
	release()
	return said

var on_stairs := false
var searching := 0 # steps since the bot last saw a zombie
var was_at := Vector3.ZERO
var held_up := 0 # steps the bot walked against something, and below 0 the steps the bot still goes aside
var aside := "left"

# One step of a bot that shoots the nearest zombie in sight in the head, and goes up when the stairs are there.
func play(a, i: int) -> void:
	var p = a.player
	for k in 3: # a zombie sent the bot over the edge: up, or the zombie down
		var key: String = ["jump", "use", "melee"][k]
		if p.edge.hangs() and i % 12 == k * 4:
			Input.action_press(key)
		elif Input.is_action_pressed(key):
			Input.action_release(key)
	if p.edge.how:
		Input.action_release("shoot")
		return
	if a.next:
		Input.action_release("shoot")
		var foot := stairs_foot(a, a.wave)
		var up: int = a.stairs_of(a.wave).up
		for c: Vector2i in a.cells_of(a.stairs_of(a.wave).cells): # go around the stairs, not under the stairs. On a rig as well, where the bot once walked under the steps and out again for ever
			a.in_the_way(a.cell_center(c.x, c.y))
		var off := Vector2(p.position.x - foot.x, p.position.z - foot.z).length()
		on_stairs = off < 0.6 or on_stairs and (off < 2.5 or p.position.y > a.floor_y(a.wave) + 0.4) # pushed off the steps, the bot walked to and fro under the steps for ever
		var goal := foot
		var steps: Rect2i = a.stairs_of(a.wave).cells
		var here: Vector2i = a.cell_of(p.position)
		if i % 60 == 0: # what stands around the first step is on no map, and the bot walked against the headstones
			for stand: Node3D in get_nodes_in_group("shops"):
				for corner: Vector3 in [Vector3(0.6, 0, 0.6), Vector3(0.6, 0, -0.6), Vector3(-0.6, 0, 0.6), Vector3(-0.6, 0, -0.6)]:
					if a.cell_of(stand.global_position + corner) not in [a.cell_of(foot), here]:
						a.in_the_way(stand.global_position + corner)
		if on_stairs:
			goal = foot + Vector3(0, 0, up * a.CELL * 8)
		elif steps.has_point(here) and absf(p.position.z - foot.z) > 3 and p.position.y < a.floor_y(a.wave) + 0.4: # the stairs came down over the bot: out at the side first. The way to the foot begins outside, and the bot once walked against the low end of the ramp from below for ever
			var out: int = steps.end.x if here.x * 2 >= steps.position.x + steps.end.x - 1 else steps.position.x - 1
			if a.map.get(Vector2i(out, here.y), " ") != ".":
				out = steps.end.x + steps.position.x - 1 - out
			goal = a.cell_center(out, here.y)
		else:
			var route: Array = a.path(p.position, foot + Vector3.UP * a.floor_y(a.wave), true) # up here, not on a walkway below, and not under the low end of a ramp, where the bot would push on for ever
			if route.size() > 1:
				goal = a.cell_center(route[1].x, route[1].y)
		aim(p, Vector3(goal.x, p.camera.global_position.y, goal.z))
		if held_up >= 0: # the coffins and machines that come up then aren't on any map: the bot walked into a coffin until the bot's time was over
			held_up = held_up + 1 if p.position.distance_to(was_at) < 0.02 else 0
			if held_up > 20:
				held_up = -40
				aside = ["left", "right"].pick_random()
				Input.action_press(aside)
				Input.action_release("forward")
		else:
			held_up += 1
			if held_up == 0:
				Input.action_release(aside)
		was_at = p.position
		if held_up >= 0:
			Input.action_press("forward")
		return
	if held_up < 0:
		Input.action_release(aside)
	held_up = 0
	on_stairs = false
	Input.action_release("forward")
	var target = null
	for e in get_nodes_in_group("enemies"):
		var eye: Vector3 = p.camera.global_position
		if a.ray(eye, e.position + Vector3.UP * (0.4 if e.crawling else 1.45), a.WORLD).is_empty() \
			and (target == null or e.position.distance_to(p.position) < target.position.distance_to(p.position)):
			target = e
	searching = 0 if target else searching + 1
	if searching > 60 * 3: # no zombie comes in here, so the bot goes and looks for zombies
		var nearest = null
		for e in get_nodes_in_group("enemies"):
			if e.rising <= 0 and (nearest == null or e.position.distance_to(p.position) < nearest.position.distance_to(p.position)):
				nearest = e
		var route: Array = a.path(p.position, nearest.position, true) if nearest else []
		if route.size() > 1:
			var next_to: Vector3 = a.cell_center(route[1].x, route[1].y)
			aim(p, Vector3(next_to.x, p.camera.global_position.y, next_to.z))
			Input.action_press("forward")
	if target:
		aim(p, target.position + Vector3.UP * (0.4 if target.crawling else 1.45) if not target.giant else target.middle()) # the head, which shows over crates
		# Clicks, because the pistol needs clicks.
		if i % 12 < 6:
			Input.action_press("shoot")
		else:
			Input.action_release("shoot")
	else:
		Input.action_release("shoot")

# --- Dodging at the last moment, and pushing zombies over the edge ---

# A zombie strikes at the player, and the player dodges that many seconds before the blow lands. Returns the zombie.
func dodge_blow(a, p, kind: String, before: float, move: Vector2, at := Vector3(18, 0, 8), others := []):
	stand_at(a, p, at)
	p.stamina = 1.0
	p.dodging = 0.0
	var e = dummy(a, at + Vector3(0, 0, 1.5 if kind != "brute" else 1.9), kind)
	e.max_health = 100
	e.health = 100
	e.rotation.y = 0
	e.sees = true
	for o in others:
		o.reparent(a.game) # the other zombies have been made after everybody was cleared away
	await frames(2)
	e.attack = 0.0
	for i in 90:
		await physics_frame
		if e.strike < e.wind_up and e.wind_up + 0.06 - e.strike <= before:
			break
	p.dodge(move)
	return e

# Every place on this floor where a zombie could be pushed over: [where the zombie stands, which way is out].
func rims(a) -> Array:
	var all := []
	for at: Vector2i in a.map:
		if a.map[at] == ".":
			for way: Vector2i in a.Floors.WAYS:
				if a.map.get(at + way, " ") == " " and not a.Floors.kept_clear(at, a.wave):
					all.append([a.cell_center(at.x, at.y) + Vector3(way.x, 0, way.y) * 0.3 + Vector3.UP * (a.level.position.y + 0.02), Vector3(way.x, 0, way.y)])
	return all

func on_rim(a, p, kind: String, rim: Array):
	stand_at(a, p, rim[0] - rim[1] * 1.5)
	p.rotation.y = atan2(-rim[1].x, -rim[1].z)
	p.stamina = 1.0
	p.blow = 9.0
	var e = dummy(a, rim[0], kind)
	while a.debt.survives(e): # or the zombie may catch a ledge, or come back
		e.tag = randi()
	e.max_health = 100
	e.health = 100
	e.ground = a.level.position.y
	e.rotation.y = atan2(rim[1].x, rim[1].z)
	e.attack = 99.0
	await frames(2)
	return e
