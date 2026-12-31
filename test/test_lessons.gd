extends "res://test/test_trials.gd"
# HOW TO PLAY (lessons.gd): every lesson starts once, as the things to try do. `school` is the gravedigger's lesson from the first word to the last, and the page.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_lessons.gd -- lessons    With words behind "lessons" only the lines with the words in the title.
# lessons, lessons2 and lessons3 take a third of the lines each.

const Lessons := preload("res://game/lessons.gd")

func _initialize() -> void:
	Trials.file = "user://trials_of_the_suite.cfg"
	var suite: String = (OS.get_cmdline_user_args() + PackedStringArray(["lessons"]))[0]
	var words := " ".join(OS.get_cmdline_user_args().slice(1)).to_lower()
	await process_frame
	if suite == "school":
		await school()
		await shot_dead()
		await moves_page()
		await finish()
		return
	var third := maxi(int(suite.right(1)), 1) - 1
	if third == 0:
		lines()
	for i in Lessons.ALL.size():
		if words in Lessons.ALL[i][Lessons.TITLE].to_lower() if words else i % 3 == third:
			await begins(i, true)
	Lessons.now = -1
	await finish()

func lines() -> void:
	var titles := {}
	var bad := []
	var noticed := ""
	for file in DirAccess.get_files_at("res://game"):
		if file.ends_with(".gd") and file != "lessons.gd":
			for line in FileAccess.get_file_as_string("res://game/" + file).split("\n"):
				if "did(" in line or "learn.call(" in line:
					noticed += line + "\n"
	for l: Array in Lessons.ALL:
		if l.size() != 8 or l[Lessons.TITLE] in titles or not l[Lessons.TAG].begins_with("[") or l[Lessons.KNOW].length() > 200 or not l[Lessons.NAMES]:
			bad.append(l[Lessons.TITLE])
		for what: String in l[Lessons.NAMES]: # somewhere the game has to notice the move
			if not '"%s"' % what in noticed and not RegEx.create_from_string("# .*\\b%s\\b" % what).search(noticed): # a comment names what a table gives
				bad.append("%s: nobody notices %s" % [l[Lessons.TITLE], what])
		titles[l[Lessons.TITLE]] = true
	check(bad.is_empty(), "every lesson has a title of the lesson's own, a key, words, and a move that the game notices %s" % [bad])

func taught() -> Node3D:
	var a: Node3D = await new_game()
	while not a.loaded:
		await physics_frame
	a.player.god = false
	a.hud.console.run("school")
	await frames(3)
	check(a.digger != null and a.player.god and a.wave == 1, "the gravedigger comes on floor 1, and nothing can hurt the player")
	return a

# The player does each step, and the gravedigger goes on to the next.
func school() -> void:
	var a: Node3D = await taught()
	var d = a.digger
	var p = a.player
	var seen := []
	while a.digger and seen.size() < 40:
		var what: String = d.STEPS[d.step][0]
		seen.append(what)
		var n := 0
		while a.digger and d.since < 0 and n < 60 * 12:
			n += 1
			if n == 420: # long after a hint with the same words would have gone
				a.hud.signs.step(0.03)
				check(a.hud.signs.kind == "lesson" and d.tag()[0] == a.hud.signs.said, "%s: the display still says what to do (%s)" % [what, a.hud.signs.said])
			if n > (150 if what != "shove" else 420):
				acts(a, d, p, what)
			await physics_frame
		check(d.since >= 0, "%s: the player does that, and the gravedigger sees that (%d steps)" % [what, n])
		if d.since < 0:
			break
		while a.digger and d.since >= 0:
			await physics_frame
	check(seen.size() >= d.STEPS.size() - 1 and a.digger == null and not p.god, "after the last step school is out, and the player can be hurt again %s" % [seen])
	check(a.hud.learnt("schooled") == 1 and a.timer < 60 and a.to_spawn > 0, "and the floor goes on with all enemies")
	await frames(60 * 3)
	check(not is_instance_valid(d.body), "the gravedigger is back in the grave")
	a.free()
	await process_frame

func acts(a: Node3D, d: Node3D, p: Node3D, what: String) -> void:
	var there := func(at: Vector3, far: float) -> void:
		p.position = at + (p.position - at).normalized() * Vector3(1, 0, 1) * far + Vector3.UP * (p.position.y - at.y)
	match what:
		"come": there.call(d.global_position, 2.6)
		"run":
			a.hud.did("sprint")
			there.call(d.target, 1.0)
		"over": a.hud.did("hurdle")
		"shoot":
			if d.lives():
				d.foe.unearth()
				d.foe.hurt(100000)
		"reload": a.hud.did("reload")
		"hit": a.hud.did("hit")
		"dodge": a.hud.did("sidestep")
		"throat": a.hud.did("throat")
		"shove":
			if d.lives():
				there.call(d.foe.position, 1.4)
				a.hud.did("shove")
				d.foe.hurt(100000)
		"hang":
			var edge: Array = p.edge.nearest()
			if not p.edge.how:
				p.position = edge[0]
				p.edge.goes(edge[1], "blow")
		"climb": Input.action_press("jump") if Engine.get_physics_frames() % 20 < 10 else Input.action_release("jump")

func shot_dead() -> void:
	Input.action_release("jump")
	var a: Node3D = await taught()
	var d = a.digger
	await frames(170)
	var before: int = a.alive
	d.struck(d.global_position + Vector3.UP * 1.2, Vector3.FORWARD)
	await frames(5)
	check(a.digger == null and not is_instance_valid(d.body) and a.alive == before and not a.player.god, "a shot at the gravedigger ends school, and the floor counts nobody too many (%d, %d)" % [a.alive, before])
	await frames(120)
	check(d.falls == Vector3.ZERO and d.hat.position.y < 0.1, "the hat lies on the floor")
	a.free()
	await process_frame

func moves_page() -> void:
	var a: Node3D = await new_game()
	while not a.loaded:
		await physics_frame
	var page = a.hud.moves
	a.hud.known = {}
	page.opens()
	await frames(2)
	check(page.visible and a.hud.asks() and paused, "the page is open, and the game stands still")
	var texts := func() -> String: return " ".join(page.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	page.group = "THE LEFT HAND"
	page.build()
	var said: String = texts.call()
	check("Off my face" not in said and "parasite" not in said and "You will find out." in said, "what is a surprise stays a surprise")
	a.hud.did("leech")
	page.build()
	check("Off my face" in texts.call() and "DONE" in texts.call(), "until the player has done the move")
	page.closes()
	await frames(2)
	Lessons.now = 6
	check(not Lessons.done(a.hud), "a lesson waits for the player")
	a.hud.did(Lessons.ALL[6][Lessons.NAMES][0])
	await frames(2)
	check(Lessons.done(a.hud) and page.learnt_at >= 0, "and sees when the move is done")
	Lessons.now = -1
	a.free()
	await process_frame
