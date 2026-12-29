extends "res://test/test_fps.gd"
# How long a fight with a boss takes for a player who aims about as well as a person, with what a player usually has on that floor. No suite, but
# the numbers behind Boss.health (notes/bosses.md).
#   docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/duels.gd -- <floor> <boss> <usual, mini or strong> <dice>
# The floor is a real one, with the boss and all the zombies who come along. The bot walks, reloads, misses and shoots zombies who get close first.

const Boss := preload("res://game/boss.gd")
const WOBBLE := 0.035 # radians that the bot's aim is off, most of the time less
const SLOWEST := 60 * 420 # steps

# By floor: [gun, Pack-a-Punch level, attachment, upgrades]. A floor earns about one purchase (earn in arena.gd): 6,000 up to floor 5, 18,000 up to floor 10, 30,000 up to floor 15.
const HAS := {
	usual = {5: ["smg", 0, "tape", []], 10: ["rifle", 1, "bayonet", ["hands"]], 15: ["rifle", 2, "bayonet", ["hands", "deep"]], 20: ["minigun", 2, "harness", ["hands", "deep"]], 25: ["minigun", 2, "harness", ["hands", "deep"]]},
	mini = {5: ["smg", 1, "", ["deep"]], 10: ["minigun", 1, "", ["hands"]], 15: ["minigun", 2, "", ["hands", "deep"]], 20: ["minigun", 2, "harness", ["hands", "deep"]]}, # the gun that every bot of whole runs bought
	strong = {5: ["smg", 1, "", ["deep"]], 10: ["rifle", 2, "bayonet", ["hands", "deep"]], 15: ["minigun", 2, "harness", ["hands", "deep"]], 20: ["minigun", 2, "harness", ["hands", "deep", "trophies"]], 25: ["minigun", 2, "harness", ["hands", "deep", "trophies"]]},
}

func _init() -> void:
	deaf()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	seed(hash(args))
	var n := int(args[0])
	var tower := int(args[3]) * 1000
	while Boss.who(tower, n) != args[1]:
		tower += 1
		if tower % 1000 == 999: # only the ram comes on floor 5
			print("DUEL no %s on floor %d" % [args[1], n])
			quit()
			return
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.tower_seed = tower
	a.Gore.at_once = true
	root.add_child(a)
	await frames(5)
	a.go_to_floor(n)
	var p = a.player
	var has: Array = HAS[args[2]][n]
	p.guns.assign([a.Guns.make(has[0], has[1], has[2])])
	for perk: String in has[3]:
		p.perks.append(perk)
	p.loadout.equip(0)
	var steps := 0
	var fight := 0 # steps since the boss could be hurt
	var blows := 0
	var lost := 0
	var wander := Vector2.ZERO
	var phases := [0, 0, 0]
	var said := {}
	var target = null
	var aims_since := 0
	var side := 1.0
	while steps < SLOWEST and (not a.boss or not is_instance_valid(a.boss) or a.boss.health > 0):
		steps += 1
		await physics_frame
		var before: int = p.health
		if p.health < p.max_health / 2: # a person would have found cover, or a medkit
			p.health = p.max_health
		if p.health < said.get("health", p.health):
			blows += 1
			lost += said.health - p.health
		said.health = p.health
		if before <= 0 or p.down:
			p.down = false
			p.health = p.max_health
		var g: Dictionary = p.weapon()
		if g.stats.has("reserve"):
			g.reserve = maxi(g.reserve, g.stats.mag) # there's an ammo crate
		var boss = a.boss if is_instance_valid(a.boss) else null
		if boss and boss.rising <= 0:
			fight += 1
			phases[boss.chief.phase] += 1
		if p.edge.how or p.last.how:
			p.last.stops()
			p.edge.ends()
			var c: Vector2i = a.map.keys().filter(func(at: Vector2i) -> bool: return a.map[at] in ".SH").pick_random()
			p.position = a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(n) + 0.05)
			p.velocity = Vector3.ZERO
		wander = (wander + Vector2(randfn(0, 1), randfn(0, 1)) * WOBBLE * 0.35) * 0.94
		var eye: Vector3 = p.camera.global_position
		var best = null
		var nearest := 9.0
		for e in get_nodes_in_group("enemies"):
			if e == boss or e.boss or e.rising > 0:
				continue
			var far: float = e.position.distance_to(p.position)
			if far < nearest and a.ray(eye, e.position + Vector3.UP * 1.2, a.WORLD).is_empty():
				nearest = far
				best = e
		var at := Vector3.INF
		if boss and (best == null or nearest > 5.0) and boss.rising <= 0:
			var spots: Array = [boss.nearest_to(p.position) + Vector3.UP, boss.middle()] if boss.giant else [boss.pieces[0].mesh.global_position, boss.pieces[1].mesh.global_position]
			if boss.giant and boss.kind == "climber":
				spots = [boss.hands[0].at, boss.hands[1].at, boss.head_at]
			spots = spots.filter(func(to: Vector3) -> bool: return a.ray(eye, to, a.WORLD).is_empty())
			if spots:
				best = boss
				at = spots[steps / 150 % spots.size()]
		if best and at == Vector3.INF:
			at = best.position + Vector3.UP * (0.4 if best.crawling else 1.3)
		aims_since = aims_since + 1 if best == target else 0
		target = best
		if at != Vector3.INF:
			aim(p, at)
			p.rotation.y += wander.x
			p.camera.rotation.x += wander.y
			var auto: bool = g.stats.get("auto", false)
			if aims_since > 18 and (auto or steps % 14 < 7):
				Input.action_press("shoot")
			else:
				Input.action_release("shoot")
		else:
			Input.action_release("shoot")
		# The bot keeps walking, back from whatever is close and towards the boss when there's nothing to shoot at
		if steps % 50 == 0:
			side = [-1.0, 1.0].pick_random()
		var way := Vector3.ZERO
		var there: Variant = boss.position if boss else null
		if at == Vector3.INF and there != null:
			var route: Array = a.path(p.position, there, true)
			if route.size() > 1:
				var c: Vector3 = a.cell_center(route[1].x, route[1].y)
				way = (c - p.position) * Vector3(1, 0, 1)
				p.rotation.y = atan2(-way.x, -way.z)
				p.camera.rotation.x = 0
			press("forward", route.size() > 1)
			press("back", false)
			press("left", false)
			press("right", false)
		else:
			var ahead: bool = a.is_roof(p.position + p.basis.z * 2.0)
			press("back", nearest < 5.0 and ahead)
			press("forward", false)
			press("left", side < 0 and a.is_roof(p.position - p.basis.x * 2.5))
			press("right", side > 0 and a.is_roof(p.position + p.basis.x * 2.5))
	print("DUEL floor %d %s %s: %.0f s (%s), health %d, hit %d times for %d" % [n, args[1], args[2], fight / 60.0, " ".join(phases.map(func(s: int) -> String: return "%.0f" % (s / 60.0))), a.boss.max_health if is_instance_valid(a.boss) else 0, blows, lost])
	for key: String in ["forward", "back", "left", "right", "shoot"]:
		Input.action_release(key)
	a.free()
	await finish()

func press(key: String, on: bool) -> void:
	if on:
		Input.action_press(key)
	else:
		Input.action_release(key)
