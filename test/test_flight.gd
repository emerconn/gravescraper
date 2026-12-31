extends "res://test/test_fps.gd"
# The player is thrown (flight.gd): kicking off things with an empty gravity gun, hanging from a friend's gravity gun, and flying.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_flight.gd -- flight    With the name of a function after `flight`, only that function.

func _initialize() -> void:
	var a: Node3D = await new_game(true)
	a.timer = INF
	clear(a)
	var began := Time.get_ticks_msec()
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else ["kicking", "onto_enemies", "off_the_side", "hanging_there", "being_thrown", "over_edge", "in_the_middle", "with_captive", "sawed", "up_there", "fair", "seen", "with_boots", "onto_a_wall", "anywhere", "killed"]:
		await call(part, a, a.player)
		print("TIME ", part, " ", (Time.get_ticks_msec() - began) / 1000)
	a.free()
	await finish()

func you(a, p, at := Vector3(18, 0, 20)) -> void:
	stand_at(a, p, at)
	a.alive = 50
	p.fall.how = ""
	p.fall.steady = 0.0
	p.down = false
	p.stamina = 1.0
	p.safe = -1.0
	p.max_health = 100
	p.flight.kept_out = 0.0
	p.edge.grip = 1.0
	if p.guns[0].id != "gravity" or p.guns[0].fit or p.guns.size() > 1:
		p.guns.assign([a.Guns.make("gravity")])
		p.loadout.equip(0)
	p.guns[0].ammo = 4
	p.guns[0].reserve = 24
	p.reloading = 0
	p.cooldown = 0
	p.caught = []
	p.drawn = 9.0
	for s in [p.wrist, p.arms, p.kick, p.shove, p.neck, p.body, p.torso]:
		s.at = Vector3.ZERO
		s.speed = Vector3.ZERO
	p.drift = Vector3.ZERO

func fire(p) -> void:
	p.click = 0.15
	await frames(2)

# Until you're down again: [how high, how far, seconds]
func flown(p, most := 6.0) -> Array:
	var from: Vector3 = p.position
	var top := from.y
	var t := 0
	while p.flight.how and t < most * 60:
		await physics_frame
		top = maxf(top, p.position.y)
		t += 1
	var off: Vector3 = (p.position - from) * Vector3(1, 0, 1)
	return [top - from.y, off.length(), t / 60.0, off]

func kicking(a, p) -> void:
	you(a, p)
	await frames(3)
	var hud = a.hud
	hud.known.erase("kicked_off")
	p.camera.rotation.x = -1.45
	await frames(20)
	check("Kick yourself" in p.grabs.tag(), "looking at the floor with that gun, the gun's tag says what the gun does: %s" % p.grabs.tag())
	await fire(p)
	check(p.flight.how == "leaps" and p.guns[0].ammo == 3 and p.velocity.y > 8, "the gun kicks you off the floor, for a whole charge")
	var went := await flown(p)
	check(went[0] > 3.6 and went[0] < 5.5, "a shot straight down throws you straight up (%.1f m)" % went[0])
	check(p.fall.how == "lands" and p.fall.helpless() and p.is_on_floor(), "and you come down hard")
	await frames(16)
	check(p.fall.hand != null and p.head.position.y < 1.0, "on a knee and a fist (%.2f m)" % p.head.position.y)
	check(p.collision_mask == p.MEETS and not p.holds.has("lifted"), "with everything as before")
	await frames(80)
	check(p.fall.how == "" and p.holds.can_you(p.Holds.MOVE | p.Holds.DODGE | p.Holds.USE) and p.head.position.y > 1.4 and p.fall.hand == null, "and a second later you're going again %s" % [[p.fall.how, p.holds.now(), p.head.position.y, p.fall.hand]])
	# Down before the player the shot throws the player backwards, and off a wall as well
	var far := []
	for pitch: float in [-1.1, -0.85, -0.7]:
		you(a, p)
		p.camera.rotation.x = pitch
		await frames(10)
		await fire(p)
		went = await flown(p)
		far.append(went[1])
		check(went[3].dot(p.basis.z) > 0 and went[1] > 3.5, "a shot at the floor before you throws you backwards (%.1f m far, %.1f m high)" % [went[1], went[0]])
	check(far.max() > 7.0 and far.max() < 11.5, "and never further than that (%.1f m)" % far.max())
	# Not from too far, and only once
	you(a, p)
	p.camera.rotation.x = -0.4
	await frames(10)
	check(p.flight.off_what().is_empty(), "the floor over there is too far")
	p.camera.rotation.x = -1.4
	await frames(4)
	await fire(p)
	await frames(24)
	p.camera.rotation.x = -1.4
	check(p.flight.how == "leaps" and p.flight.off_what().is_empty(), "and in the air there's no second one")
	await flown(p)
	# A zombie in between is a zombie to pick up
	you(a, p)
	var e = dummy(a, p.position - p.basis.z * 1.3)
	p.camera.rotation.x = -0.4
	await frames(4)
	check(p.flight.off_what().is_empty(), "a zombie in between is still picked up")
	await fire(p)
	check(p.flight.how == "" and e in p.caught, "and floats")
	clear(a)
	p.caught = []

func onto_enemies(a, p) -> void:
	you(a, p)
	var all := []
	for k in 6:
		all.append(dummy(a, p.position + p.basis.z * (7.0 + k % 3) + p.basis.x * (k / 3 * 1.4 - 0.7)))
	for e in all:
		e.health = 200
	p.camera.rotation.x = -0.95
	await frames(8)
	await fire(p)
	await flown(p)
	await frames(30)
	var hit := all.filter(func(e) -> bool: return not is_instance_valid(e) or e.health < 200 or e.parts)
	check(hit.size() >= 3, "you land among the zombies, and %d of 6 know about the landing" % hit.size())
	check(all.any(func(e) -> bool: return not is_instance_valid(e) or e.parts), "zombies knocked down")
	await frames(40)
	# A boss is something to kick off too
	you(a, p)
	a.wave = 5
	var ram = dummy(a, p.position - p.basis.z * 3.0, "boss")
	await frames(3)
	var before: int = ram.health
	check(p.flight.off_what().get("who") == ram, "a boss is too big to pick up")
	await fire(p)
	check(p.flight.how == "leaps" and p.velocity.dot(p.basis.z) > 5, "so you go")
	await flown(p)
	check(ram.health < before, "and the ram felt that kick")
	clear(a)
	a.wave = 1

# Out over the street, and back.
func off_the_side(a, p) -> void:
	you(a, p)
	await frames(2)
	var there: Array = p.edge.nearest()
	var e: Dictionary = there[1]
	var ends := []
	for back: bool in [false, true]:
		you(a, p)
		p.position = there[0] - e.off * 1.5
		p.rotation.y = atan2(e.off.x, e.off.z) # with your back to the street
		p.camera.rotation.x = -0.9
		await frames(6)
		await fire(p)
		if back:
			Input.action_press("forward")
		var out := 0.0
		var t := 0
		while p.flight.how and t < 400:
			await physics_frame
			t += 1
			out = maxf(out, (p.position - e.foot).dot(e.off))
		Input.action_release("forward")
		ends.append([p.edge.how, out])
		check(back or out > 0.8, "the fence doesn't stop you (%.1f m out)" % out)
		if p.edge.how:
			await frames(130)
	check(ends[1][0] in ["over", "hangs", ""] and ends[1][1] < ends[0][1], "steering back you hardly leave the roof %s" % [ends[1]])
	check(ends[0][0] in ["over", "hangs"], "and if you do nothing you do as well %s" % [ends[0]])
	# Wherever the player stands with the back to the edge, one mistake never kills the player, not even with the key held that the player was backing off with
	var where := []
	for near: float in [0.6, 1.1, 2.0, 3.0, 4.2, 5.5]:
		for key: String in ["", "back"]:
			for pitch: float in [-0.7, -1.0]:
				you(a, p, there[0] - e.off * (near - 0.5))
				p.rotation.y = atan2(e.off.x, e.off.z)
				p.camera.rotation.x = pitch
				if key:
					Input.action_press(key)
				await frames(3)
				var over_edge: bool = "over the edge" in p.grabs.tag()
				await fire(p)
				await flown(p)
				Input.action_release(key if key else "back")
				where.append([near, key, pitch, p.edge.how, over_edge])
				if p.edge.how:
					p.edge.ends()
	check(where.all(func(w: Array) -> bool: return w[3] != "falls"), "your own gun never throws you to your death %s" % [where.filter(func(w: Array) -> bool: return w[3] == "falls")])
	check(where.any(func(w: Array) -> bool: return w[3] == "over") and where.any(func(w: Array) -> bool: return w[3] == ""), "sometimes you hang there and sometimes you're on the roof")
	check(where.filter(func(w: Array) -> bool: return w[3] == "over" and not w[4]).size() <= 3, "and the tag says so before %s" % [where.filter(func(w: Array) -> bool: return w[3] == "over" and not w[4])])
	# Out over the street the player can still mean to go out
	you(a, p, there[0] - e.off * 0.6)
	p.rotation.y = atan2(e.off.x, e.off.z)
	p.camera.rotation.x = -0.9
	await frames(3)
	await fire(p)
	await frames(20)
	Input.action_press("back")
	var far_out := 0.0
	while p.flight.how:
		await physics_frame
		far_out = maxf(far_out, (p.position - e.foot).dot(e.off))
	Input.action_release("back")
	check(far_out > 4.0, "pressing the key out there takes you out over the street (%.1f m)" % far_out)
	await until_down(p)
	await until_down(p)
	# While you hang there
	you(a, p)
	p.position = there[0]
	p.edge.goes(e, "blow")
	await hangs_there(p)
	check(p.edge.hangs(), "you hang there")
	p.rotation.y = atan2(e.off.x, e.off.z)
	p.camera.rotation.x = -1.35
	await frames(20)
	check(not p.flight.off_what().is_empty(), "and the wall below is something to kick off")
	await fire(p)
	check(p.flight.how == "leaps" and p.edge.how == "", "the shot takes you off the stone")
	Input.action_press("forward")
	await flown(p)
	Input.action_release("forward")
	await frames(3)
	check(p.edge.how == "" and p.is_on_floor(), "and up, over the parapet (%s)" % [p.edge.how if p.edge.how else p.fall.how])
	await until_down(p)
	# And when you fall
	you(a, p)
	p.position = there[0]
	p.edge.goes(e, "blow")
	await hangs_there(p)
	p.edge.lets_go()
	await frames(20)
	p.rotation.y = atan2(-e.off.x, -e.off.z) # away from the wall and down, so the shot throws the player up and to the wall
	p.camera.rotation.x = -1.2
	var deep: float = p.edge.eyes.y
	await frames(3)
	await fire(p)
	check(p.flight.how == "leaps" and p.velocity.y > 9, "falling, you kick off the air")
	Input.action_press("back")
	await flown(p)
	Input.action_release("back")
	check(p.edge.how in ["over", "hangs"] or p.is_on_floor() and p.edge.how == "", "and the kick saves you (from %.1f m, %s)" % [deep, p.edge.how])
	await until_down(p)

# On the stone, and turned to the stone.
func hangs_there(p) -> void:
	for k in 200:
		await physics_frame
		if p.edge.how == "hangs" and p.edge.turned >= 1 and p.edge.looks <= 0:
			break
	await frames(10)

func until_down(p) -> void:
	for k in 300:
		if p.last.how == "falls": # the long fall has a separate test file (test_last.gd)
			p.last.stops()
		if p.edge.how != "falls" and p.edge.how != "over":
			break
		await physics_frame
	if p.edge.how:
		p.edge.ends()

func hanging_there(a, p) -> void:
	you(a, p)
	await frames(3)
	check(p.flight.lifted(-1, p.position + Vector3(0, 3.2, -3)), "a friend's gun has you")
	await frames(60)
	check(p.position.y > 1.2 and p.flight.how == "lifted", "off your feet (%.1f m)" % p.position.y)
	check(p.holds.can_you(p.Holds.SHOOT) and not p.holds.can_you(p.Holds.MOVE) and not p.holds.can_you(p.Holds.USE), "you can only shoot")
	p.guns.assign([a.Guns.make("smg")])
	p.loadout.equip(0)
	var e = dummy(a, p.position * Vector3(1, 0, 1) - p.basis.z * 5)
	p.drawn = 9.0
	for k in 120:
		p.camera.look_at(e.middle())
		p.camera.rotation.y = 0
		p.camera.rotation.z = 0
		Input.action_press("shoot")
		await physics_frame
	Input.action_release("shoot")
	check(e.health < 100000 and p.flight.how == "lifted", "and you do (%d)" % (100000 - e.health))
	clear(a)
	Input.action_press("left")
	await frames(30)
	check(p.flight.how == "lifted", "a moment of kicking isn't enough")
	await frames(40)
	Input.action_release("left")
	check(p.flight.how != "lifted", "a second is")
	await flown(p)
	check(p.is_on_floor() and p.edge.how == "" and p.collision_mask == p.MEETS, "and you drop")
	check(not p.flight.lifted(-1, Vector3(18, 3, 20)), "nobody has you again right away")

func being_thrown(a, p) -> void:
	var lift := func(at: Vector3) -> void:
		p.flight.kept_out = 0.0
		p.flight.lifted(-1, at + Vector3(0, 2.2, 0))
		await frames(60)
	you(a, p)
	await lift.call(p.position)
	var row := []
	for k in 4:
		row.append(dummy(a, p.position * Vector3(1, 0, 1) + Vector3(0, 0, 3.0 + k * 1.6)))
		row[k].health = 300
	var from: Vector3 = p.position
	p.flight.thrown([Vector3(from.x, 0.95, from.z + 10)], true, from + Vector3(0, 1, -4))
	check(p.flight.how == "flies", "off you go")
	await frames(10)
	check(p.velocity.length() > 19, "fast (%.0f m/s)" % p.velocity.length())
	var feet: Vector3 = p.limbs.feet[0].at
	var ahead: float = (feet - p.position - Vector3.UP * p.EYES).dot(p.flight.way)
	check(ahead > 0.9, "boots first (%.2f m)" % ahead)
	var went := await flown(p)
	await frames(20)
	went[1] = ((p.position - from) * Vector3(1, 0, 1)).length()
	check(went[1] > 7 and p.is_on_floor(), "you get there (%.1f m)" % went[1])
	var hurt := row.filter(func(x) -> bool: return not is_instance_valid(x) or x.health < 300)
	check(hurt.size() >= 3, "through %d of the 4 in between" % hurt.size())
	check(p.health == 100, "and the flight costs you nothing")
	# You steer a little
	var ends := []
	for key: String in ["left", "right"]:
		you(a, p, Vector3(12, 0, 20))
		await lift.call(p.position)
		p.rotation.y = PI
		p.flight.thrown([Vector3(12, 0.95, 38)], true, Vector3(12, 1.6, 16))
		Input.action_press(key)
		await flown(p)
		Input.action_release(key)
		ends.append(p.position.x)
	check(absf(ends[0] - ends[1]) > 2.0, "and steer the flight a little %s" % [ends])
	# A brute is no wall, but nearly
	you(a, p)
	await lift.call(p.position)
	var brute = dummy(a, Vector3(18, 0, 28), "brute")
	p.flight.thrown([Vector3(18, 1.0, 32)], true, p.position - p.basis.z * -3)
	for k in 60:
		await physics_frame
		if p.flight.how != "flies":
			break
	check(p.flight.how == "leaps" and p.velocity.z < 0 and brute.health < 100000, "off a brute's chest")
	await flown(p)
	check(p.is_on_floor() and p.position.z < 28, "you bounce")
	clear(a)

# The friend's throw missed.
func over_edge(a, p) -> void:
	for n: int in [1, 4]:
		if n > 1:
			a.go_to_floor(n)
			await frames(5)
		you(a, p)
		await frames(2)
		var there: Array = p.edge.nearest()
		var e: Dictionary = there[1]
		var stand: Vector3 = there[0] - e.off * 3
		for high: float in [1.6, 2.6]:
			you(a, p, stand)
			p.flight.lifted(-1, stand + Vector3.UP * (1.1 + high))
			await frames(50)
			p.flight.thrown([p.position + Vector3.UP * 0.9 + e.off * 20], false, stand - e.off * 4)
			await flown(p)
			check(p.edge.how in ["over", "hangs"], "thrown over the edge of floor %d you get a hand on the edge (%s)" % [n, p.edge.how])
			await frames(60)
			check(p.edge.hangs() and p.position.y > a.floor_y(n) - 1, "and hang there")
			# Out of there with a friend's gun
			check(p.flight.lifted(-1, stand + Vector3.UP * 3), "a friend's gun picks you off the stone")
			await frames(60)
			check(p.edge.how == "" and a.is_roof(p.position) and p.position.y > a.floor_y(n) + 0.5, "and holds you over the roof %s" % [[p.position - there[0], e.off, e.pane, p.flight.how, p.edge.how]])
			p.flight.dropped()
			await flown(p)
	# Falling
	you(a, p)
	var there: Array = p.edge.nearest()
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	await frames(60)
	p.edge.lets_go()
	await frames(30)
	check(p.flight.lifted(-1, there[0] + Vector3.UP * 3 - there[1].off * 2), "and out of the air")
	await frames(110)
	check(p.edge.how == "" and p.position.y > a.floor_y(a.wave) + 0.5, "back up here")
	p.flight.dropped()
	await flown(p)
	a.go_to_floor(1)
	await frames(5)

# Whatever comes between, you end up somewhere.
func in_the_middle(a, p) -> void:
	var wrong := []
	var whens := {leaps = func() -> void:
			p.camera.rotation.x = -1.2
			await frames(8)
			await fire(p)
			await frames(14),
		lifted = func() -> void:
			p.flight.lifted(-1, p.position + Vector3.UP * 3)
			await frames(50),
		flies = func() -> void:
			p.flight.lifted(-1, p.position + Vector3.UP * 3)
			await frames(50)
			p.flight.thrown([Vector3(18, 1.6, 36)], true, p.position)
			await frames(8)}
	for when: String in whens:
		for what: String in ["kaboom", "parasite", "knocked", "blow", "rope", "gone", "new floor", "dodge", "swap", "reload"]:
			if a.wave != 1:
				a.go_to_floor(1)
				await frames(4)
			you(a, p)
			await frames(2)
			await whens[when].call()
			if p.flight.how != when:
				wrong.append("%s: no %s (%s) %s %s %s" % [what, when, p.flight.how, p.position, p.fall.how, p.holds.now()])
			match what:
				"kaboom": p.fall.struck(Vector3.FORWARD)
				"parasite":
					var l = dummy(a, p.position, "leech")
					if l.can_latch():
						l.latch()
				"knocked": p.fall.knocked(Vector3.FORWARD)
				"blow":
					p.safe = -1
					p.hurt(30, p.position + Vector3.RIGHT)
				"rope": p.holds.take("rope", RefCounted.new())
				"gone": p.flight.anchor = Vector3.INF
				"new floor": a.go_to_floor(3 if a.wave != 3 else 1)
				"dodge": await tap("dodge")
				"swap": p.loadout.equip(0)
				"reload": await tap("reload")
			if when == "lifted" and what in ["blow", "dodge", "swap", "reload", "parasite"]:
				await frames(10)
				if p.flight.how != "lifted":
					wrong.append("%s lets go of you" % what)
			p.flight.dropped()
			for k in 420:
				await physics_frame
				if p.flight.how == "" and p.fall.how == "" and p.is_on_floor():
					break
			if p.leech:
				p.leech.slip()
			if p.flight.how or not p.is_on_floor() or p.edge.how or p.collision_mask != p.MEETS or p.holds.has("lifted") or p.position.y < a.floor_y(a.wave) - 0.3:
				wrong.append("%s, then %s: %s, %s, at %s, %s" % [when, what, p.flight.how, p.edge.how, p.position, p.fall.how])
	check(wrong.is_empty(), "whatever comes between, you're on your feet again %s" % [wrong.slice(0, 8)])
	a.go_to_floor(1)
	await frames(5)
	# Without health, and with a friend who could help
	you(a, p)
	p.flight.lifted(-1, p.position + Vector3.UP * 3)
	await frames(50)
	p.down = true
	p.fall.knock_down(Vector3.FORWARD)
	await frames(2)
	check(p.flight.how != "lifted", "nobody holds you when you're down")
	await frames(90)
	check(p.is_on_floor() and p.flight.how == "" and p.fall.how == "down", "and you lie on the floor")
	p.down = false
	p.fall.how = ""

func tap(key: String, n := 2) -> void:
	Input.action_press(key)
	await frames(n)
	Input.action_release(key)

# With a zombie by the throat: the zombie flies with the player, and goes over the edge with the player.
func with_captive(a, p) -> void:
	you(a, p)
	p.guns.assign([a.Guns.make("gravity")])
	var e = dummy(a, p.position - p.basis.z * 1.4)
	await frames(2)
	p.Grabs.Throat.new(p, e)
	await frames(20)
	check(p.holds.has("throat"), "you have the zombie by the throat")
	p.camera.rotation.x = -1.3
	await frames(10)
	await fire(p)
	check(p.flight.how == "leaps" and p.holds.has("throat"), "and fly with the zombie in your hand")
	var before: int = e.health
	await flown(p)
	await frames(30)
	check(not p.holds.has("throat") and is_instance_valid(e) and e.health < before, "the zombie comes down under you")
	you(a, p)
	await frames(2)
	var there: Array = p.edge.nearest()
	p.position = there[0] - there[1].off * 1.2
	p.rotation.y = atan2(-there[1].off.x, -there[1].off.z) + PI / 2
	e = dummy(a, p.position - p.basis.z * 1.4)
	await frames(2)
	p.Grabs.Throat.new(p, e)
	await frames(20)
	p.position = there[0]
	p.edge.goes(there[1], "blow")
	await frames(60)
	check(p.edge.hangs() and not p.holds.has("throat"), "over the edge with the zombie")
	check(p.edge.below.size() == 1 and p.edge.below[0].e == e and e.position.y < 0.0, "and the zombie hangs on your leg (%.1f m)" % e.position.y)
	p.edge.lets_go()
	await frames(30)
	check(is_instance_valid(e) and (e.clutch != null or e.parts), "and falls when you do")
	await until_down(p)
	clear(a)

func sawed(a, p) -> void:
	you(a, p)
	p.guns.assign([a.Guns.make("sawed_off")])
	p.loadout.equip(0)
	await frames(40)
	p.velocity.y = p.JUMP
	await frames(14)
	p.camera.rotation.x = -0.9
	p.guns[0].ammo = 2
	p.cooldown = 0
	var before: Vector3 = p.velocity
	await fire(p)
	check(p.velocity.dot(p.basis.z) > 2.5 and p.velocity.y > before.y + 2, "a sawed-off in the air throws you about (%s)" % p.velocity)
	await frames(80)

# Up onto a walkway of a rig, four metres off, with the player's back to the walkway.
func up_there(a, p) -> void:
	a.go_to_floor(3)
	await frames(5)
	var made := 0
	var tried := 0
	for d: Vector3i in a.rig.rig.decks:
		if d.y != 1 or tried >= 6:
			continue
		for w: Vector2i in a.Floors.WAYS:
			var at := Vector2i(d.x, d.z)
			if range(1, 4).all(func(k: int) -> bool: return a.map.get(at - w * k, " ") == "." and Vector3i(at.x - w.x * k, 1, at.y - w.y * k) not in a.rig.rig.decks) and Vector3i(at.x + w.x, 1, at.y + w.y) in a.rig.rig.decks:
				you(a, p, a.cell_center(at.x - w.x * 2, at.y - w.y * 2) + Vector3.UP * (a.floor_y(3) + 0.05))
				p.rotation.y = atan2(w.x, w.y)
				p.camera.rotation.x = -1.15
				await frames(8)
				await fire(p)
				await flown(p)
				await frames(4)
				tried += 1
				made += int(p.position.y > a.floor_y(3) + 2.8)
				break
	check(tried > 0 and made >= tried / 2, "you get up onto a walkway with one kick (%d of %d)" % [made, tried])
	a.go_to_floor(1)
	await frames(5)

# Hanging there is no hiding place, and the gun does what the player points the gun at.
func fair(a, p) -> void:
	# Enemies can get at the player while the player hangs there, and on the player's knee
	you(a, p)
	p.flight.lifted(-1, p.position + Vector3.UP * 2.4)
	await frames(60)
	p.hurt(12, p.position + Vector3.RIGHT)
	check(p.health == 88 and p.flight.how == "lifted", "hanging from a friend's gun enemies can hurt you (%d)" % p.health)
	p.health = 100
	p.flight.dropped()
	await flown(p)
	you(a, p)
	p.camera.rotation.x = -1.45
	await frames(3)
	await fire(p)
	await flown(p)
	check(p.fall.how == "lands" and not p.fall.spared(), "on your knee nobody waits for you")
	p.camera.rotation.x = -1.45
	await frames(24)
	p.camera.rotation.x = -1.45
	check(p.fall.armed() and p.flight.off_what().is_empty(), "you can shoot, but not kick off again before you're up")
	p.hurt(12, p.position + Vector3.RIGHT)
	check(p.health == 88, "and enemies can hurt you there (%d)" % p.health)
	await frames(60)
	p.camera.rotation.x = -1.45
	await frames(3)
	check(not p.flight.off_what().is_empty(), "once you're up you can")
	# On your back after a KABOOM your eyes are half a metre up, and the floor is always near
	you(a, p)
	p.fall.struck(Vector3.FORWARD)
	for k in 420:
		if p.fall.t > 5.4:
			break
		await physics_frame
	p.guns[0].ammo = 4
	p.camera.rotation.x = -0.45
	await frames(3)
	check(p.fall.how == "down" and p.fall.armed() and p.flight.off_what().is_empty(), "on your back the gun can't kick you off")
	var e = dummy(a, p.position - p.basis.z * 2.4)
	await fire(p)
	check(p.flight.how == "" and e in p.caught, "but the gun still picks zombies up")
	p.caught = []
	p.fall.how = ""
	clear(a)
	# A generator's cord
	you(a, p)
	a.go_to_floor(4)
	await frames(6)
	you(a, p, a.goal.rigs[0].global_position + a.goal.rigs[0].global_basis * Vector3(0, 0, 1.1) if a.goal and "rigs" in a.goal else p.position)
	p.kit.pull_cord(a.goal, 0)
	await frames(20)
	check(p.kit.how == "cord", "you pull a cord")
	p.flight.lifted(-1, p.position + Vector3.UP * 2.0)
	await frames(3)
	check(p.kit.how == "" and p.flight.how == "lifted", "not from up there")
	p.flight.dropped()
	await flown(p)
	a.go_to_floor(1)
	await frames(6)
	# With the headstone on the gun the floor is where the gun gets stones
	you(a, p)
	p.guns.assign([a.Guns.make("gravity", 0, "stone")])
	p.loadout.equip(0)
	p.drawn = 9.0
	var did := []
	for pitch: float in [-0.3, -0.5, -0.65, -0.9]:
		p.cooldown = 0
		p.guns[0].ammo = 4
		p.camera.rotation.x = pitch
		await frames(4)
		await fire(p)
		did.append(p.flight.how == "" and p.smith.stone != null)
		p.smith.drop_stone()
		await frames(3)
	check(did.all(func(ok: bool) -> bool: return ok), "a headstone comes out of the floor before you %s" % [did])
	p.cooldown = 0
	p.camera.rotation.x = -1.4
	await frames(4)
	await fire(p)
	check(p.flight.how == "leaps" and p.smith.stone == null, "and at your own boots the gun throws you")
	await flown(p)

# You see where you're going.
func seen(a, p) -> void:
	you(a, p)
	p.rotation.y = 0.0
	for k in 5:
		dummy(a, p.position + p.basis.z * (6.6 + k % 2) + p.basis.x * (k * 0.6 - 1.2))
	p.camera.rotation.x = -0.95
	await frames(4)
	await fire(p)
	await frames(34)
	check(absf(angle_difference(p.rotation.y, PI)) < 0.35, "your body turns round to the zombies you'll come down on (%.2f)" % p.rotation.y)
	check(p.camera.rotation.x > -0.8, "and your head comes up (%.2f)" % p.camera.rotation.x)
	await flown(p)
	await frames(20)
	check(p.camera.rotation.x > -0.5 and p.head.rotation.x + p.camera.rotation.x > -0.75, "you look up at what you've done (%.2f)" % (p.head.rotation.x + p.camera.rotation.x))
	await frames(60)
	clear(a)
	you(a, p)
	p.rotation.y = 0.0
	p.camera.rotation.x = -0.95
	await frames(4)
	await fire(p)
	await frames(6)
	for k in 30: # the mouse
		p.camera.rotation.x -= 0.02
		await physics_frame
	check(absf(p.rotation.y) < 0.1 and p.camera.rotation.x < -1.2, "with nobody there you don't turn, and you can look where you like")
	await flown(p)
	p.camera.rotation.x = 0

# What a thrown friend is worth, high up as well.
func with_boots(a, p) -> void:
	for n: int in [1, 24]:
		var row := []
		you(a, p)
		a.wave = n
		for k in 6:
			row.append(dummy(a, p.position + Vector3(0, 0, 4.0 + k * 1.5)))
			row[k].health = int(80 * row[k].toughness(n))
			row[k].max_health = row[k].health
		p.flight.lifted(-1, p.position + Vector3.UP * 2.0)
		await frames(50)
		p.flight.thrown([p.position * Vector3(1, 0, 1) + Vector3(0, 0.95, 13)], true, p.position)
		await flown(p)
		await frames(40)
		var dead := row.filter(func(x) -> bool: return not is_instance_valid(x) or x.health <= 0)
		check(dead.size() >= 2, "on floor %d the first zombies burst on your boots (%d of 6 dead)" % [n, dead.size()])
		clear(a)
	# With a blade
	you(a, p)
	a.wave = 1
	p.guns.assign([a.Guns.make("scythe")])
	p.loadout.equip(0)
	var cut := []
	for k in 6:
		cut.append(dummy(a, p.position + Vector3([-0.9, 0.9][k % 2], 0, 4.0 + k * 1.5)))
		cut[k].health = 60
		cut[k].max_health = 60
	p.flight.lifted(-1, p.position + Vector3.UP * 2.0)
	await frames(50)
	p.flight.thrown([p.position * Vector3(1, 0, 1) + Vector3(0, 0.95, 13)], true, p.position)
	await flown(p)
	await frames(30)
	var halves := cut.filter(func(x) -> bool: return not is_instance_valid(x) or x.health <= 0 or x.crawling) # some zombies only lose the legs
	check(halves.size() >= 5, "with a scythe you mow down %d of 6" % halves.size())
	clear(a)
	# A brute goes down on a knee, and doesn't go wild from the hit
	you(a, p)
	var brute = dummy(a, p.position + Vector3(0, 0, 8), "brute")
	p.flight.lifted(-1, p.position + Vector3.UP * 2.0)
	await frames(50)
	p.flight.thrown([p.position * Vector3(1, 0, 1) + Vector3(0, 1.0, 12)], true, p.position)
	await flown(p)
	await frames(20)
	check(brute.kneeling > 0.9 and brute.rage <= 0, "a brute goes down on a knee (%.1f)" % brute.kneeling)
	await frames(130)
	check(brute.kneeling < 0.1 and brute.wild < 0.1, "and gets up again")
	clear(a)

# On top of a railing, a wall or a pile nobody can stay. The player slips off and never hangs in the air there: on the railing of a shaft the player once flew against the
# same railing for ever.
func onto_a_wall(a, p) -> void:
	var wrong := []
	var tops := {rail = 0, shaft = 0, wall = 0}
	for n: int in [4, range(6, 40).filter(func(k: int) -> bool: return a.Floors.shell(a.tower_seed, k) == "rig")[0], 14]:
		a.go_to_floor(n)
		a.timer = INF
		a.to_spawn = 5
		await frames(4)
		clear(a)
		var spots := []
		for c: Vector2i in a.map:
			if a.map[c] in "#c":
				spots.append(["wall", a.cell_center(c.x, c.y)])
			elif a.map[c] == ".":
				for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if a.rig and a.map.get(c + way, " ") == " ":
						for far: float in [0.96, 1.2, 1.42]: # and just beyond the rim, over the shaft
							for along: float in [-0.7, 0.0, 0.7]:
								spots.append(["rail" if far < 1 else "shaft", a.cell_center(c.x, c.y) + Vector3(way.x, 0, way.y) * far + Vector3(way.y, 0, way.x) * along])
		var had := {rail = 0, shaft = 0, wall = 0}
		for s: Array in spots:
			var foot: Vector3 = s[1] + Vector3.UP * a.floor_y(n)
			var top: Dictionary = a.ray(foot + Vector3.UP * 4, foot, a.SOLID)
			if not top or top.position.y < foot.y + 0.8 or top.position.y > foot.y + 3.5 or had[s[0]] > 7:
				continue
			had[s[0]] += 1
			tops[s[0]] += 1
			you(a, p, top.position + Vector3.UP * 2.0)
			p.flight.lifted(-1, p.position + Vector3.UP)
			await frames(2)
			p.position = top.position + Vector3.UP * 2.0
			p.flight.thrown([top.position + Vector3.UP * 0.6], true, p.position + Vector3.UP)
			var went := await flown(p, 7.0)
			if p.flight.how:
				wrong.append([n, s[0], p.flight.how, p.position - foot, p.velocity, went[2]])
				p.flight.ends()
			p.edge.ends()
	check(tops.rail > 5 and tops.wall > 9 and wrong.is_empty(), "thrown onto the top of a railing, a wall or a pile you slip off, and never hang in the air there (%s) %s" % [tops, wrong.slice(0, 6)])

# From everywhere, in every direction, by yourself and by a friend. You're always somewhere you can be.
func anywhere(a, p) -> void:
	var said := {}
	var wrong := []
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = SphereShape3D.new()
	ask.shape.radius = 0.25
	ask.collision_mask = a.WORLD | a.GRATE
	var floors := [1, 2, 3, 4, 6, 7, 8, 9, 11, 12]
	for n: int in floors:
		a.go_to_floor(n)
		a.timer = INF # no zombies in the way
		a.to_spawn = 5 # and the floor is never won, or the player lands on the next floor
		await frames(4)
		clear(a)
		var kind := "rig" if a.rig else "hall" if a.shell else "roof"
		var cells: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == ".")
		for k in 24:
			var c: Vector2i = cells.pick_random()
			you(a, p, a.cell_center(c.x, c.y) + Vector3.UP * (a.floor_y(n) + 0.05))
			await frames(2)
			p.rotation.y = randf() * TAU
			var how := "kicked"
			if k % 2:
				how = "thrown"
				p.flight.lifted(-1, p.position + Vector3.UP * randf_range(1.5, 3.5))
				await frames(30)
				var dir := Vector3(randfn(0, 1), randfn(0, 0.35), randfn(0, 1)).normalized()
				var from: Vector3 = p.position + Vector3.UP
				var hit: Dictionary = a.ray(from, from + dir * 26, a.WORLD | a.ROOF)
				p.flight.thrown([hit.position + hit.normal * 0.6 if hit else from + dir * 26], not hit.is_empty(), from)
			else:
				p.camera.rotation.x = randf_range(-1.5, -0.75)
				await frames(6)
				await fire(p)
			if not p.flight.how:
				wrong.append("floor %d: never left" % n)
			var from: Vector3 = p.position
			var went := await flown(p, 7.5)
			if a.studio: # where the dead audience throws a player out of the seats (live.gd)
				await frames(4)
				await flown(p, 4.0)
			await frames(6)
			for t in 40: # you may skid off a crate
				if p.edge.how or p.is_on_floor():
					break
				await physics_frame
			var ends: String = p.edge.how if p.edge.how else "feet" if p.is_on_floor() else "?"
			said[kind + " " + ends] = said.get(kind + " " + ends, 0) + 1
			if p.edge.how:
				await until_down(p)
				await frames(8)
			ask.transform.origin = p.position + Vector3.UP * 0.9
			var inside: bool = not p.get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()
			var cell: Vector2i = a.cell_of(p.position)
			var high: float = p.position.y - a.floor_y(n)
			var ok: bool = ends != "?" and not inside and p.collision_mask == p.MEETS and (a.rig and [Vector3.ZERO, Vector3(0.4, 0, 0), Vector3(-0.4, 0, 0), Vector3(0, 0, 0.4), Vector3(0, 0, -0.4)].any(func(o: Vector3) -> bool: return a.rig.holds(p.position + o)) or a.map[cell] not in " #" and high > -0.2 and high < 1.8)
			if not ok and not (ends != "feet" and high > -0.2 and high < 1.8): # hanging there you have no body up here
				wrong.append("floor %d (%s), %s from %s: %s at %s (%s), %.1f m high%s %s %.1f s" % [n, kind, how, from, ends, p.position, a.map[cell], high, ", inside something" if inside else "", [p.flight.how, p.fall.how, p.velocity, a.next, a.ray(p.position + Vector3.UP * 0.3, p.position + Vector3.DOWN * 0.4, a.SOLID).get("collider")], went[2]])
	check(wrong.is_empty(), "from everywhere and in every direction you end up on your feet, hanging or falling %s %s" % [said, wrong.slice(0, 3)])
	for w: String in wrong.slice(0, 12):
		print("  FAIL ", w)
	a.go_to_floor(1)

# The last test, because the player dies.
func killed(a, p) -> void:
	you(a, p)
	p.camera.rotation.x = -0.85
	await frames(4)
	await fire(p)
	await frames(12)
	a.over = true
	while p.flight.how:
		await physics_frame
	var lies: Vector3 = p.position
	await frames(50)
	check((p.position - lies).length() < 1.4, "dead you come down like a sack (%.1f m further)" % (p.position - lies).length())
