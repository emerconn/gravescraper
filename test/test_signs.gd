extends "res://test/test_edge.gd"
# What's written on your view (signs.gd): one tag, one arrow, never on each other or on anything else, and each lesson only a few times.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_signs.gd -- signs    With the name of a function at the end, only the named function.

const Staff := preload("res://game/staff.gd")
const Prize := preload("res://game/prize.gd")

# An enemy has the player, and the tag says so.
class Has extends RefCounted:
	func let_go() -> void: pass
	func says() -> String: return "[V] BEAT THE ENEMY OFF YOU"

func _initialize() -> void:
	var a: Node3D = await new_game()
	a.timer = INF
	for part: String in Array(OS.get_cmdline_user_args()).filter(has_method) if OS.get_cmdline_user_args().size() > 1 else ["blood_on_the_eyes", "left_below", "beside_writing", "everywhere_at_once", "hanging_enemies", "never_on_each_other", "what_matters_now", "own_lines_only", "a_few_times", "tag_waits", "from_your_grave", "clear_letters", "photographs", "the_version", "dead_with_a_mouse"]:
		clear(a)
		await call(part, a, a.player)
	if is_instance_valid(a):
		a.free()
	await frames(3)
	var left := prints.filter(func(w: WeakRef) -> bool: return w.get_ref() != null).size()
	check(left == 0, "nothing is left of the pictures in the grave once the next climb begins, or every death costs memory (%d of %d)" % [left, prints.size()])
	await finish()

var prints := [] # of the last death

func on(a, p, n: int) -> void:
	a.tower_seed = no_derrick(a, n)
	a.go_to_floor(n)
	a.timer = INF
	a.to_spawn = 0
	clear(a)
	a.alive = 50
	p.god = true
	p.health = 40 # so your heart and that number are there
	p.max_health = 100
	a.hud.known = {}
	a.hud.signs.rests.clear()
	a.hud.signs.read.clear()
	await frames(20)

# What touches a tag or an arrow.
func touching(a) -> Array:
	var all: Dictionary = a.hud.signs.all()
	var bad := []
	for mine: String in ["tag", "arrow", "friend"]:
		if mine not in all:
			continue
		if not Rect2(Vector2.ZERO, a.hud.slate.size).encloses(all[mine]):
			bad.append("%s off the screen" % mine)
		for what: String in all:
			if what != mine and all[mine].intersects(all[what]) and not (what == "watchers" and all[mine].position.y > 52):
				bad.append("%s on %s" % [mine, what])
	return bad

# Everything the game has, at the same time, wherever you look.
func everywhere_at_once(a, p) -> void:
	var bad := {}
	var seen := {}
	var looked := 0
	for n: int in [1, 3, 4, 7, 9]:
		await on(a, p, n)
		a.cash = 99999
		p.guns.assign([a.Guns.make("sawed_off", 1), a.Guns.make("pistol")])
		p.loadout.equip(0)
		p.kit.have.assign(["drone", "drone"])
		p.guns[0].ammo = 0
		p.guns[0].reserve = 0
		if a.rush.bell:
			a.rush.mood = "lull"
			a.rush.lasts = INF
		a.rest.hole = p.position + Vector3(7, 0, 5)
		for k in 14:
			a.rest.pointing = 99.0
			if k % 5 == 0:
				p.graft.out_of_nothing(a, "brute", p.position + Vector3(2.6, 0.6, 1.2).rotated(Vector3.UP, k))
				a.hud.announce("SOMETHING HAPPENED\nand here is what happened")
				a.earn(200)
			if k == 9:
				a.floor_cleared()
				await frames(20)
				var far: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and a.cell_center(c.x, c.y).distance_to(a.stairs_foot() * Vector3(1, 0, 1)) > 17)
				if far:
					p.position = a.cell_center(far[0].x, far[0].y) + Vector3.UP * (a.floor_y(n) + 0.05)
			p.rotation.y = k * 0.93
			p.camera.rotation.x = [0.0, -0.5, 0.35][k % 3]
			for i in 5:
				await frames(6)
				looked += 1
				for what: String in a.hud.signs.all():
					seen[what] = seen.get(what, 0) + 1
				for what: String in touching(a):
					bad["%s, floor %d" % [what, n]] = [a.hud.signs.said, a.hud.signs.way_said, k]
				if a.hud.signs.way:
					seen["to " + a.hud.signs.way] = true
		clear(a)
	check(bad.is_empty(), "nothing lies on anything else, in %d looks %s" % [looked, bad])
	check(seen.get("tag", 0) > 5 and seen.get("arrow", 0) > 60 and seen.has("gun") and seen.has("health") and seen.has("heart") and seen.has("banner") and seen.has("side"), "and there was something to lie on %s" % seen)
	check(seen.has("to stairs") and seen.has("to goal") and seen.has("to bell") and seen.has("to limb"), "the arrow went to many places, one after the other")

# The enemies that are left hang over the top of the player's view. Where a new enemy comes for each enemy that dies, all the hanging figures once hung in the same place.
func hanging_enemies(a, p) -> void:
	await on(a, p, 1)
	var least := {}
	for what: String in ["", "GET INTO THE RING"]:
		for many: int in [2, 3, 6, 14, 30]:
			a.hud.goal(what, 0.0)
			a.alive = many
			await frames(60)
			for k in 20:
				a.alive = many - 1 - k % 2 * int(many > 2)
				await frames(4)
				a.alive = many
				await frames(12)
			await frames(75) # the last figure needs a moment to find a place
			var at: Array = a.hud.watchers.filter(func(w: Dictionary) -> bool: return w.falls < 0).map(func(w: Dictionary) -> float: return w.at * a.hud.signs.all().watchers.size.x / 2)
			at.sort()
			least["%d%s" % [many, " and a job" if what else ""]] = snappedf(range(1, at.size()).reduce(func(gap: float, k: int) -> float: return minf(gap, at[k] - at[k - 1]), INF), 0.1) if at.size() == many else 0.0
	a.hud.goal("", 0.0)
	check(least.values().all(func(gap: float) -> bool: return gap > 13), "however many come and go, no figure hangs in front of another figure %s" % [least])

# Any tag, however long, and an arrow to anywhere, together with a friend who's down.
func never_on_each_other(a, p) -> void:
	await on(a, p, 1)
	var signs = a.hud.signs
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bad := {}
	var placed := 0
	var asked := 0
	for wide: float in [180.0, 330.0, 470.0, 616.0]:
		for lines in 4:
			await frames(3)
			signs.moving.clear()
			signs.fixed = false
			var size := Vector2(wide, 56 + lines * 22)
			signs.there.tag = signs.place(size)
			for what: String in touching(a):
				bad["%s, %s" % [what, size]] = signs.there.tag
			for i in 60:
				signs.moving.clear()
				for which: String in ["arrow", "friend"]:
					var to: Vector3 = p.position + Vector3(rng.randf_range(-12, 12), rng.randf_range(-1, 3), rng.randf_range(-12, 12))
					var arrow := Rect2(-rng.randf_range(60, 130), -40, 0, 80)
					arrow.size.x = -arrow.position.x * 2
					var at: Variant = signs.point(to, arrow)
					asked += 1
					if at != null:
						placed += 1
						signs.takes(which, Rect2(at + arrow.position, arrow.size), true)
				for what: String in touching(a):
					if not what.begins_with("tag"):
						bad[what] = [signs.moving, size]
	check(bad.is_empty(), "wherever the arrow goes %s" % [bad])
	# In view the arrow points at the thing and at nothing else, whatever is in the way (the user: the arrow went down further than the thing, and moved all over)
	var wrong := []
	var points := 0
	var size := Rect2(-70, -82, 140, 86)
	for k in 400:
		var far := rng.randf_range(3, 40)
		var to: Vector3 = p.camera.global_transform * Vector3(rng.randf_range(-1.1, 1.1) * far, rng.randf_range(-0.6, 0.6) * far, -far)
		var spot: Vector2 = signs.on_view(p.camera.to_local(to))
		if not signs.screen().grow(-signs.EDGE).has_point(spot):
			continue
		signs.lifted.clear()
		if signs.point(to, size) != null:
			points += 1
			if absf(signs.tip.x - spot.x) > 0.5 or signs.tip.y > spot.y + 0.5 or spot.y - signs.tip.y > signs.MOST_LIFT + 1 or signs.turn != 0:
				wrong.append([spot, signs.tip])
	check(points > 100 and wrong.is_empty(), "the tip of the arrow is on the thing, or straight above (%d arrows) %s" % [points, wrong.slice(0, 5)])
	check(placed > asked * 0.95, "and there's nearly always room (%d of %d)" % [placed, asked])
	signs.moving.clear()
	signs.there.clear()
	signs.fixed = false

func arrow_there(a) -> bool:
	return a.hud.signs.all().has("arrow")

func what_matters_now(a, p) -> void:
	await on(a, p, 4)
	await frames(60)
	check(arrow_there(a) and a.hud.signs.way == "goal", "the generators have an arrow")
	a.cash = 99999
	check(a.hud.signs.arrow_press() == [], "and Black Forge hasn't, before the lights are on")
	var e = dummy(a, p.position - p.basis.z * 2.5)
	await frames(8)
	check(not arrow_there(a), "none with an enemy in front of you")
	e.free()
	await frames(30)
	check(not arrow_there(a), "and not at once when the enemy is gone")
	await frames(70)
	check(arrow_there(a), "but soon")
	p.holds.on.sewn = Has.new()
	await frames(8)
	check(not arrow_there(a) and a.hud.asked == "[V] BEAT THE ENEMY OFF YOU", "none while something has you, and the tag says what to do")
	p.holds.on.erase("sewn")
	var leech = a.hatch(dummy(a, p.position - p.basis.z * 4))
	if leech:
		p.leech = leech
		await frames(8)
		check(a.hud.signs.loud() == "leech" and not arrow_there(a) and a.hud.asked == "", "with a parasite on your face there's only that")
		p.leech = null
	clear(a)
	await on(a, p, 3)
	var some: Array = a.map.keys().filter(func(c: Vector2i) -> bool: return a.map[c] == "." and absf((a.cell_center(c.x, c.y) - p.position * Vector3(1, 0, 1)).length() - 7) < 1.5)
	var there: Vector3 = a.cell_center(some[0].x, some[0].y)
	for mood: String in ["calm", "breath", "tide", "bell", "lull"]:
		for b in get_nodes_in_group("arms"): # an arm at the player's feet already needs no arrow
			b.free()
		p.graft.out_of_nothing(a, "brute", there + Vector3.UP * (a.floor_y(3) + 0.6)) # the arm crawls to the player
		a.rush.mood = mood
		await frames(20)
		if mood in ["calm", "lull"]:
			check(await until(func() -> bool: return arrow_there(a) and a.hud.signs.way == "limb", 9), "an arrow calls you to an arm in the %s" % mood)
		else:
			check(not arrow_there(a), "but nobody does in the %s" % mood)
	a.rush.mood = ""

func own_lines_only(a, p) -> void:
	await on(a, p, 3)
	p.graft.out_of_nothing(a, "brute", p.position - p.basis.z * 1.2 + Vector3.UP * 0.4)
	check(await until(func() -> bool: return p.grabs.what == "arm" and p.grabs.tag().contains("Shove your hand"), 3) and p.grabs.more().size() == 1, "an arm lies at your feet %s" % [p.grabs.more()])
	p.holds.on.sewn = Has.new()
	await frames(8)
	check(p.grabs.what == "arm" and p.grabs.tag() == "[V] BEAT THE ENEMY OFF YOU" and p.grabs.more() == [] and a.hud.signs.lines == [], "something has you, and nothing about the arm is under that %s" % [a.hud.signs.lines])
	p.holds.on.erase("sewn")
	a.rush.mood = ""

# Whether the player ever does the lesson or not.
func a_few_times(a, p) -> void:
	await on(a, p, 2)
	var signs = a.hud.signs
	var e = dummy(a, p.position - p.basis.z * 1.3)
	var secs := 0.0
	var shown := 0
	var longest := 0.0
	var was := false
	var began: int = Engine.get_physics_frames()
	for i in 60 * 70:
		await physics_frame
		e.position = p.position - p.basis.z * 1.3
		e.velocity = Vector3.ZERO
		var now: bool = "throat" in a.hud.asked
		shown += int(now and not was)
		longest = 1 / 60.0 + (longest if was else 0.0) if now else longest
		was = now
		secs += float(now) / 60
		if e.clutch:
			break
	check(p.grabs.what == "throat", "an enemy stood there all the time (%d frames)" % (Engine.get_physics_frames() - began))
	check(shown == 4 and secs < 9 and longest < 2.2, "GRAB THE ENEMY BY THE THROAT is there %d times, %.1f seconds in all, and then never again" % [shown, secs])
	check(a.hud.learnt("saw Grab the enemy by the throat") == 4 and a.hud.learnt("throat") == 0, "and the count is remembered, though you never grabbed a throat")
	e.free()

func tag_waits(a, p) -> void:
	await on(a, p, 2)
	var hud = a.hud
	hud.banner_time = 9.0
	hud.waiting.clear()
	hud.announce("THE CURRENT IS BACK")
	await frames(30)
	hud.announce("FLOOR CLEARED +400\nTake a coffin")
	check(hud.banner == "THE CURRENT IS BACK", "an announcement isn't pushed off by the next one")
	check(await until(func() -> bool: return hud.banner.begins_with("FLOOR CLEARED"), 3) and hud.banner_time < 0.6, "which comes after the first announcement")
	hud.announce("HOLD ON", true)
	check(hud.banner == "HOLD ON", "but a danger doesn't wait")
	var short := []
	for text: String in ["FLOOR 5\nTHE GRAVEYARD", "THE BUTCHER", "FLOOR 4\nSTART THE GENERATORS", "NOTHING IS GONE\nstop the limbs before the limbs reach the grave", "EVICTED"]:
		hud.announce(text, true)
		if hud.banner_stays < (4.5 if text != "EVICTED" else 2.9) or hud.banner_stays < text.length() * 0.1 and hud.banner_stays < 6:
			short.append([text, hud.banner_stays])
	check(short.is_empty(), "each stays long enough to be read, a floor and a boss longer %s" % [short])
	hud.announce("HOLD ON", true)
	var said := [0]
	a.rush.mood = "tide"
	hud.teach("a thing", "THIS IS A THING", func() -> bool: return true, func() -> void: said[0] += 1)
	hud.teach("a thing", "THIS IS A THING", func() -> bool: return true)
	hud.teach("gone", "THE THING IS GONE", func() -> bool: return false)
	await frames(60 * 6)
	check(hud.banner == "HOLD ON" and said[0] == 0, "a lesson waits for the end of a tide")
	a.rush.mood = "lull"
	a.rush.lasts = INF
	var other = dummy(a, p.position - p.basis.z * 3)
	await frames(60)
	check(hud.banner == "HOLD ON", "and until nobody's near")
	other.free()
	check(await until(func() -> bool: return hud.banner == "THIS IS A THING", 4) and said[0] == 1 and hud.learnt("a thing") == 1, "then you're told")
	await frames(60 * 6)
	hud.teach("a thing", "THIS IS A THING", func() -> bool: return true)
	check(hud.lessons.is_empty() and hud.banner == "THIS IS A THING", "once, and what isn't true any more is left out")
	a.rush.mood = ""

# What lies on the floor below has no arrow any more as soon as the player goes up, and none after a fall to the floor below or on the way back.
func left_below(a, p) -> void:
	for of: Array in [["staff", 3], ["limb", 6], ["prize", 5], ["stairs", 8]]:
		var what: String = of[0]
		await on(a, p, of[1])
		a.goal = null
		a.rush.mood = ""
		a.floor_cleared()
		await frames(200)
		a.yard.coffins.clear() # the player has taken one
		var ground: Vector3 = Vector3.UP * a.floor_y(of[1])
		var there: Vector3 = a.by_stairs(0, 7.0) + ground + Vector3.UP * 0.5
		match what:
			"staff": Staff.out_of_nothing(a, there)
			"limb": p.graft.out_of_nothing(a, "brute", there)
			"prize":
				a.carriers.prize = Prize.new()
				a.carriers.prize.arena = a
				a.carriers.prize.weapon = "scythe"
				a.carriers.prize.id = 7
				a.game.add_child(a.carriers.prize)
				a.carriers.prize.lies(there)
		var signs = a.hud.signs
		var says := func() -> bool: return signs.call("arrow_" + what) != [] # whichever arrow comes first
		var seen := []
		for at: Vector3 in [a.by_stairs(0, 12.0) + ground + Vector3.UP * 0.1, a.by_stairs(0, -4.0) + ground + Vector3.UP * 2.3, a.by_stairs(0, -9.0) + ground + Vector3.UP * 4.9, a.by_stairs(0, -11.5) + ground + Vector3.UP * (a.FLOOR_H + 0.1), there + Vector3.DOWN * a.FLOOR_H]:
			for k in 12:
				p.position = at
				p.velocity = Vector3.ZERO
				await physics_frame
			p.position = at
			seen.append(says.call())
		check(seen == [true, false, false, false, false], "%s: an arrow on the floor, and none on the stairs, up there or one floor down %s" % [what, seen])
		p.position = a.by_stairs(0, -13.5) + ground + Vector3.UP * (a.FLOOR_H + 0.1)
		check(await until(func() -> bool: return a.wave == of[1] + 1, 3), "the next floor begins")
		a.timer = INF
		a.to_spawn = 0
		await frames(3)
		check(not says.call() and get_nodes_in_group("staffs").is_empty() and a.carriers.prize == null, "%s: and nothing on the next floor" % what)

# At the headstones for the next floor and at the coffins: an arrow goes beside the writing, and an announcement hides the writing underneath.
func beside_writing(a, p) -> void:
	await on(a, p, 3)
	a.hud.waiting = ["THE REST OF THE DEAD"] as Array[String]
	a.floor_cleared()
	check("THE REST OF THE DEAD" not in a.hud.waiting, "what still waited to be read about the fight is gone with the fight")
	await frames(200)
	var signs = a.hud.signs
	var ground: Vector3 = Vector3.UP * (a.floor_y(3) + 0.05)
	var bad := []
	var many := 0
	var hidden := 0
	for from: Vector3 in [a.by_stairs(0.0, 4.0), a.by_stairs(1.5, 3.0), a.by_stairs(0.0, 9.0)]:
		for k in 24:
			p.position = from + ground
			p.velocity = Vector3.ZERO
			p.rotation.y = k * TAU / 24
			p.camera.rotation.x = 0.2
			await physics_frame
			signs.moving.clear()
			signs.moving.banner = Rect2(a.hud.slate.size.x / 2 - 220, 140, 440, 110) if k % 2 else Rect2()
			signs.goes = ["STAIRS", from + ground + Vector3(sin(k), 0.3, cos(k)) * 8, Color.WHITE, 1.0]
			signs.reads_stands()
			many += signs.written.size()
			hidden += get_nodes_in_group("writing").filter(func(s: Label3D) -> bool: return s.transparency > 0).size()
			var size := Rect2(-70, -40, 140, 80)
			var at: Variant = signs.point(signs.goes[1], size)
			if at != null and signs.written.any(Rect2(at + size.position, size.size).intersects):
				bad.append([from, k, at])
	check(many > 40 and bad.is_empty(), "an arrow never lies on what a stand says (%d texts in view, %s)" % [many, bad])
	signs.moving.clear()
	signs.goes = []
	signs.reads_stands()
	check(hidden > 0 and get_nodes_in_group("writing").all(func(s: Label3D) -> bool: return s.transparency == 0), "an announcement hides the writing underneath, and the writing comes back (%d)" % hidden)

# In the menu your eyes are clear and the light is always the same, whatever happens up there.
func from_your_grave(a, p) -> void:
	await on(a, p, 2)
	a.floor_cleared()
	await frames(60)
	a.hud.lie_down()
	var g = a.hud.grave
	var seen := func() -> int: return a.find_children("*", "OmniLight3D", true, false).filter(func(l: Light3D) -> bool: return l.is_visible_in_tree() and l.light_energy > 0 and l.layers & get_root().get_camera_3d().cull_mask).size()
	var up_there: int = seen.call()
	var env: Environment = a.air
	var look := func() -> Array: return [env.adjustment_brightness, env.adjustment_saturation, env.adjustment_contrast, env.ambient_light_energy, env.volumetric_fog_density, a.moonlight.light_energy, a.city.daze.visible, a.city.air.visible, a.city.wash.visible, a.city.sky.material_override.get_shader_parameter("gloom"), a.city.sky.material_override.get_shader_parameter("flash")]
	var pause := func(on: bool) -> void:
		a.need_mouse = on
		a.playing = not on
		for i in 6:
			await process_frame
	await pause.call(true)
	check(g.eye.current and g.is_in() and seen.call() <= 28 and up_there > seen.call(), "from down there you don't see the lamps of the tower, or none would be left for you (%d, %d from up there)" % [seen.call(), up_there])
	var clear: Array = look.call()
	await pause.call(false)
	await frames(4)
	check(p.camera.current and seen.call() > up_there / 3, "and back up there all the lamps in sight are lit (%d of %d)" % [seen.call(), up_there])
	a.gloom = 1.0
	a.cover = 1.0
	a.faint = 1.0
	a.rush.dusk = 1.0
	a.debt.still = 1.0
	a.city.dim = 0.2
	a.city.flash = 1.0
	a.city.kaboom.fire = 1.0
	a.city.kaboom.glare = 1.0
	a.city.kaboom.murk = 1.0
	a.city.kaboom.since = 4.6
	p.fall.daze = 1.0
	p.fall.lids = 0.2
	a.city.apply()
	a.sounds.drain()
	var before: Array = look.call()
	await pause.call(true)
	check(look.call() == clear, "whatever happens to your eyes, the lamps and the city %s, %s" % [look.call(), clear])
	g.give_back()
	check(look.call()[0] < 0.7 and look.call()[6] and before[6], "the blur is still there when you come back %s" % [look.call()])
	a.city.dim = 1.0
	a.city.kaboom.since = 999.0
	a.city.kaboom.fire = 0.0
	p.fall.daze = 0.0
	p.fall.lids = 1.0
	await pause.call(false)

# Nothing stands before the letters on the walls of the grave, neither a root nor the hand of a zombie, wherever the player looks.
func clear_letters(a, p) -> void:
	await on(a, p, 1)
	a.hud.lie_down()
	var g = a.hud.grave
	a.need_mouse = true
	a.playing = false
	await frames(4)
	var sliders: Array = g.spots.filter(func(s: Dictionary) -> bool: return s.has("slider"))
	var were: Array = sliders.map(func(s: Dictionary) -> float: return s.slider.value)
	check(g.leaners.slice(0, 2).all(func(w: Dictionary) -> bool: return not w.zombie.rags), "the zombies who lean far in have nothing that hangs down")
	var earth: Array = g.earth().map(func(b: Array) -> Array: return ["earth", b[0].affine_inverse(), AABB(-b[1] / 2, b[1])])
	a.wave = 3
	a.debt.owe(24, 2, false) # dead bodies in every place around the grave
	for how: String in ["menu", "pause", "death"] + g.pages.names.slice(1): # and every other page
		if how in g.pages.names:
			g.open("pause")
			g.pages.opens(how)
			for k in 100:
				g.pages.step(0.016)
			sliders = g.spots.filter(func(s: Dictionary) -> bool: return s.has("slider") and s.page in ["", how])
		else:
			g.open(how)
		var hidden := {}
		for k in 40:
			g.pointer = Vector2(a.get_window().size) * Vector2(0.5 + 0.48 * sin(k), 0.5 + 0.48 * cos(k * 0.7))
			g.landed = true
			g.t += 0.5
			g.clock += 0.4
			for s: Dictionary in sliders:
				s.slider.value = lerpf(s.slider.min_value, s.slider.max_value, k % 20 / 19.0)
			await frames(3)
			var before := earth.duplicate() if k % 20 == 0 else []
			for s: Dictionary in sliders:
				for part: MeshInstance3D in s.grip.find_children("*", "MeshInstance3D", true, false):
					before.append(["knob " + s.knob, part.global_transform.affine_inverse() * g.global_transform, part.get_aabb()])
			for who: Array in g.leaners.map(func(w: Dictionary) -> Array: return ["", w.zombie]) + g.strewn.there.values().map(func(t: Array) -> Array: return ["dead ", t[1]]):
				if not who[1].is_visible_in_tree():
					continue
				for i: int in who[1].pieces.size():
					var part: MeshInstance3D = who[1].pieces[i].mesh
					before.append(["%s%s %d" % [who[0], who[1].kind, i], part.global_transform.affine_inverse() * g.global_transform, part.get_aabb()])
			for l: Node3D in g.writing:
				if not (l is Label3D and l.is_visible_in_tree() and l.text):
					continue
				var size: Vector2 = l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, l.width if l.autowrap_mode else -1.0, l.font_size) * l.pixel_size * Vector2(1, 0.6)
				for n in 15:
					var at := Vector3((n % 5 / 4.0 - (0.0 if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else 0.5)) * size.x, (n / 5 / 2.0 - 0.5) * size.y, 0.004)
					for b: Array in before:
						if b[2].intersects_segment(b[1] * g.eye.position, b[1] * (l.transform * at)):
							var what := "%s before %s" % [b[0], l.text]
							hidden[what] = hidden.get(what, 0) + 1
		check(hidden.is_empty(), "nothing stands before the letters in the grave (%s) %s" % [how, hidden])
		if how == "death":
			check(g.strewn.there.size() > 15 and g.strewn.there.values().all(func(t: Array) -> bool: return t[1].visible), "and the dead bodies around the grave are all still there (%d)" % g.strewn.there.size())
		# And behind each letter there is earth, never the sky (the user, about MOUSE)
		var bare := {}
		for l: Node3D in g.writing:
			if not (l is Label3D and l.is_visible_in_tree() and l.text) or absf((g.walls[1].affine_inverse() * l.position).z) < 0.2:
				continue
			var size: Vector2 = l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_CENTER, l.width if l.autowrap_mode else -1.0, l.font_size) * l.pixel_size * Vector2(1, 0.7)
			for n in 15:
				var at: Vector3 = l.transform * Vector3((n % 5 / 4.0 - 0.5) * size.x, (n / 5 / 2.0 - 0.5) * size.y, 0.0)
				var on: Vector3 = at + (at - g.eye.position).normalized() * 1.2
				if not earth.any(func(b: Array) -> bool: return b[2].intersects_segment(b[1] * at, b[1] * on) != null):
					bare[l.text] = bare.get(l.text, 0) + 1
		check(bare.is_empty(), "there is earth behind every letter on both sides (%s) %s" % [how, bare])
		# And each red bar is as long as the words, and lies right under the words, no deeper in the wall (the user, 2026-12-31: "the red bar under quit is way too big")
		var crooked := []
		g.over = {}
		g.pointer = Vector2.ZERO
		await frames(30)
		for s: Dictionary in g.spots:
			if not (s.has("size") and s.name.is_visible_in_tree() and s.name.text):
				continue
			var half: float = s.name.font.get_string_size(s.name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.name.font_size).x * s.name.pixel_size / 2
			var bar: Transform3D = s.name.global_transform.affine_inverse() * s.line.global_transform # seen from the words
			if absf(bar.basis.x.length() * 0.43 - half) > 0.03 or absf(bar.origin.x) > 0.01 or absf(bar.origin.z) > 0.01:
				crooked.append([s.name.text, half, bar])
		check(crooked.is_empty(), "each red bar is as long as the words over the bar (%s) %s" % [how, crooked])
		if how in g.pages.names:
			continue
		var button: Dictionary = g.spots.filter(func(s: Dictionary) -> bool: return s.has("size"))[0]
		var usual: Callable = button.text
		button.text = func() -> String: return "THE PLAYER WITH A LONG NAME (YOU), AND TWO MORE FRIENDS"
		await frames(2)
		var long: Array = g.spots.filter(func(s: Dictionary) -> bool: return s.has("size") and (s.name.autowrap_mode or s.name.font.get_string_size(s.name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, s.name.font_size).x * s.name.pixel_size > g.WIDE + 0.001))
		check(long.is_empty() and button.name.text.begins_with("THE PLAYER"), "each button's text fits on one line, or the red lines run through the letters (%s) %s" % [how, long.map(func(s: Dictionary) -> String: return s.name.text)])
		button.text = usual
	sliders = g.spots.filter(func(s: Dictionary) -> bool: return s.has("slider") and s.page == "MENU")
	for k in sliders.size():
		sliders[k].slider.value = were[k]
	a.playing = true
	a.need_mouse = false
	await frames(4)

# The best moments hang in the grave at the end (album.gd). Without a click there is no file, and here the file goes into a folder of the test.
func photographs(a, p) -> void:
	await on(a, p, 1)
	var album = a.album
	var folder := "user://photographs_%d" % OS.get_process_id()
	check(album.folder.begins_with("user://"), "a test never writes among the player's pictures (%s)" % album.folder)
	album.folder = folder
	var shown := []
	album.opens = func(path: String) -> void: shown.append(path)
	for old: Dictionary in album.photos.duplicate():
		album.forget(old)
	var die := func(many: int) -> void:
		album.latest = {}
		await frames(130)
		for k in many:
			dummy(a, p.position - p.basis.z * (5 + k * 0.4) + p.basis.x * (k - many / 2.0) * 0.6)
		await frames(3)
		for e in get_nodes_in_group("enemies"):
			e.hurt(200000)
		await frames(40)
	var said := func() -> Array: return album.photos.map(func(m: Dictionary) -> String: return album.says(m))
	p.camera.rotation.x = 0
	await die.call(5)
	check(said.call() == ["FLOOR 1. FIVE AT ONCE"], "five at once are a picture %s" % [said.call()])
	await die.call(3)
	check(said.call() == ["FLOOR 1. FIVE AT ONCE"], "three later on are not a better picture, and never two alike %s" % [said.call()])
	await die.call(7)
	check(said.call() == ["FLOOR 1. SEVEN AT ONCE"], "but seven are, instead of the five %s" % [said.call()])
	p.rotation.y += PI
	album.sees("bang", 60, "BEHIND THE PLAYER", p.position + p.basis.z * 5, 0.1)
	await frames(60)
	check(album.photos.size() == 1, "nothing the player doesn't see is on a picture")
	for k in 9:
		await frames(130)
		album.sees("moment %d" % k, 10 + k, "NUMBER %d" % k)
		await frames(5)
	check(album.photos.size() == album.MOST and album.photos.size() + album.blanks.size() == album.MOST + 1 and album.photos.map(func(m: Dictionary) -> float: return m.worth).min() == 14, "only the best %d stay, and no print gets lost %s" % [album.MOST, said.call()])
	a.game_over()
	check(album.photos.size() == album.MOST and album.photos[-1].what == "last", "the last moment is always there %s" % [said.call()])
	a.hud.lie_down()
	var g = a.hud.grave
	a.need_mouse = true
	a.playing = false
	g.open("death")
	g.t = g.FALLS[1]
	for i in 420:
		await process_frame
	var tabs: Array = g.spots.filter(func(t: Dictionary) -> bool: return t.has("tab"))
	check(tabs.size() > 3 and album.photos.all(func(m: Dictionary) -> bool: return tabs.all(func(t: Dictionary) -> bool: return m.spot.area.grow(0.02).end.y < t.area.position.y + 0.02)), "no photograph hides a tab (%s)" % [album.photos.map(func(m: Dictionary) -> float: return snappedf(m.spot.area.end.y, 0.01))])
	check(album.photos.all(func(m: Dictionary) -> bool: return m.on.visible and "spot" in m) and not g.legend.any(func(n: Node3D) -> bool: return n.visible), "all pictures hang in the grave, and the list of keys makes room")
	var picture := Image.create_empty(64, 40, false, Image.FORMAT_RGBA8)
	picture.fill(Color.RED)
	album.photos[2].picture = ImageTexture.create_from_image(picture)
	var point := func(how := "") -> void:
		var e: InputEvent = InputEventMouseButton.new() if how else InputEventMouseMotion.new()
		if how:
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = how == "press"
		e.position = g.eye.unproject_position(g.to_global(g.walls[1] * Vector3(album.photos[2].at.x, album.photos[2].at.y, 0)))
		e.global_position = e.position
		root.push_input(e, true)
	for k in 3:
		point.call()
		for i in 40:
			await process_frame
	var close: float = album.photos[2].on.position.distance_to(g.eye.position)
	check(g.over == album.photos[2].spot and close < 1.0, "the picture under the mouse comes closer (%.2f m)" % close)
	check(not DirAccess.dir_exists_absolute(folder), "without a click there is no file")
	point.call("press")
	point.call("release")
	for i in 60:
		await process_frame
	var files := DirAccess.get_files_at(folder)
	check(files.size() == 1 and album.says(album.photos[2]).begins_with("KEPT. CLICK"), "a click keeps the picture %s" % [files])
	check(shown.is_empty(), "the first click leaves the player in the full screen")
	point.call("press")
	point.call("release")
	for i in 60:
		await process_frame
	check(files and shown == [ProjectSettings.globalize_path(folder.path_join(files[0]))] and DirAccess.get_files_at(folder) == files, "the second click shows the file in the folder %s" % [shown])
	check(album.photos[2].name.get_aabb().size.x < album.PAPER.x, "and the text stays on the paper (%.2f m)" % album.photos[2].name.get_aabb().size.x)
	check(files and Image.load_from_file(folder.path_join(files[0])).get_size() == Vector2i(64, 40), "as large as the picture is")
	check(a.over and album.photos.size() == album.MOST, "and doesn't start the game")
	prints = album.photos.map(func(m: Dictionary) -> WeakRef: return weakref(m.picture))
	for file in files:
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	a.need_mouse = false
	a.playing = true

# Which version this is stands at the bottom in the middle, always, and under everything else.
func the_version(a, p) -> void:
	await on(a, p, 1)
	var v: Label = a.hud.version
	var size: Vector2 = a.hud.slate.size
	check(v.text == "TOWER %d   %s" % [a.tower_seed, a.hud.Version.text()] and v.text.split(".").size() == 3 and v.is_visible_in_tree(), "the screen says which tower and which version this is (%s)" % v.text)
	check(absf(v.get_global_rect().get_center().x - size.x / 2) < 2 and v.get_global_rect().end.y <= size.y and v.get_global_rect().position.y > size.y - 30 and v.mouse_filter == Control.MOUSE_FILTER_IGNORE, "at the bottom in the middle %s" % v.get_global_rect())
	ProjectSettings.set_setting("application/config/commit", "abc1234")
	check(v.text.ends_with(a.hud.Version.text().trim_suffix("+abc1234")) and a.hud.Version.text().ends_with("+abc1234"), "and between two releases which commit (%s)" % a.hud.Version.text())
	ProjectSettings.set_setting("application/config/commit", null)

# A dead player falls into the grave, gets the mouse there and can use everything on the walls. And CLIMB AGAIN is a new climb at once, not the menu.
func dead_with_a_mouse(a, p) -> void:
	await on(a, p, 1)
	a.need_mouse = true
	a.playing = true
	if not a.over:
		a.game_over()
	a.over_time = 0.0
	if not a.hud.grave:
		a.hud.lie_down()
	var g = a.hud.grave
	g.shut()
	g.open("death")
	var early := false
	while not g.landed and g.t < 9:
		early = early or g.is_ready()
		await process_frame
	check(g.is_ready() and not early, "the mouse is there when the player hits the bottom, and not before (%.1f s)" % g.t)
	a.over_time = 9.0
	var click := func(wall: int, at: Vector2) -> void:
		for how in ["move", "press", "release"]:
			if not g.is_inside_tree(): # the next climb has begun
				return
			var e: InputEvent = InputEventMouseMotion.new() if how == "move" else InputEventMouseButton.new()
			if how != "move":
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = how == "press"
			e.position = g.eye.unproject_position(g.to_global(g.walls[wall] * Vector3(at.x, at.y, 0)))
			e.global_position = e.position
			root.push_input(e, true)
	var on_the_wall := func(text: String) -> Vector2: return g.spots.filter(func(s: Dictionary) -> bool: return text in s.name.text)[0].area.get_center()
	await frames(60)
	var was: bool = a.hud.fps.visible
	click.call(2, on_the_wall.call("FPS COUNTER"))
	await frames(3)
	check(a.hud.fps.visible != was, "a dead player can press what's on the right wall")
	click.call(2, on_the_wall.call("FPS COUNTER"))
	click.call(0, on_the_wall.call("VOLUME"))
	click.call(2, Vector2(-0.95, 0.9)) # beside everything
	await frames(3)
	check(not a.goes_on and not is_instance_valid(a.veil), "and neither that nor a near miss starts the next climb")
	current_scene = a
	click.call(1, Vector2(0, 1.14))
	await frames(5)
	check(not is_instance_valid(a) and current_scene and current_scene.playing and not current_scene.over, "but CLIMB AGAIN does, at once and without the menu")
	current_scene.free()


# --- Blood on the player's eyes ---

const Eyes := preload("res://game/eyes.gd")

# The picture that eyes.gd paints, worked out here, because without a screen nobody paints.
class Wet:
	const HIGH: int = Eyes.HIGH
	var wide := 0
	var thick := PackedFloat32Array() # how thick the blood was at each dot when something landed there last
	var when := PackedInt32Array() # and in which step
	var now := 0

	func _init(shape: float) -> void:
		wide = roundi(HIGH * shape)
		thick.resize(wide * HIGH)
		when.resize(wide * HIGH)

	func deep(x: int, y: int) -> float:
		if x < 0 or y < 0 or x >= wide or y >= HIGH:
			return 0.0
		return maxf(thick[y * wide + x] - (now - when[y * wide + x]) / 255.0, 0.0)

	# strong: how thick at so much of the way from the middle to the rim.
	func dab(at: Vector2, big: float, strong: Callable) -> void:
		for y in range(maxi(floori(at.y - big), 0), mini(ceili(at.y + big), HIGH)):
			for x in range(maxi(floori(at.x - big), 0), mini(ceili(at.x + big), wide)):
				var more: float = roundf(255 * strong.call(Vector2(x + 0.5, y + 0.5).distance_to(at) / big)) / 255
				if more > 0:
					thick[y * wide + x] = minf(deep(x, y) + more, 1.0)
					when[y * wide + x] = now

	# The blocks of blood that the player sees, as the shader picks the blocks.
	func blocks(e: Eyes) -> Dictionary:
		var all := {}
		var size := HIGH / e.BLOCKS
		for y in 100:
			for x in int(wide / size):
				var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * size - Vector2(0.5, 0.5)
				var from := Vector2i(at.floor())
				var part := at - at.floor()
				if lerpf(lerpf(deep(from.x, from.y), deep(from.x + 1, from.y), part.x), lerpf(deep(from.x, from.y + 1), deep(from.x + 1, from.y + 1), part.x), part.y) >= e.SEEN or e.runs.get_pixel(x, y).r - e.dried >= e.SEEN:
					all[Vector2i(x, y)] = true
		return all

	# Straight bars, one block wide and four or more long, with nothing around: the player takes such a bar for a thing that floats out there.
	func bars(e: Eyes) -> Array[Rect2i]:
		var out: Array[Rect2i] = []
		var left := blocks(e)
		while left:
			var next: Array[Vector2i] = [left.keys()[0]]
			var all := Rect2i(next[0], Vector2i.ONE)
			left.erase(next[0])
			while next:
				var at: Vector2i = next.pop_back()
				all = all.merge(Rect2i(at, Vector2i.ONE))
				for k in 9:
					var beside := at + Vector2i(k % 3 - 1, k / 3 - 1)
					if left.erase(beside):
						next.append(beside)
			if mini(all.size.x, all.size.y) == 1 and maxi(all.size.x, all.size.y) >= 4:
				out.append(all)
		return out

# A red bar hung before the city and looked like a banner that nothing holds (the user, 2026-12-29): the run of a drop, whose splash had dried first.
func blood_on_the_eyes(_a, _p) -> void:
	seed(5)
	var kinds := {
		"a shot from the side" = func(e) -> void: e.splash(Vector2.RIGHT, 0.6),
		"a blow from above" = func(e) -> void: e.splash(Vector2.UP, 1.0),
		"an enemy who bleeds close by" = func(e) -> void: e.spatter(Vector2(randf(), randf()), 1.5),
		"one splash" = func(e) -> void: e.land(Vector2(randf_range(0.1, 0.5), randf_range(0.1, 0.5)), randf_range(0.017, 0.04), randf_range(0.4, 1.0))}
	for name: String in kinds:
		var hung := 0.0 # seconds with a bar, in all runs together
		var ran := 0.0
		var worst := Rect2i()
		for k in 8:
			var e := Eyes.new()
			root.add_child(e)
			e.size = Vector2(1280, 800)
			e.set_process(false)
			e.fresh.clear()
			kinds[name].call(e)
			var wet := Wet.new(e.wide)
			while wet.now < 600 and (wet.now < 10 or e.soaked > 0):
				wet.now += 1
				e.due = 0
				e._process(e.DRY)
				for d: Array in e.dabs():
					wet.dab(d[0], d[1], func(q: float) -> float: return d[2] * (remap(q, 0, 0.55, 1, 0.62) if q < 0.55 else maxf(remap(q, 0.55, 1, 0.62, 0), 0)))
				e.fresh.clear()
				if wet.now % 8 == 0:
					ran += 8 * e.DRY
					var bars := wet.bars(e)
					hung += 8 * e.DRY * float(not bars.is_empty())
					for b in bars:
						if b.get_area() > worst.get_area():
							worst = b
			e.free()
		check(hung < ran * 0.02, "%s: for %.1f of %.0f seconds the blood on the player's eyes was a bar in the air %s" % [name, hung, ran, worst if hung else ""])
	randomize()
