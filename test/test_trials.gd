extends "res://test/test_fps.gd"
# The things to try (trials.gd): every line of the table starts once in a new game, every command does something, and what the line is about is there. And the page.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_trials.gd -- trials    With words behind "trials" only the lines with the words in the title.
# Without words the suites trials, trials2 and trials3 take a third of the lines each.

const Trials := preload("res://game/trials.gd")
const REFUSES := ["No such", "Which", "What?", "Whose", "Who should", "Where to", "Drop what", "Not ", "There is no", "There are only", "That floor", "You haven't", "Only where", "Nothing", "This computer", "Spawn", "The enemies have heard the noise", "The horde is on the way", "No side", "No enem", "Only the player", "Clear the floor first", "Never before"] # how the console says no
const FALLS := ["lobby", "arrive", "edge", "fall", "die", "throw", "ring"] # after such a command the player stands nowhere

func _initialize() -> void:
	Trials.file = "user://trials_of_the_suite.cfg"
	DirAccess.remove_absolute(Trials.file)
	var words := " ".join(OS.get_cmdline_user_args().slice(1)).to_lower()
	var third := maxi(int((OS.get_cmdline_user_args() + PackedStringArray(["trials"]))[0].right(1)), 1) - 1
	if third == 0:
		table()
	await process_frame # before the first frame no game gets ready
	for i in Trials.ALL.size():
		if words in Trials.ALL[i][2].to_lower() if words else i % 3 == third:
			await begins(i)
	Trials.now = -1
	if not words and third == 0:
		await page()
	DirAccess.remove_absolute(Trials.file)
	await finish()

# What a new line can get wrong.
func table() -> void:
	var titles := {}
	var bad := []
	for of: Array in Trials.ALL:
		if of.size() != 6 or not of[0] is int or not of[4] is int or of[2] in titles or "[" in of[2] or "]" in of[2] or of[2].length() > 34 or of[5].length() > 200 or not of[5]:
			bad.append(of[2])
		titles[of[2]] = true
	check(bad.is_empty(), "every line of the table has an issue, a group, a short title of the line's own, commands, a tower and what to look for %s" % [bad])

# lesson: a line of lessons.gd, which begins the same way.
func begins(i: int, lesson := false) -> void:
	var l: Array = Trials.Lessons.ALL[i] if lesson else []
	var of: Array = Trials.ALL[i] if not lesson else [0, l[Trials.Lessons.GROUP], l[Trials.Lessons.TITLE], l[Trials.Lessons.RUNS], 0, l[Trials.Lessons.KNOW]]
	if of[3] in ["", "friend"]:
		return
	var from := Time.get_ticks_msec()
	Trials.now = i if not lesson else -1
	Trials.Lessons.now = i if lesson else -1
	var a: Node3D = load("res://game/arena.tscn").instantiate()
	a.need_mouse = false
	a.Gore.at_once = true
	root.add_child(a)
	var no := []
	var asked := {}
	a.hud.console.answered.connect(func(line: String, said: String) -> void:
		if REFUSES.any(func(start: String) -> bool: return said.begins_with(start)) or said.begins_with("In front of the ") and not said.ends_with(" " + line.get_slice(" ", 1)):
			no.append("%s: %s" % [line, said.left(60)]))
	for line: String in of[3].split(";"):
		asked[line.get_slice(" ", 0)] = line
	var most := 0
	var built := 0
	while (not a.loaded or a.hud.console.todo) and most < 60 * 40:
		if a.loaded and not built:
			built = Time.get_ticks_msec() - from
		most += 1
		await physics_frame
	await frames(20)
	check(no.is_empty() and most < 60 * 40, "%s: every command does something %s" % [of[2], no])
	var p = a.player
	var missing := []
	if a.tower_seed != Trials.where():
		missing.append("tower %d" % a.tower_seed)
	var goes: String = asked.get("back", asked.get("floor", ""))
	if goes and a.wave != int(goes.get_slice(" ", 1)):
		missing.append("floor, but %d" % a.wave)
	if asked.has("clear") and not asked.has("back") and not a.next:
		missing.append("the stairs")
	if asked.has("spawn") and not asked.has("kill") and get_node_count_in_group("enemies") == 0:
		missing.append("enemies")
	if asked.has("ride") and not p.suit and "empty" not in asked.ride:
		missing.append("the iron coffin")
	if asked.has("lobby") and not (a.hud.grave and (a.hud.grave.lobby or a.arrival)):
		missing.append("the lobby")
	if asked.has("arrive") and not (a.arrival and a.arrival.carries()):
		missing.append("the helicopter")
	for line: String in of[3].split(";"): # every one: the second gun once took the place of the first
		if not line.begins_with("give "):
			continue
		var said: String = line.get_slice(" ", 1)
		if not (p.guns.map(func(g: Dictionary) -> String: return g.id + g.get("fit", "") + g.stats.name.to_lower()) + p.kit.have + (["hook"] if p.hook.has else [])).any(func(s: String) -> bool: return said in s) and not p.guns.any(func(g: Dictionary) -> bool: return g.get("extras", {}).values().any(func(e: Variant) -> bool: return said in str(e))):
			missing.append(said)
	if not FALLS.any(func(what: String) -> bool: return what in asked) and not p.suit:
		var stuck: bool = p.test_move(p.global_transform.translated(Vector3.UP * 0.1), Vector3.UP * 0.01)
		if stuck or absf(p.position.y - a.floor_y(maxi(a.wave, 1))) > 3.4 or not a.over and a.map.get(a.cell_of(p.position), " ") == " ":
			missing.append("room for the player at %s %s" % [p.position, a.cell_of(p.position)])
	var there: Dictionary = a.hud.signs.all()
	if a.hud.is_quiet(): # nothing to read while the helicopter flies
		pass
	elif not there.has("trial"):
		missing.append("the strip that says what to look for")
	else:
		for what: String in there: # an announcement goes away soon
			if what not in ["trial", "banner"] and there[what].intersects(there.trial):
				missing.append("room for the strip beside: %s" % what)
	check(missing.is_empty(), "%s: and what the line is about is there %s (%d of %d ms)" % [of[2], missing, built, Time.get_ticks_msec() - from])
	a.free()
	await process_frame

# The list and the card, by keys and by click.
func page() -> void:
	var a: Node3D = await new_game()
	var page = a.hud.trials
	check(page != null and not page.visible, "a player who works on the game has the page, shut at first")
	var tap := func(key: Key) -> void:
		var e := InputEventKey.new()
		e.keycode = key
		e.pressed = true
		page._input(e)
	while not a.loaded:
		await physics_frame
	tap.call(KEY_T)
	await frames(2)
	check(page.visible and page.about == -1 and paused, "T opens the list, and the game stands still")
	tap.call(KEY_ESCAPE)
	await frames(2)
	check(not page.visible and not paused, "Esc shuts the list again")
	page.opens(0)
	tap.call(KEY_B)
	for down: bool in [true, false]: # Enter with nothing typed
		var e := InputEventKey.new()
		e.keycode = KEY_ENTER
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)
	check(page.visible and page.entry.is_editing() and Trials.mark_of(0) == "", "BAD wants words, and after Enter without words the player can still type")
	page.entry.text = "the rope is too short"
	Trials.judge(0, "bad", page.entry.text, "0")
	check(Trials.mark_of(0) == "bad" and Trials.next_after(-1) == 1 and Trials.next_after(Trials.ALL.size() - 1) == 1, "a verdict is kept, and the next thing is one without a verdict")
	Trials.marks = null
	check(Trials.words_of(0) == "the rope is too short" and "the rope is too short" in FileAccess.get_file_as_string(Trials.file), "and stands in a file that Claude Code can read")
	check(a.Net.host(), "a friend can come while the player tries something")
	a.coop = a.Coop.new(a, a.Net.us)
	Trials.now = 0
	page.does("stop")
	await frames(3)
	check(Trials.now == -1 and not page.visible and is_instance_valid(a) and a.is_inside_tree() and a.coop != null, "and then X ends the try, but not the game")
	var net = a.Net
	a.free()
	net.leave()
