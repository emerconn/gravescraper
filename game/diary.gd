extends Node
# What happened in the last few starts of the game, for the report that a friend can save and send (report.gd): each run, floor and death, the guns, the friends,
# how many frames a second there were, with the place of the slowest frame, and the engine's errors. The game never sends anything.
# One file for each start of the app, one line for each thing that happened, and each line is on the disk at once, so a crash loses nothing. A file
# without "quit" at the end belongs to a game that crashed.

const Floors := preload("res://game/floors.gd")
const Version := preload("res://game/version.gd")
const KEPT := 5 # starts of the app
const LONG := 10.0 # seconds that one line about the frames is about
const LOOKS := 0.5 # seconds from one look at the run to the next
const DYING := 5.0 # seconds: a game that crashes is still there while the system writes down why
const FIRST := 1.5 # seconds of a floor and of a new game that say nothing about the frames, because so much is being built
const MOST := 50 # errors in one start, or an error in every frame would fill the diary

static var folder := "user://diary"
static var file: FileAccess # of this start, or null while nothing is written (the tests)
static var name_of_file := ""
static var runs := 0
static var crashed := "" # the file of the last start, if that game crashed
static var alone := Mutex.new() # errors come from any thread, and only one thread at a time may write
static var floor_now := 0 # for the errors, because another thread may ask the arena nothing
static var heard := {} # which error came on which floor

var arena: Node3D
var since := 0.0 # seconds until the next look
var known := {trouble = ""} # what the last lines said about the run
var began := 0 # when the first frame of this line came, in microseconds,
var last := 0 # and the last frame
var frames := 0
var late := 0 # frames that the screen had to wait for
var worst := {} # the slowest frame: how long, where the player stood and looked
var most := {} # the most of a few things in this line
var place := "" # what the line is about: "floor 4", or "grave"
var waits := FIRST

func _init(whose: Node3D) -> void:
	arena = whose

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	process_priority = -1000 # before everybody else, so the time between two calls is a whole frame
	if arena.need_mouse and DisplayServer.get_name() != "headless":
		begins()
	set_process(file != null)

# The first game after the app has started opens the file. Every game after that is only the next run.
func begins() -> void:
	set_process(true)
	if file:
		return
	DirAccess.make_dir_recursive_absolute(folder)
	var old := all()
	name_of_file = "%s %d.jsonl" % [Time.get_datetime_string_from_system().replace("T", " ").replace(":", "."), OS.get_process_id()]
	file = FileAccess.open(folder.path_join(name_of_file), FileAccess.WRITE)
	if not file:
		set_process(false)
		return
	print("Diary ", name_of_file) # so the engine's log says which start the log belongs to
	writes("start", {version = Version.text(), when = Time.get_datetime_string_from_system(false, true)})
	var ears := Ears.new()
	ears.hears = hears
	OS.add_logger(ears) # for good, because another thread may be going through the engine's list of loggers
	for one in old.slice(0, maxi(old.size() - KEPT + 1, 0)):
		DirAccess.remove_absolute(folder.path_join(one))
	if old:
		looks_back(old[-1])

# Every file, the oldest first.
static func all() -> Array:
	var found := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.ends_with(".jsonl")) if DirAccess.dir_exists_absolute(folder) else []
	found.sort()
	return found

# Whether the last game crashed. Two games on one computer write two files, and the other game may still be running.
func looks_back(one: String) -> void:
	var path := folder.path_join(one)
	if not ended(path) and runs_still(one):
		await get_tree().create_timer(DYING).timeout
	if not ended(path) and not runs_still(one):
		crashed = one

# Whether the game that writes this file is running: the number of the program is in the file's name. A tenth of a second, and only after a start without a goodbye.
static func runs_still(one: String) -> bool:
	var number := one.get_basename().get_slice(" ", 2)
	var said := []
	var ask: Array = {Windows = ["tasklist", "/nh", "/fi", "PID eq " + number], Linux = ["cat", "/proc/%s/comm" % number]}.get(OS.get_name(), ["ps", "-p", number, "-o", "comm="])
	OS.execute(ask[0], ask.slice(1), said)
	return OS.get_executable_path().get_file().left(15) in "".join(said) # Linux knows only 15 letters of a program's name

static func ended(path: String) -> bool:
	var text := FileAccess.get_file_as_string(path).strip_edges()
	return text.get_slice("\n", text.count("\n")).contains('"what":"quit"')

# On the disk at once: `flush` hands the line to the system, which keeps the line when the game crashes.
static func writes(what: String, about := {}) -> void:
	alone.lock()
	if file:
		var line := {t = snappedf(Time.get_ticks_msec() / 1000.0, 0.1), what = what}
		line.merge(about)
		file.store_line(JSON.stringify(line, "", false))
		file.flush()
	alone.unlock()

# The game is over because the player wants the game to be over. After the last thing that can go wrong while quitting (arena.gd).
static func ends() -> void:
	alone.lock() # or an error came behind the goodbye, and the game would seem to have crashed
	writes("quit")
	file = null
	alone.unlock()

# The engine's log has every error, but without the time and the floor. The log gets an error first, so nothing here can take the error away.
class Ears extends Logger:
	var hears: Callable

	func _log_error(_function: String, script: String, line: int, what: String, why: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		hears.call(script, line, why if why else what, kind)

# From any thread, so nothing that Godot has to look up when the line first runs may stand before `lock` (gore.gd says why).
static func hears(script: String, line: int, said: String, kind: int) -> void:
	alone.lock()
	var at := "%s:%d" % [script, line]
	if [floor_now, at] not in heard and heard.size() < MOST:
		heard[[floor_now, at]] = true
		writes("warning" if kind == Logger.ERROR_TYPE_WARNING else "error", {floor = floor_now, said = said, at = at})
	alone.unlock()

# --- While the player plays ---

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	floor_now = arena.wave
	if not arena.loaded:
		return
	since -= delta
	if since <= 0:
		since = LOOKS
		look()
	var here := where()
	if here != place or here == "grave" and not get_window().has_focus(): # the system draws a window behind other windows slower
		sums_up()
		place = here
		waits = FIRST
	waits -= delta
	if waits > 0:
		began = now
		return
	frames += 1
	if ms > most.get("bound", 31.0):
		late += 1
	if ms > worst.get("slow", 0.0):
		worst = {slow = ms, spot = spot(), enemies_then = arena.alive}
	if now - began > LONG * 1e6:
		sums_up()
		began = now

func where() -> String:
	var grave: Node3D = arena.hud.grave
	return "grave" if grave and grave.eye.current else "floor %d" % arena.wave

# As the console takes a place: `go 9 14 90` is a cell of the map and which way the player looks. Then how far up the player looks, and how high the player is over the floor.
func spot() -> Array:
	var p: Node3D = arena.player
	return [floori(p.position.x / arena.CELL), floori(p.position.z / arena.CELL), roundi(rad_to_deg(p.rotation.y)), roundi(rad_to_deg(p.camera.rotation.x)), snappedf(p.position.y - arena.floor_y(maxi(arena.wave, 1)), 0.1)]

# One line about the frames since the last such line.
func sums_up() -> void:
	var secs := (last - began) / 1e6
	if frames > 3 and secs > 2: # without a graphics chip there is one picture a second
		var looks: float = maxf(most.get("looks", 0), 1)
		var line := {at = place, secs = snappedf(secs, 0.1), fps = roundi(frames / secs), late = late, slow = snappedf(worst.slow, 0.1), spot = worst.spot, enemies = most.get("enemies", 0),
			chip = snappedf(most.get("chip", 0.0) / looks, 0.1), draw = snappedf(most.get("draw", 0.0) / looks, 0.1), scripts = snappedf(most.get("scripts", 0.0), 0.1), steps = snappedf(most.get("steps", 0.0), 0.1),
			lines = roundi(arena.lines.lines), things = roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), memory = roundi(OS.get_memory_info().get("available", 0) / 1e6),
			chip_memory = roundi(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6)}
		if most.get("silent", 0.0) > 0.5: # seconds without a word from a friend
			line.silent = snappedf(most.silent, 0.1)
		writes("frames", line)
	frames = 0
	late = 0
	worst = {}
	most = {bound = 1900.0 / clampf(DisplayServer.screen_get_refresh_rate(), 60, 120)} # with the screen's rhythm on, long and short frames take turns, and the screen misses none

# Twice a second: what is another way than in the last lines? And how hard the computer works.
func look() -> void:
	var view: RID = arena.get_viewport().get_viewport_rid()
	most.looks = most.get("looks", 0) + 1
	most.chip = most.get("chip", 0.0) + RenderingServer.viewport_get_measured_render_time_gpu(view)
	most.draw = most.get("draw", 0.0) + RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.get_frame_setup_time_cpu()
	most.scripts = maxf(most.get("scripts", 0.0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000) # both are the longest of a second
	most.steps = maxf(most.get("steps", 0.0), Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000)
	most.enemies = maxi(most.get("enemies", 0), arena.alive)
	friends()
	if arena.wave == 0:
		return
	if says("run", arena.tower_seed):
		runs += 1
		writes("run", {seed = arena.tower_seed, run = runs, trying = arena.hud.Trials.title()})
	var p: Node3D = arena.player
	if says("floor", arena.wave):
		writes("floor", {floor = arena.wave, theme = Floors.theme(arena.tower_seed, arena.wave).name, twist = arena.twist(), job = arena.goal.kind if arena.goal else arena.job.key if arena.job else "", enemies = arena.to_spawn + arena.alive, health = p.health, money = arena.cash})
	if says("cleared", arena.next != null) and arena.next:
		writes("cleared", {floor = arena.wave, health = p.health, money = arena.cash})
	var guns := []
	for g: Dictionary in p.guns:
		guns.append(" ".join([g.id, g.level, g.get("fit", "")]).strip_edges())
	if says("guns", guns + p.kit.have + [p.hook.has]):
		writes("guns", {guns = guns, pockets = p.kit.have.filter(func(k: String) -> bool: return k != ""), hook = p.hook.has})
	var trouble: String = "down" if p.down else p.last.how if p.last.how else p.edge.how if p.edge.how else "the iron coffin" if p.suit else "the way down" if arena.collapse else "the dark" if arena.vigil else ""
	if says("trouble", trouble):
		writes("now", {how = trouble, spot = spot()})
	if says("over", arena.over) and arena.over:
		var near := {}
		for e: Node3D in arena.near(p.position, 6.0):
			near[e.kind] = near.get(e.kind, 0) + 1
		writes("dead", {floor = arena.wave, score = arena.score, near = near, how = trouble, spot = spot()})

func says(what: String, is_now: Variant) -> bool:
	if known.has(what) and known[what] == is_now:
		return false
	known[what] = is_now
	return true

# Who is in the room and how the line is, never at which address and with which code.
func friends() -> void:
	var c = arena.coop
	var line := "alone"
	if c:
		var others: Array = c.net.others()
		line = "refused: " + c.net.refused if c.net.refused else "the line broke" if c.net.lost >= 0 else "looks for the host" if not c.net.is_in() else "hosts" if c.net.Host.us else "a guest"
		for id: int in others:
			most.silent = maxf(most.get("silent", 0.0), c.net.quiet.get(id, 0.0))
	var shut: Array = arena.hud.shut_out() if c else []
	var many: int = c.net.others().size() if c else 0
	var phone: bool = arena.haunt != null and arena.haunt.here
	if says("friends", [line, many, phone, shut]) and (c or phone or known.has("company")):
		known.company = true
		writes("friends", {line = line, opened_from_inside = c != null and c.net.found.size() > 0, over_relay = c != null and c.net.has_relay(), friends = many, leads = c != null and c.net.is_in() and c.leads(), phone = phone, shut_out = shut[0] if shut else ""})
