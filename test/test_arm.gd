extends "res://test/test_fps.gd"
# A brute's arm (graft.gd): how the arm comes off, how the player's hand goes into the arm, what the arm does until the arm breaks, and everything that can get in between.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_arm.gd -- arm    With the name of a function after `arm`, only that function.

const Holds := preload("res://game/holds.gd")
const Throat := preload("res://game/throat.gd")
const Blades := preload("res://game/blades.gd")

func _initialize() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	a.wave = 1
	clear(a)
	for part: String in OS.get_cmdline_user_args().slice(1) if OS.get_cmdline_user_args().size() > 1 else ["coming_off", "putting_on", "fists", "walls", "clubs", "off_again", "only_here", "to_the_grave", "with_guns", "in_the_middle", "two_arms"]:
		await call(part, a, a.player)
	a.free()
	await finish()

func you(a, p, at := Vector3(18, 0, 20)) -> void:
	p.holds.drop("throat")
	p.graft2.gone()
	p.graft.gone()
	for b in get_nodes_in_group("arms"):
		b.remove_from_group("arms")
		b.queue_free()
	stand_at(a, p, at)
	a.alive = 50
	p.fall.how = ""
	p.fall.steady = 0.0
	p.down = false
	p.stamina = 1.0
	p.safe = -1.0
	p.guns.assign([a.Guns.make("pistol")])
	p.loadout.equip(0)

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

func arms() -> Array:
	return get_nodes_in_group("arms").filter(func(b: Node) -> bool: return not b.is_queued_for_deletion())

func lay(a, p, kind := "brute") -> RigidBody3D:
	return a.Graft.out_of_nothing(a, kind, p.position - p.basis.z * 1.4 + Vector3.UP * 0.5)

func wears(a, p, kind := "brute") -> void:
	you(a, p)
	p.graft.puts_on_at_once(kind)
	await frames(4)

func blocks(arm: Dictionary) -> int:
	return arm.upper.cells.count(1) + arm.lower.cells.count(1)

# --- How the arm comes off ---

func coming_off(a, p) -> void:
	# Shot at the shoulder until the shoulder gives
	you(a, p)
	var e = dummy(a, p.position - p.basis.z * 4, "brute")
	await frames(3)
	var shots := 0
	while not e.pieces[3].has("gone") and shots < 60:
		e.wound(3, Vector3(randf_range(-0.1, 0.1), e.pieces[3].size.y * 0.3, randf_range(-0.1, 0.1)), 40)
		await frames(2)
		shots += 1
	var off := arms()
	check(off.size() == 1 and e.pieces[8].has("gone"), "shot at the shoulder (%d times), a brute's arm falls in one piece, hand and all (%d)" % [shots, off.size()])
	if off:
		var arm_info: Dictionary = off[0].get_meta("arm")
		check(arm_info.kind == "brute" and arm_info.does == "fist" and arm_info.lower.cells.count(1) == arm_info.lower.full and arm_info.upper.cells.count(1) < arm_info.upper.full, "the arm's fist is whole and the arm's shoulder isn't (%d of %d blocks up there)" % [arm_info.upper.cells.count(1), arm_info.upper.full])
		check("you shot" not in p.graft.quality(off[0])[0], "and the tag doesn't scold you for that: %s" % [p.graft.quality(off[0])])
	# With the brute's hand shot full of holes first
	you(a, p)
	e = dummy(a, p.position - p.basis.z * 4, "brute")
	await frames(3)
	while e.pieces[8].get("left", 1.0) > 0.72:
		e.wound(8, Vector3(randf_range(-0.1, 0.1), randf_range(-0.25, 0.1), -0.1), 20)
		await frames(2)
	var left: float = e.pieces[8].left
	e.sever(3, Vector3.UP * 2)
	off = arms()
	check(off.size() == 1 and absf(float(off[0].get_meta("arm").lower.cells.count(1)) / off[0].get_meta("arm").lower.full - left) < 0.01, "a hand with holes stays like that (%.2f of the hand)" % left)
	var ragged: float = a.Graft.share(off[0].get_meta("arm")) if off else 0.0
	check(off.size() == 1 and "shoulder" in p.graft.quality(off[0])[0] and "clean" not in p.graft.quality(off[0])[0], "and the tag tells you where to aim: %s" % [p.graft.quality(off[0])])
	# A clean cut
	you(a, p)
	e = dummy(a, p.position - p.basis.z * 2, "brute")
	await frames(3)
	e.health = 1
	e.sever(5, Vector3.UP)
	check(arms().size() == 1 and a.Graft.share(arms()[0].get_meta("arm")) == 1.0 and ragged < 0.95, "and a cleanly cut arm is as good as before")
	# The arm lies there longer than anything else, and nothing pushes the arm out
	for k in 50:
		a.gib_body(a.mesh_box(Vector3.ONE * 0.1, a.coat), Transform3D(Basis(), Vector3(5, 1, 5)), AABB(-Vector3.ONE * 0.05, Vector3.ONE * 0.1), Vector3.UP)
	await frames(60 * 12)
	check(arms().size() == 1, "after 12 seconds and 50 other bits the arm still lies there")
	# The scythe takes arms off too
	var cut := 0
	for k in 12:
		you(a, p)
		e = dummy(a, p.position - p.basis.z * 1.8, "runner")
		await frames(2)
		var plane := Plane(Vector3.UP, e.pieces[3].mesh.global_position + Vector3.UP * 0.05)
		Blades.cut_limb(e, 3, plane if not plane.is_point_over(e.pieces[3].mesh.global_transform * e.pieces[3].hinge) else -plane, Vector3.RIGHT)
		cut += arms().filter(func(b: Node) -> bool: return b.get_meta("arm").does == "club").size()
	check(cut == 12, "a blade right through the arm leaves you one to beat enemies with (%d of 12)" % cut)
	# Only a brute's goes on. A walker's and a runner's are clubs, and a boss's is nothing to you
	for kind: String in ["walker", "runner", "boss", "hurler"]:
		you(a, p)
		e = dummy(a, p.position - p.basis.z * 2, kind)
		await frames(2)
		e.sever(3, Vector3.UP)
		check(arms().map(func(b: Node) -> String: return b.get_meta("arm").does) == ([] if kind in ["boss", "hurler"] else ["club"]), "a %s's arm: %s" % [kind, arms().map(func(b: Node) -> String: return b.get_meta("arm").does)])
	# A gargoyle's arm: raw flesh once the stone is off, and stone if the player breaks the arm off before
	for raw: bool in [true, false]:
		you(a, p)
		var g = a.Gargoyle.new() if "Gargoyle" in a else load("res://game/gargoyle.gd").new()
		g.arena = a
		g.kind = "gargoyle"
		g.position = p.position - p.basis.z * 4
		a.game.add_child(g)
		await frames(3)
		if raw:
			g.shed()
			g.sever(3, Vector3.UP)
		else:
			for k in 12:
				if not g.pieces[3].has("gone"):
					g.wound(3, Vector3(0, 0.1, 0), 60)
					await frames(1)
		check(arms().size() == 1 and arms()[0].get_meta("arm").does == "club" and arms()[0].get_meta("arm").upper.what[0] == ("gargoyle_raw" if raw else "gargoyle"), "a gargoyle's is a club, and %s (%d)" % ["raw flesh" if raw else "still stone if you shoot the arm off at the shoulder", arms().size()])
		if arms():
			p.graft.takes_club(arms()[0])
			var club = p.holds.on.club
			check(p.holds.has("club") and club.code < 256 and club.made[["arm", club.code]] != club.made.get(["arm", club.code_for("walker", 0, 0)]), "and the club is in your hand (%d)" % club.code)
			p.holds.drop("club")
		clear(a)
		a.alive = 50

# --- Putting the arm on ---

func putting_on(a, p) -> void:
	you(a, p)
	a.hud.known = {}
	var b := lay(a, p)
	await frames(30)
	check(p.grabs.what == "arm" and p.grabs.tag().begins_with("[F]"), "a tag tells you (%s, %s)" % [p.grabs.tag(), p.grabs.more()])
	var had: int = blocks(b.get_meta("arm"))
	await tap("use")
	check(p.graft.how == "taking" and p.holds.has("stump") and not is_instance_valid(b) or b.is_queued_for_deletion(), "F, and the arm is off the floor")
	var ammo: int = p.weapon().ammo
	Input.action_press("shoot")
	await frames(20)
	Input.action_release("shoot")
	check(p.weapon().ammo == ammo and p.graft.how == "taking", "your gun hangs in your other hand, and doesn't shoot")
	var secs := 0.0
	while p.graft.how == "taking" and secs < 4:
		await physics_frame
		secs += 1 / 60.0
	check(p.graft.worn() and p.graft.fingers.is_empty() and secs + 0.36 > 0.9 and secs + 0.36 < 1.4, "two shoves, the big hand closes, and the arm belongs to you (%.1f s)" % (secs + 0.36))
	check(blocks(p.graft.arm) == had and p.holds.has("graft") and p.holds.one_hand(), "the whole arm, and your gun is in one hand")
	await frames(30)
	var mesh: Node3D = p.graft.arm.lower.mesh
	check(mesh.visible and mesh.global_position.distance_to(p.camera.global_position) < 1.6, "you see the arm")
	# Hit while the player is putting the arm on
	for what: String in ["hit", "dodged"]:
		you(a, p)
		b = lay(a, p)
		await frames(20)
		await tap("use")
		await frames(50)
		if what == "hit":
			p.hurt(5, p.position + Vector3(0, 0, -2))
		else:
			await tap("dodge")
		await frames(3)
		check(p.graft.how == "" and arms().size() == 1 and not p.holds.has("stump") and blocks(arms()[0].get_meta("arm")) == had, "%s while putting the arm on, and the arm lies there again (%d)" % [what, arms().size()])
		await frames(30)
		check(p.hands[0].get_node("left").visible and p.one.much == 0, "and both your hands are on your gun")
	# Another one
	await wears(a, p)
	var old: int = p.graft.arm.lower.cells.count(1)
	p.graft.wear(Vector3.UP, 2.0)
	b = lay(a, p, "brute")
	await frames(20)
	check(p.grabs.what == "arm" and "instead" in p.grabs.tag(), "with one on, another is worth a look (%s)" % p.grabs.tag())
	await tap("use")
	await frames(110)
	check(p.graft.how == "on" and p.graft.arm.lower.cells.count(1) == old and arms().size() == 1 and arms()[0].get_meta("arm").lower.cells.count(1) < old, "and you've swapped: the old one lies there")
	arms()[0].queue_free()
	lay(a, p, "walker")
	p.camera.rotation.x = -0.7
	await frames(20)
	check(p.grabs.what not in ["arm", "club"], "but not for a club")
	# The player doesn't want a throat when the player looks down at that arm
	you(a, p)
	lay(a, p)
	dummy(a, p.position - p.basis.z * 1.5)
	for k in 60: # the zombie may be busy tripping over that arm
		await frames(1)
		if k > 15 and p.grabs.what == "throat":
			break
	var up_there: String = p.grabs.what
	p.camera.rotation.x = -0.75
	await frames(3)
	check(up_there == "throat" and p.grabs.what == "arm", "F takes what you look at: %s, %s" % [up_there, p.grabs.what])
	p.camera.rotation.x = 0
	# The arm comes to the player
	you(a, p)
	b = lay(a, p)
	b.position = p.position + Vector3(0, 0.4, -7)
	await frames(60 * 9)
	check(is_instance_valid(b) and b.position.distance_to(p.position) < 4.5, "the arm crawls along the floor to you (%.1f m left of 7)" % b.position.distance_to(p.position))

# --- What the arm does ---

func fists(a, p) -> void:
	await wears(a, p)
	var there := []
	for at: Vector3 in [Vector3(0, 0, -2), Vector3(0.4, 0, -3.4), Vector3(-0.5, 0, -5)]:
		var e = dummy(a, p.position + p.basis * at)
		e.health = 80
		e.max_health = 80
		there.append(e)
	await frames(2)
	var was: Array = there.map(func(e) -> Vector3: return e.position)
	var had: int = blocks(p.graft.arm)
	await tap("melee")
	await frames(28)
	var burst: bool = there[0].burst
	await frames(40)
	var went: Array = range(3).map(func(k: int) -> float: return there[k].position.distance_to(was[k]) if is_instance_valid(there[k]) else 99.0)
	check(went[0] > 5 and not burst, "V, and the zombie who stood there is gone, in one piece (%.1f m)" % went[0])
	check(went[1] > 1.0 or not there[1].parts.is_empty(), "and the zombies behind go over like skittles (%.1f, %.1f m)" % [went[1], went[2]])
	check(blocks(p.graft.arm) < had, "the blow cost the arm %d of the arm's %d blocks" % [had - blocks(p.graft.arm), had])
	# How many blows the arm lasts
	for kind: String in ["brute"]:
		await wears(a, p, kind)
		var blows := 0
		var meat := []
		var floats := false
		while p.graft.how == "on" and blows < 40:
			clear(a)
			a.alive = 50
			var e = dummy(a, p.position - p.basis.z * 1.8)
			e.position = p.position - p.basis.z * 1.8
			p.stamina = 1.0
			await frames(2)
			await tap("melee")
			await frames(56)
			blows += 1
			meat.append(p.graft.meat() if p.graft.how else -1)
			if p.graft.how:
				for part: Dictionary in [p.graft.arm.lower, p.graft.arm.upper]:
					floats = floats or a.Gore.loose(part.duplicate()).has(1)
		var lasts: int = p.graft.WAYS[kind].blows
		check(not floats, "and no flesh of a worn arm hangs in the air")
		check(absi(blows - lasts) <= 1, "a %s's lasts %d blows %s" % [kind, blows, meat])
		check(p.graft.how == "" and not p.graft.look and not p.holds.has("graft"), "and then the arm is gone")
	await frames(30)
	check(p.hands[0].get_node("left").visible and not p.limbs.palm.visible and p.one.much == 0, "and you have your own again")
	# What's in the way
	await wears(a, p)
	var cell: Vector2i = a.cell_of(p.position - p.basis.z * 2)
	a.map[cell] = "c"
	await tap("melee")
	await frames(30)
	check(a.map[cell] == ".", "through a crate")
	# Kept down: up and down on all of the zombies
	await wears(a, p)
	there = []
	for k in 6:
		var e = dummy(a, p.position + Vector3(2, 0, 0).rotated(Vector3.UP, k * TAU / 6))
		e.health = 200
		e.max_health = 200
		there.append(e)
	var high := 0.0
	Input.action_press("melee")
	for k in 100:
		await physics_frame
		high = maxf(high, p.position.y)
		if k == 40:
			Input.action_release("melee")
	var down: int = there.filter(func(e) -> bool: return not is_instance_valid(e) or not e.parts.is_empty() or e.health <= 0 or e.getting_up > 0).size()
	check(high > 0.8 and down == 6, "V kept down: both feet leave the floor (%.1f m), and all around you go flying (%d of 6)" % [high, down])
	# Off the roof
	await wears(a, p)
	p.rotation.y = PI / 2
	p.position = Vector3(18, 0, 20)
	for k in 60:
		if a.ray(p.position + Vector3.UP * 0.7, p.position + Vector3(-2.0, 0.7, 0), a.WORLD):
			break
		p.position.x -= 0.5
	var over = dummy(a, p.position + Vector3(-1.2, 0, 0))
	over.health = 300
	over.max_health = 300
	await frames(3)
	await tap("melee")
	var low := 0.0
	for k in 150:
		await physics_frame
		if not is_instance_valid(over):
			low = -99.0
			break
		low = minf(low, over.position.y)
	check(low < -3, "at the edge the arm sends zombies over the edge (%.1f)" % low)
	# A brute, and a boss, who can't be thrown
	await wears(a, p)
	var big = dummy(a, p.position - p.basis.z * 2.2, "brute")
	await frames(2)
	await tap("melee")
	await frames(30)
	check(big.thrown or not big.parts.is_empty(), "the arm throws another brute")
	await wears(a, p)
	big = dummy(a, p.position - p.basis.z * 2.6, "boss")
	await frames(2)
	var health: int = big.health
	await tap("melee")
	await frames(30)
	check(big.health < health and big.parts.is_empty(), "and only hurts a boss (%d)" % (health - big.health))
	# In rags the arm is weaker
	await wears(a, p)
	var whole: float = p.graft.strength()
	for k in 8:
		p.graft.wear(Vector3.UP)
	check(p.graft.strength() < whole * 0.75, "with less of the arm left the arm hits less hard (%.2f, %.2f)" % [whole, p.graft.strength()])
	# Round a throat
	await wears(a, p)
	var e = dummy(a, p.position - p.basis.z * 1.4)
	e.health = 300
	e.max_health = 300
	await frames(2)
	await tap("use")
	await frames(30)
	check(p.holds.has("throat") and p.graft.bent == 1.0 and p.graft.tip.distance_to(e.pieces[1].node.global_position) < 0.4, "the arm takes a zombie by the throat, with the arm's own fist (%.2f m off)" % p.graft.tip.distance_to(e.pieces[1].node.global_position))
	await tap("melee")
	await frames(20)
	check(e.health <= 0 and e.pieces[1].has("gone") and not p.holds.has("throat"), "and V closes the fist")
	await frames(20)
	check(p.holds.has("graft") and p.graft.bent == 0.0, "after that the arm obeys you again")

func walls(a, p) -> void:
	# Never through a wall, and a dummy behind a crate only once the crate is gone
	for what: String in ["haymaker", "pound"]:
		await wears(a, p)
		var wall := StaticBody3D.new()
		wall.collision_layer = a.WORLD
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(6, 3, 0.6)
		wall.add_child(shape)
		wall.position = p.position + Vector3(0, 1.5, -1.2)
		a.game.add_child(wall)
		var e = dummy(a, p.position + Vector3(0, 0, -2.3))
		e.health = 300
		e.max_health = 300
		await frames(3)
		await tap("melee", 40 if what == "pound" else 2)
		await frames(70)
		check(e.health == 300 and e.parts.is_empty(), "a %s doesn't go through a wall (%d)" % [what, e.health])
		wall.free()
	# In the air there's nothing to jump off, but the arm comes down harder
	var fell := []
	for high: float in [0.0, 4.0]:
		await wears(a, p)
		var e = dummy(a, p.position + Vector3(1.8, 0, 1.0))
		e.boss = false
		p.position.y += high
		var top: float = p.position.y
		Input.action_press("melee")
		for k in 90:
			await physics_frame
			top = maxf(top, p.position.y)
		Input.action_release("melee")
		fell.append([100000 - e.health, top - high])
	check(fell[1][1] < 0.6 and fell[1][0] > fell[0][0] * 1.4, "from up there the arm hits harder, and you don't jump off nothing %s" % [fell])
	# Out of breath
	var took := []
	for breath: float in [1.0, 0.0]:
		await wears(a, p)
		var e = dummy(a, p.position - p.basis.z * 1.8, "boss")
		await frames(2)
		p.stamina = breath
		p.winded = breath == 0
		await tap("melee")
		await frames(50)
		took.append(100000 - e.health)
	check(took[1] < took[0] * 0.6 and took[1] > 0, "without breath the arm is half as strong %s" % [took])

func clubs(a, p) -> void:
	you(a, p)
	var b := lay(a, p, "walker")
	await frames(20)
	check(p.grabs.what != "club", "one that lies there is nothing to you")
	p.camera.rotation.x = -0.75
	await frames(3)
	check(p.grabs.what == "club" and p.grabs.tag().begins_with("[F]"), "until you look at the club (%s)" % p.grabs.tag())
	await tap("use")
	await frames(30)
	p.camera.rotation.x = 0
	check(p.holds.has("club") and arms().is_empty() and p.holds.on.club.part == "arm0", "F, and the club is in your hand")
	var e = dummy(a, p.position - p.basis.z * 1.7)
	await frames(2)
	await tap("melee")
	await frames(20)
	check(e.health < 100000, "V, and the zombie has the club in the face (%d)" % (100000 - e.health))
	p.holds.drop("club")

func off_again(a, p) -> void:
	await wears(a, p)
	var had: int = blocks(p.graft.arm)
	await tap("use")
	await frames(60)
	check(p.graft.how == "on", "a tap of F does nothing to the arm")
	Input.action_press("use")
	await frames(75)
	check(p.graft.how == "" and arms().size() == 1 and blocks(arms()[0].get_meta("arm")) == had, "F kept down pulls your hand out, and the whole arm lies there (%d)" % arms().size())
	Input.action_release("use")
	await frames(30)
	check(p.hands[0].get_node("left").visible and p.one.much == 0, "and both your hands are on your gun")
	# Out of the way of what F buys
	await wears(a, p)
	p.graft.t = 0
	p.grabs.what = "shop"
	check(p.graft.says() == "", "the arm's tag says nothing while you're at a stand")

func only_here(a, p) -> void:
	await wears(a, p)
	a.stains.splat_count = 0
	p.graft.wakes = 0
	p.graft.wet = 6
	for k in 60 * 12: # running up and down
		p.dash = 1.0
		p.velocity = Vector3(0, 0, 6 if k / 60 % 2 else -6)
		await physics_frame
	check(a.stains.splat_count < 30, "the arm's knuckles don't cover the whole floor in blood (%d marks)" % a.stains.splat_count)
	p.dash = 0
	var kinds := {}
	for k in 60 * 100:
		p.graft.next_mood = minf(p.graft.next_mood, 1.0)
		await physics_frame
		kinds[p.graft.mood] = true
		if k == 60 * 20:
			var e = dummy(a, p.position + Vector3(12, 0, -14))
			e.set_physics_process(false)
		if kinds.size() > 2:
			break
	check(kinds.has("feels") and kinds.has("points"), "in a quiet moment the arm does what the arm likes %s" % [kinds.keys()])
	check(p.graft.look.visible, "and you see the arm")

# From floor 3 on whatever you shoot off crawls to a grave (rest.gd). A brute's tries to get to you first.
func to_the_grave(a, p) -> void:
	a.wave = 3
	you(a, p)
	a.rest.strays.clear()
	a.alive = 50
	var hole: Vector3 = a.cell_center(9, 4)
	for kind: String in ["brute", "walker"]:
		var e = dummy(a, p.position + Vector3(0, 0, -5), kind)
		await frames(2)
		e.sever(3, Vector3.UP)
		e.hurt(999999)
	await frames(60 * 6)
	var brute_arms: Array = arms().filter(func(b: Node) -> bool: return b.has_meta("worth") and b.get_meta("arm").i == 3)
	check(brute_arms.size() == 1 and brute_arms[0].has_meta("stray") and brute_arms[0].get_meta("stray").is_yours() and brute_arms[0].position.distance_to(p.position) < 4.0, "the brute's arm crawls like any part, but the brute's arm comes to you (%s)" % [brute_arms.map(func(b: Node) -> float: return b.position.distance_to(p.position))])
	check(a.rest.strays.any(func(s) -> bool: return s.mood == "crawls" and not s.b.has_meta("worth")), "and the other parts are on the way to the grave")
	if brute_arms:
		var s = brute_arms[0].get_meta("stray")
		check(s not in a.rest.at_boots(false), "your boot doesn't go for the arm")
		await frames(60 * 12)
		check(s.mood in ["crawls", "sinks"] or not is_instance_valid(s.b), "you don't want the arm, and off the arm goes (%s)" % s.mood)
		if is_instance_valid(s.b) and s.mood == "crawls":
			s.b.position = p.position + Vector3(0, 0.2, -1.4)
			await frames(1)
			p.graft.takes(s.b)
			await frames(3)
			check(p.graft.how == "taking" and s not in a.rest.strays, "but you can still steal the arm from the grave")
	p.graft.gone()
	a.wave = 1
	a.rest.strays.clear()

# --- Your gun meanwhile ---

func with_guns(a, p) -> void:
	var bad := []
	for id: String in a.Guns.ALL:
		for level: int in [0, 2]:
			await wears(a, p)
			p.guns.assign([a.Guns.make(id, level)])
			p.loadout.equip(0)
			var g: Dictionary = p.weapon()
			await frames(50)
			if not p.holds.has("graft") or p.one.much < 1:
				bad.append("%s %d: isn't in one hand" % [id, level])
			var ammo: int = g.ammo
			var other = dummy(a, p.position - p.basis.z * 2.1)
			await click()
			await frames(20)
			if g.ammo == ammo and p.heat <= 0 and other.health == 100000:
				bad.append("%s %d doesn't fire" % [id, level])
			clear(a)
			a.alive = 50
			if g.stats.mag and not g.stats.has("heat") and id != "bow":
				await frames(60)
				while p.reloading > 0:
					await physics_frame
				g.ammo = 0
				await tap("reload")
				await frames(4)
				var secs: float = p.reload_time
				await frames(int(secs * 30))
				var right: Node3D = p.limbs.hand_of(0)
				if p.reloading <= 0:
					bad.append("%s %d can't be reloaded" % [id, level])
				elif id != "pistol" and right != p.hands[0].get_node("left"):
					bad.append("%s %d: the wrong hand reloads" % [id, level])
				for side in 2:
					if p.limbs.arms[side][1].scale.z > 1.2:
						bad.append("%s %d: arm %d is %.2f too long" % [id, level, side, p.limbs.arms[side][1].scale.z])
				await frames(int(secs * 30) + 20)
				if g.ammo <= 0:
					bad.append("%s %d isn't reloaded" % [id, level])
			p.graft.gone()
			await frames(40)
			if not p.hands[0].get_node("right").visible or p.hands.size() == 1 and not p.hands[0].get_node("left").visible or p.one.much > 0:
				bad.append("%s %d: not in both hands again" % [id, level])
	check(bad.is_empty(), "every gun shoots and is reloaded with that arm on %s" % [bad.slice(0, 8)])
	# A blow comes before reloading
	await wears(a, p)
	p.guns.assign([a.Guns.make("rifle")])
	p.loadout.equip(0)
	await frames(50)
	p.weapon().ammo = 3
	await tap("reload")
	await frames(20)
	var busy: bool = p.graft.cradling()
	await tap("melee")
	await frames(5)
	check(busy and p.reloading <= 0 and p.graft.blow != "" and p.hands[0].get_node("right").visible, "V while you reload drops that, like any other blow")
	# Out of your way when you aim
	await wears(a, p)
	Input.action_press("aim")
	await frames(60)
	var fist: Vector3 = p.camera.global_transform.affine_inverse() * p.graft.tip
	check(p.aim == 1.0 and fist.y < -0.6, "you aim, and the arm hangs at your side %s" % fist)
	Input.action_release("aim")

# --- And everything that can happen ---

func in_the_middle(a, p) -> void:
	# A parasite
	await wears(a, p)
	var bug = a.Leech.new()
	bug.arena = a
	bug.position = p.position - p.basis.z * 2
	a.game.add_child(bug)
	bug.rising = 0
	p.bare = 99.0
	bug.latch()
	await frames(20)
	check(p.leech == bug and p.graft.how == "on" and not p.holds.has("graft") and p.graft.look.visible, "a parasite: both hands on the parasite, and one hand is the brute's")
	clear(a)
	a.alive = 50
	bug = null
	await frames(40)
	check(p.holds.has("graft"), "and then the arm is back")
	# Out of your pockets, and a can
	for what: String in ["drone", "soda"]:
		await wears(a, p)
		if what == "drone":
			p.kit.have[0] = "drone"
			await tap("kit1")
		else:
			p.kit.drink("skull")
		await frames(20)
		check(p.kit.how == what and not p.holds.has("graft"), "%s, with that arm on" % what)
		await frames(200)
		check(p.kit.how == "" and p.holds.has("graft"), "and back again")
	for d in p.kit.flying:
		if is_instance_valid(d):
			d.queue_free()
	p.kit.flying.clear()
	# The player's hand is half in the arm, and something bigger comes
	for what: String in ["knocked", "died", "floor", "wave"]:
		you(a, p)
		lay(a, p)
		await frames(15)
		await tap("use")
		await frames(30)
		match what:
			"knocked": p.fall.knocked(p.basis.z)
			"died":
				p.health = 1
				p.hurt(50, p.position + Vector3(0, 0, 2))
			"floor":
				a.go_to_floor(2)
				a.timer = INF
			"wave": p.fall.hit("down", p.basis.z)
		await frames(10)
		check(p.graft.how != "taking" or what == "floor", "%s while putting the arm on: %s" % [what, p.graft.how])
		a.over = false
		p.health = 100
		if what == "floor":
			a.go_to_floor(1)
			a.timer = INF
			await frames(5)
		await frames(30)
	# In the iron coffin the player doesn't see the arm
	await wears(a, p)
	p.kit.have[0] = "mech"
	await tap("kit1")
	await frames(400)
	var suit = p.kit.flying[0] if p.kit.flying else null
	check(suit != null and suit.mood == "open", "there's an iron coffin")
	if suit:
		p.position = suit.position + Vector3(0, 0, 1.6)
		suit.board()
		await frames(120)
		check(p.suit != null and not p.graft.look.visible and not p.holds.has("graft"), "inside the iron coffin that arm isn't there")
		suit.get_off()
		await frames(150)
		check(p.graft.how == "on" and p.holds.has("graft"), "and when you're out the arm is back")
		suit.queue_free()
		p.kit.flying.clear()
	# The KABOOM: up against the light, down on your back, and still there
	await wears(a, p)
	a.kaboom(Vector3.BACK)
	await frames(180)
	var way: Vector3 = p.camera.global_transform.affine_inverse() * p.graft.tip
	check(p.graft.shields() and way.z < -0.6 and absf(way.y) < 0.6, "the arm goes up against the light %s" % way)
	await frames(60 * 16)
	check(p.graft.how == "on" and p.fall.how == "" and p.holds.has("graft"), "and after the wave the arm is still on")
	# A necromancer raises the brute the arm belonged to
	you(a, p)
	var e = dummy(a, p.position - p.basis.z * 2, "brute")
	await frames(2)
	e.sever(3, Vector3.UP)
	e.hurt(200000)
	await frames(90)
	var b: RigidBody3D = arms()[0]
	b.position = p.position - p.basis.z * 1.2 + Vector3.UP * 0.2
	p.graft.takes(b)
	await frames(100)
	if is_instance_valid(e) and e.can_rise():
		e.rise_again()
		await frames(30)
	check(p.graft.how == "on" and (not is_instance_valid(e) or e.pieces[3].has("gone")), "the brute the arm belonged to gets up without the arm")
	# The player dies with the arm on
	await wears(a, p)
	p.health = 1
	p.safe = 0
	p.hurt(50, p.position + p.basis.z * 2)
	await frames(30)
	check(p.last.how != "" and p.graft.how == "on", "the zombies get you with the arm on (%s, %s)" % [p.last.how, p.graft.how])
	var on_gun := 0
	var seen := 0
	for k in 240:
		await frames(1)
		if p.last.how == "drags" and p.holds.has("graft"):
			seen += 1
			var eyes: Transform3D = p.camera.global_transform.affine_inverse()
			on_gun += int([p.graft.arm.upper.mesh, p.graft.arm.lower.mesh].any(func(m: Node3D) -> bool: return (eyes * m.global_position).x > -0.1) or (eyes * p.graft.tip).x > 0)
	print("dragged with the arm on: ", seen, " frames, before the gun in ", on_gun)
	check(on_gun <= seen / 20, "and the arm lies beside you, not on your gun (%d of %d)" % [on_gun, seen])
	p.last.stops()
	p.fall.how = ""
	p.graft.gone()

# --- Two arms (TWO ARMS on the dead tree) ---

func two_arms(a, p) -> void:
	var Nails = a.Nails
	# Without the tree the second arm takes the place of the first
	await wears(a, p)
	check(p.graft.next() == p.graft, "without the tree a second arm only takes the place of the first arm")
	Nails.open.append("arms")
	var second = lay(a, p)
	await frames(4)
	p.camera.rotation.x = -0.75
	await frames(4)
	check("other hand" in p.graft.prompt(second), "with the tree the tag says where the second arm goes: %s" % p.graft.prompt(second))
	await tap("use", 3)
	p.camera.rotation.x = 0
	var secs := 0.0
	while p.graft2.how != "on" and secs < 4:
		secs += 1 / 60.0
		await frames(1)
	await frames(10)
	check(p.graft.how == "on" and p.graft2.how == "on" and p.holds.has("graft") and p.holds.has("graft_right"), "F puts the second arm on the right (%.1f s)" % secs)
	var eyes: Transform3D = p.camera.global_transform.affine_inverse()
	check((eyes * p.graft.tip).x < -0.1 and (eyes * p.graft2.tip).x > 0.1 and p.graft2.look.visible, "one fist on each side %s %s" % [eyes * p.graft.tip, eyes * p.graft2.tip])
	check(p.stowed == 1.0 and not p.holds.can_you(Holds.SHOOT) and p.holds.can_you(Holds.DODGE | Holds.MOVE | Holds.JUMP), "and the gun is put away")
	# Each mouse button is one fist
	check(p.graft2.says().begins_with("[CLICK]"), "the tag begins with the left fist: %s" % p.graft2.says())
	for of: Array in [["shoot", p.graft, p.graft2], ["aim", p.graft2, p.graft]]:
		clear(a)
		a.alive = 50
		var e = dummy(a, p.position - p.basis.z * 1.8)
		var was: Vector3 = e.position
		var ammo: int = p.weapon().ammo
		var had: Array = [blocks(of[1].arm), blocks(of[2].arm)]
		p.stamina = 1.0
		await frames(2)
		await tap(of[0])
		await frames(60)
		check(not is_instance_valid(e) or e.position.distance_to(was) > 4, "%s: the enemy flies" % of[0])
		check(blocks(of[1].arm) < had[0] and blocks(of[2].arm) == had[1] and p.weapon().ammo == ammo and p.aim == 0, "and only that fist wears down (%d, %d)" % [had[0] - blocks(of[1].arm), had[1] - blocks(of[2].arm)])
	for key: String in ["shoot", "aim"]: # a second time each
		await tap(key)
		await frames(60)
	check(p.graft2.says().begins_with("[V]"), "and after two blows with each fist the tag teaches the slam: %s" % p.graft2.says())
	# Both together
	for how: String in ["V", "both buttons"]:
		clear(a)
		a.alive = 50
		var around := []
		for k in 8:
			around.append(dummy(a, p.position + Vector3(cos(k * TAU / 8), 0, sin(k * TAU / 8)) * 3.4))
		p.stamina = 1.0
		var had: Array = [blocks(p.graft.arm), blocks(p.graft2.arm)]
		await frames(2)
		if how == "V":
			await tap("melee")
		else:
			Input.action_press("shoot")
			await frames(3)
			Input.action_press("aim")
			await frames(3)
		await frames(3)
		check(p.graft.blow == "raised" and p.graft2.blow == "raised" and p.velocity.y > 2, "%s: both fists go up, and the player jumps" % how)
		for key: String in ["shoot", "aim"]:
			Input.action_release(key)
		await frames(100)
		var left: int = around.filter(func(e: Variant) -> bool: return is_instance_valid(e) and e.health > 0 and e.parts.is_empty() and not e.thrown).size()
		check(left == 0, "and the slam throws everybody near (%d still stand)" % left)
		check(blocks(p.graft.arm) < had[0] and blocks(p.graft2.arm) < had[1], "both arms wear down")
	# Pockets need both hands, and the arms come back
	p.kit.have.assign(["drone", ""])
	await tap("kit1")
	await frames(8)
	check(p.kit.how == "drone" and not p.holds.has("graft_right") and not p.holds.has("graft"), "both hands for a drone out of the pocket")
	await frames(110)
	check(p.kit.how == "" and p.holds.has("graft_right") and p.holds.has("graft") and p.graft2.look.visible, "and then both arms are back")
	# The left arm is gone: the right arm goes over, and the gun comes back
	var right: int = blocks(p.graft2.arm)
	p.graft.falls_off(Vector3(-2, 2, 0))
	await frames(40)
	check(p.graft2.how == "" and p.graft.how == "on" and blocks(p.graft.arm) == right and p.stowed < 0.1, "with the left arm gone the right arm goes to the left, and the gun is back (%.1f)" % p.stowed)
	check(p.holds.can_you(Holds.SHOOT) and not p.holds.has("graft_right") and p.hands[0].get_node("right").visible, "and the gun shoots")
	# F kept down takes the right arm off first
	p.graft2.puts_on_at_once("brute")
	for b in arms():
		b.remove_from_group("arms")
	await frames(20)
	Input.action_press("use")
	await frames(70)
	Input.action_release("use")
	check(p.graft2.how == "" and p.graft.how == "on", "F kept down takes the right arm off first")
	# Until both arms are bones
	p.graft2.puts_on_at_once("brute")
	await frames(10)
	for k in 30:
		if p.graft2.how == "" and p.graft.how == "":
			break
		stand_at(a, p, Vector3(18, 0, 20)) # each blow throws the player back a step
		p.stamina = 1.0
		clear(a)
		a.alive = 50
		dummy(a, p.position - p.basis.z * 1.8)
		await tap("aim" if p.graft2.how else "melee")
		await frames(56)
	await frames(30)
	check(p.graft.how == "" and p.graft2.how == "" and not p.limbs.palm.visible and p.stowed == 0, "both arms break in the end, and the player has both hands and the gun (%s, %s, %.1f)" % [p.graft.how, p.graft2.how, p.stowed])
	Nails.open.erase("arms")
