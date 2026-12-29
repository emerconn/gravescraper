extends "res://test/test_chaos.gd"
# HANGMAN'S ROPE in the middle of everything (ropes.gd): the bot of test_chaos.gd always has the gun, shoots ropes at whatever is there, and more
# ropes tie any two things together, while the console sets off all the rest. After each minute the bot has to be able to finish the floor and climb on.
#   -- snarl         one game of a minute, for scripts/test.sh
#   -- snarl 7 3     seed 7, three minutes

const ROPED := [101]

var old := {} # enemy who hangs outside alive on a rope: for how long
var knots := 0 # how many ropes had both ends stuck
var tied := {}

func snarl() -> void:
	var args := Array(OS.get_cmdline_user_args())
	for which: int in ROPED if args.size() < 3 else [int(args[1])]:
		knots = 0
		await chaos(which, 1 if args.size() < 3 else int(args[2]))
		check(knots > 3, "and ropes were tied all the time (%d)" % knots)

# Right into the first floor, or half of the minute is over in the lobby.
func begins() -> void:
	pass

func dress_up() -> void:
	super()
	p.guns[0] = a.Guns.make("hangman", r.randi() % 3, pick(["", "", "gallows", "fuse"]))
	p.loadout.equip(0)
	if r.randf() < 0.5:
		order("give hook")

func something() -> void:
	var k := r.randf()
	if k < 0.4:
		for n in r.randi_range(1, 4):
			ties()
	elif k < 0.47: order("rope " + pick(["edge", "crowd", "hang", "wall"]))
	elif k < 0.53:
		note("rope and shot")
		p.weapon().ammo = 2
		press("shoot", 4)
	elif k < 0.57:
		note("yanks")
		a.ropes.yanks()
	elif k < 0.6:
		note("blade")
		a.ropes.slashed(p.camera.global_position, -p.camera.global_basis.z, 3)
	elif k < 0.63: # the player falls with the rope in the gun
		order("floor %d" % r.randi_range(2, 9))
		note("falls on the rope")
		rope_and_edge()
	elif k < 0.66: order(pick(["ride", "saddle", "worm", "bridge", "floor 7", "freefall", "bell"]))
	else: super()

func rope_and_edge() -> void:
	var there: Array = p.edge.nearest() if not p.edge.how and not p.suit else []
	if not there or p.weapon().id != "hangman":
		return
	p.weapon().ammo = 2
	p.position = there[0] - there[1].off * 1.5
	turn_to(there[0] - there[1].off * 5)
	p.shots.shoot(p.weapon())
	create_timer(0.7).timeout.connect(func() -> void:
		if is_instance_valid(a) and not p.edge.how and not p.suit and p.holds.now().is_empty() and not a.over:
			p.edge.goes(there[1], "blow")
			p.edge.grip = 0.05)

# An end of a rope: an enemy, a wall, the floor, a crate, or whatever lies about.
func an_end() -> Variant:
	var all := get_nodes_in_group("enemies").filter(func(e) -> bool: return e.pieces.size() > 1 and e.is_inside_tree() and not e.is_queued_for_deletion())
	if all and r.randf() < 0.65:
		var e = pick(all)
		var there: Array = range(e.pieces.size()).filter(func(i: int) -> bool: return not e.pieces[i].has("gone") and is_instance_valid(e.pieces[i].get("mesh")))
		return [e, pick(there)] if there else null
	var dead := get_nodes_in_group("bodies").filter(func(e) -> bool: return e.get("pieces") is Array and e.pieces.size() > 1 and e.pieces[0].has("part"))
	if dead and r.randf() < 0.3:
		return [pick(dead), 0]
	var way := Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 0.6), r.randf_range(-1, 1)).normalized()
	var hit: Dictionary = a.ray(p.camera.global_position, p.camera.global_position + way * 30, a.AIR | a.ROOF)
	return hit if hit else null

func ties() -> void:
	var one: Variant = an_end()
	var two: Variant = an_end()
	if one == null or two == null or a.over:
		return
	note("rope from %s to %s" % [one[0].kind if one is Array else "wall", two[0].kind if two is Array else "wall"])
	var rope = a.ropes.strings(one, two, r.randf_range(1.0, 6.0) if r.randf() < 0.3 else 0.0)
	for e in rope.ends: # a crate comes loose
		if e.kind == "fixed" and a.map.get(a.cell_of(e.spot - e.normal * 0.15)) == "c" and e.spot.y < a.floor_y(a.wave) + 1.5:
			e.crate = a.cell_of(e.spot - e.normal * 0.15)
			rope.winds = true

func step() -> void:
	await super()
	if not is_instance_valid(a) or not is_instance_valid(p):
		return
	for rope in a.ropes.all:
		if rope.tied >= 0 and rope.id not in tied:
			tied[rope.id] = true
			knots += 1
		if not rope.at[0].is_finite() or not rope.at[6].is_finite() or not rope.at[-1].is_finite():
			wrong("a rope is nowhere", "%s %s" % [rope.ends[0].kind, rope.ends[1].kind])
			a.ropes.all.erase(rope)
			return
		if rope.tied > rope.LASTS + 1 or rope.going and rope.age > rope.gone_at + 1:
			wrong("a rope never ends", "%s %s, tied %.1f" % [rope.ends[0].kind, rope.ends[1].kind, rope.tied])
			a.ropes.all.erase(rope)
			return
	if clock % 30 == 0:
		var now := {}
		for e in get_nodes_in_group("enemies"):
			if e.health > 0 and e.parts and a.ropes.has_hold(e) and not a.is_roof(e.position):
				now[e.get_instance_id()] = old.get(e.get_instance_id(), 0) + 1
				if now[e.get_instance_id()] == 50:
					wrong("an enemy hangs outside alive for 25 seconds", "%s hp %d at %s" % [e.kind, e.health, e.position - a.level.position])
		old = now
	if a.ropes.line.mood and p.edge.how != "falls" and Engine.get_physics_frames() - a.ropes.line.stepped > 2 and a.ropes.held and a.ropes.line.by_friend:
		wrong("the rope of a fall long gone")
