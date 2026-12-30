extends RefCounted
# One file for a friend to send by hand when something went wrong: a zip in the friend's Downloads, with the diaries of the last few starts (diary.gd), the
# engine's logs, what the system says about crashes of the game, the computer and the settings. The game never sends anything.
# Nothing in the file says who the friend is: `clean` takes names, folders, addresses and codes out of whatever the game didn't write into the diary.
# scripts/read_report.mjs turns the file into one page.

const Settings := preload("res://game/settings.gd")
const Diary := preload("res://game/diary.gd")
const Version := preload("res://game/version.gd")
const LOGS := 5
const CRASHES := 3
const HEAD := 40000 # letters of a long log: from the start,
const TAIL := 160000 # and from the end
const LINUX := ["signal:", "timestamp:", "stack trace", "#"] # the lines of coredumpctl that help
const OLD := 14 * 86400 # seconds, and older crashes are no news
const COMMON := ["root", "game", "gravescraper", "user", "users", "admin", "administrator", "owner", "guest", "player", "home", "main", "error", "warning", "script", "shader", "signal", "godot", "engine", "forward",
	"metal", "vulkan", "apple", "nvidia", "intel", "amd", "windows", "macos", "linux", "mac", "pc", "local", "localhost", "steam", "deck", "version", "using", "device", "program", "thread", "at", "res"]
const ABOUT := """This file is for the maker of the game you play. Nothing was sent: only you can send the file.
Inside: what happened in your last few games, how many frames a second you had, the errors of the game, what the system says
about crashes of the game, what your computer is, and the settings of the game.
Not inside: your name, the names of your folders, addresses, and codes for joining a game.
"""

static var folder := "" # instead of Downloads
static var logs := "user://logs"
static var crash_folder := "" # instead of the system's
static var shows := true # the file in Finder or Explorer
static var saved := "" # where the last file is
static var words: Array[RegEx] = [] # what may not be in the file

# Puts the file together, shows the file to the player, and says where the file is, or "" when no folder takes a file. Takes up to a second or two.
static func make(arena: Node3D) -> String:
	Diary.writes("report")
	var name := "Gravescraper report %s.zip" % Time.get_datetime_string_from_system().replace("T", " ").replace(":", ".")
	for at: String in [folder] if folder else [OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP), "user://"]:
		if not at.is_absolute_path() or not DirAccess.dir_exists_absolute(at): # a small Linux only says "."
			continue
		if packs(at.path_join(name), arena):
			saved = ProjectSettings.globalize_path(at.path_join(name))
			if shows and DisplayServer.get_name() != "headless":
				OS.shell_show_in_file_manager(saved)
			return saved
		DirAccess.remove_absolute(at.path_join(name)) # half a file, when the disk is full
	return ""

static func packs(path: String, arena: Node3D) -> bool:
	var zip := ZIPPacker.new()
	if zip.open(path) != OK: # the system may ask the player whether the game may write there, and the player may say no
		return false
	var who := names()
	var all := {"What is in here.txt": ABOUT, "report.json": JSON.stringify(about(arena, who), "\t")}
	for one: String in Diary.all():
		all["diary/" + one] = homeless("\n".join(Array(FileAccess.get_file_as_string(Diary.folder.path_join(one)).split("\n")).map(only_error.bind(who))))
	for one: String in newest(logs, LOGS):
		all["logs/" + one] = clean(ends_of(logs.path_join(one)), who)
	var crashes := crashes_here()
	for one: String in crashes:
		all["crashes/" + one] = clean(crashes[one].left(TAIL), who)
	var well := true
	for one: String in all:
		well = zip.start_file(one) == OK and zip.write_file(all[one].to_utf8_buffer()) == OK and zip.close_file() == OK and well
	return zip.close() == OK and well and ZIPReader.new().open(path) == OK # on a full disk everything above goes well, and the file is empty

# The files in a folder that changed last, the newest first.
static func newest(where: String, many: int, starts := "") -> Array:
	var dir := DirAccess.open(where)
	if not dir:
		return []
	var found := Array(dir.get_files()).filter(func(f: String) -> bool: return f.begins_with(starts))
	found.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(where.path_join(a)) > FileAccess.get_modified_time(where.path_join(b)))
	return found.slice(0, many)

# The beginning and the end of a file, in whole lines: an error in every frame of a long evening makes a log that is too long to read in one piece.
static func ends_of(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return ""
	var left_out := file.get_length() - HEAD - TAIL
	if left_out <= 0:
		return file.get_buffer(HEAD + TAIL).get_string_from_utf8()
	var head := file.get_buffer(HEAD)
	file.seek_end(-TAIL)
	var tail := file.get_buffer(TAIL)
	return "%s\n... %d letters left out ...\n%s" % [head.slice(0, maxi(head.rfind(10), 0)).get_string_from_utf8(), left_out, tail.slice(tail.find(10) + 1).get_string_from_utf8()]

# --- Nothing private ---

# Folders of a person, on all three systems, however the slashes are written.
static func homeless(text: String) -> String:
	for home: String in [OS.get_environment("HOME"), OS.get_environment("USERPROFILE")]:
		if home.length() > 3: # and /Users/al is not the beginning of /Users/albert. Without UCP a big Ö is another letter than a small ö
			var way := r"[\\/]+".join(Array(home.replace("\\", "/").split("/", false)).map(func(part: String) -> String: return r"\Q%s\E" % part))
			text = RegEx.create_from_string(r"(*UCP)(?i)[\\/]*%s(?![\w.-]*\w)" % way).sub(text, "~", true)
	if not words:
		for what: String in [r"(?i)(?:[a-z]:)?[\\/]+(?:users|home|documents and settings)[\\/]+[^\\/\s\"':;,)]+(?: [^\\/\s\"':;,)]+)*(?=[\\/])", r"(?i)(?:[a-z]:)?[\\/]+(?:users|home)[\\/]+[^\\/\s\"':;,)]+"]:
			words.append(RegEx.create_from_string(what))
	for what in words:
		text = what.sub(text, "~", true)
	return text

# What the engine and the system wrote, without names, addresses, links and codes. The one line about addresses with colons takes everything that has two colons
# side by side or three colons in all, so the time of day stays.
static func clean(text: String, who := names()) -> String:
	text = homeless(text)
	for pair: Array in [[r"(?i)\b[a-z]:[\\/]+(?:[^\\/:*?\"<>|\r\n']+[\\/]+)*", ".../"], [r"(?i)/(?:volumes|media|mnt|run/media|opt|srv)/(?:[^/:\"\r\n']+/)*", ".../"], [r"(?i)\bgrave-\w+", "CODE"], [r"(?i)\b(?:https?|wss?)://(?!godotengine\.org|docs\.godotengine\.org)\S+", "LINK"],
			[r"(?<![\d.])(?<!version: )(?:(?:25[0-5]|2[0-4]\d|1?\d?\d)\.){3}(?:25[0-5]|2[0-4]\d|1?\d?\d)(?![\d.]*\d)(?::\d+)?", "ADDRESS"],
			[r"(?i)(?<![\w:.])(?=(?:[0-9a-f]*:){3}|[0-9a-f:]*::)[0-9a-f:]{3,}(?:%\w+)?(?!\w)", "ADDRESS"], [r"[\w.+-]+@[\w-]+(?:\.[\w-]+)+", "MAIL"]]:
		text = RegEx.create_from_string(pair[0]).sub(text, pair[1], true)
	for name: String in who:
		text = RegEx.create_from_string(r"(*UCP)(?i)(?<![\p{L}\d])(?<!res://game/)\Q%s\E(?![\p{L}\d])" % name).sub(text, "NAME", true)
	return text

# A line of a diary. The game says nothing private there, but what the engine said in an error can hold anything. Cut only once the text is clean: nobody would know half an address.
static func only_error(line: String, who: Array) -> String:
	if '"said":' not in line:
		return line
	var json := JSON.new()
	if json.parse(line) != OK: # the game crashed in the middle of the line
		return ""
	json.data.said = clean(json.data.said, who).left(300)
	return JSON.stringify(json.data, "", false)

# What the player and the computer are called. A name that is a word of the engine, like "user", says nothing about anybody, and without the word no error could be read.
static func names() -> Array:
	var all := {}
	for what: String in ["USER", "USERNAME", "LOGNAME", "COMPUTERNAME", "HOSTNAME", "USERDOMAIN"]:
		all[OS.get_environment(what)] = true
	for what: String in ["HOME", "USERPROFILE"]:
		all[OS.get_environment(what).replace("\\", "/").get_file()] = true
	var said := []
	if OS.get_name() != "Windows" and OS.execute("/usr/bin/uname", ["-n"], said) == OK: # an app that starts with a click isn't told
		all[said[0].strip_edges().get_slice(".", 0)] = true
	return all.keys().filter(func(n: String) -> bool: return n.length() > 1 and n.to_lower() not in COMMON)

# --- What the system knows about crashes of the game ---

# {file: text}. Only what helps to find the fault, never the whole report. Not under the name that the system gave, because older Macs put the computer's name there.
static func crashes_here() -> Dictionary:
	var all := {}
	if crash_folder or OS.get_name() == "macOS":
		var home := OS.get_environment("HOME").path_join("Library/Logs/DiagnosticReports")
		var found := []
		for where: String in [crash_folder] if crash_folder else [home, home + "/Retired"]:
			found += newest(where, 99, "Gravescraper").map(func(f: String) -> String: return where.path_join(f))
		found = found.filter(func(f: String) -> bool: return f.ends_with(".ips") and Time.get_unix_time_from_system() - FileAccess.get_modified_time(f) < OLD)
		found.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(a) > FileAccess.get_modified_time(b))
		for i in mini(found.size(), CRASHES):
			all["mac %d.txt" % (i + 1)] = mac_crash(FileAccess.get_file_as_string(found[i]))
	elif OS.get_name() == "Windows": # the last crashes and hangs of all programs
		var said := []
		OS.execute("wevtutil", ["qe", "Application", "/q:*[System[(EventID=1000 or EventID=1002) and TimeCreated[timediff(@SystemTime) <= %d]]]" % (OLD * 1000), "/c:60", "/rd:true", "/f:xml"], said)
		var found := windows_crashes("".join(said))
		if found:
			all["windows.txt"] = found
	elif OS.get_name() == "Linux" and FileAccess.file_exists("/usr/bin/coredumpctl"):
		var said := []
		OS.execute("/usr/bin/coredumpctl", ["info", "--no-pager", "-r", "-n", str(CRASHES), "--since=-14d", "COREDUMP_COMM=" + OS.get_executable_path().get_file().left(15)], said)
		if said and "Signal:" in said[0]:
			all["linux.txt"] = only(said[0], LINUX)
	return all

# The lines that begin with one of the words, or hold the word early on.
static func only(text: String, wanted: Array) -> String:
	return "\n".join(Array(text.split("\n")).filter(func(l: String) -> bool: return wanted.any(func(w: String) -> bool: return w in l.strip_edges().left(40).to_lower())).slice(0, 120))

# Windows writes in the language of the player, so only the numbers count, and which thing comes at which place. Later there are folders.
static func windows_crashes(text: String) -> String:
	var out := []
	for event in text.split("</Event>"):
		var said := RegEx.create_from_string("<Data[^>]*>([^<]*)</Data>").search_all(event).map(func(m: RegExMatch) -> String: return m.get_string(1))
		if out.size() < CRASHES and said.size() > 1 and said[0].to_lower().begins_with("gravescraper"):
			var stuck := "1002</EventID>" in event
			out.append("%s %s, world time" % ["Windows: the game hung at" if stuck else "Windows: the game crashed at", event.get_slice("SystemTime=", 1).substr(1, 19)])
			if not stuck and said.size() > 7:
				out.append("  exception %s in %s (version: %s) + %s" % [said[6], said[3], said[4], said[7]])
	return "\n".join(out)

# A report of macOS is a line about the app, and then everything there is to know. The parts of the program by name, and where in the parts the threads were.
static func mac_crash(text: String) -> String:
	var all: Variant = JSON.parse_string(text.substr(text.find("\n") + 1))
	if not all is Dictionary:
		return "This report of the system can't be read."
	var out := []
	for key: String in ["captureTime", "procLaunch", "osVersion", "modelCode", "cpuType", "translated", "bundleInfo", "exception", "termination", "asi", "vmSummary"]:
		if all.has(key):
			out.append("%s: %s" % [key, JSON.stringify(all[key])])
	var images: Array = all.get("usedImages", [])
	var threads: Array = all.get("threads", [])
	for thread: Dictionary in threads.filter(func(t: Dictionary) -> bool: return t.get("triggered", false)) + threads.filter(func(t: Dictionary) -> bool: return not t.get("triggered", false)): # the page shows only the beginning
		var guilty: bool = thread.get("triggered", false)
		out.append("\nthread %s%s" % [thread.get("name", thread.get("queue", "?")), " CRASHED" if guilty else ""])
		for f: Dictionary in thread.get("frames", []).slice(0, 80 if guilty else 6):
			var i := int(f.get("imageIndex", -1))
			var image: Dictionary = images[i] if i >= 0 and i < images.size() else {}
			out.append("  %s + %d %s" % [image.get("name", "?"), f.get("imageOffset", 0), f.get("symbol", "")])
	for image: Dictionary in images:
		if str(image.get("name", "")).begins_with("Gravescraper"): # to find the lines of the engine
			out.append("\nprogram %s %s" % [image.get("uuid", ""), image.get("arch", "")])
	return "\n".join(out)

# --- The computer, the settings, and the game right now ---

static func about(arena: Node3D, who: Array) -> Dictionary:
	var memory := OS.get_memory_info()
	var driver := OS.get_video_adapter_driver_info()
	var window := arena.get_window()
	var screens := []
	for i in DisplayServer.get_screen_count():
		screens.append({size = str(DisplayServer.screen_get_size(i)), pictures = snappedf(DisplayServer.screen_get_refresh_rate(i), 0.1), scale = DisplayServer.screen_get_scale(i), main = i == window.current_screen})
	var settings := {}
	var config: ConfigFile = arena.hud.config
	for part: String in config.get_sections():
		if part != "learnt":
			for key: String in config.get_section_keys(part): # numbers and yes or no. A text could be anything
				if typeof(config.get_value(part, key)) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]:
					settings[part + " " + key] = config.get_value(part, key)
	for what: String in Settings.now: # also what the player has never changed
		settings[Settings.ALL[what][0] + " " + what] = Settings.now[what]
	return {
		made = Time.get_datetime_string_from_system(false, true), version = Version.text(), engine = Engine.get_version_info().string, crashed = Diary.crashed, diary = Diary.name_of_file,
		system = {name = OS.get_name(), kind = OS.get_distribution_name(), version = OS.get_version_alias(), model = clean(OS.get_model_name().strip_edges(), who), processor = OS.get_processor_name(), cores = OS.get_processor_count(), built_for = Engine.get_architecture_name(),
			memory = "%.1f GB" % (memory.get("physical", 0) / 1073741824.0), free_with_swap = "%.1f GB" % (memory.get("available", 0) / 1073741824.0)},
		graphics = {chip = RenderingServer.get_video_adapter_name(), maker = RenderingServer.get_video_adapter_vendor(), way = "%s %s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()],
			driver = " ".join(driver), kind = ["other", "in the processor", "separate", "virtual", "none, the processor draws"][clampi(RenderingServer.get_video_adapter_type(), 0, 4)]},
		sound = {driver = AudioServer.get_driver_name(), rate = roundi(AudioServer.get_mix_rate()), delay = snappedf(AudioServer.get_output_latency() * 1000, 0.1)}, # never the name of the device: headphones are often called after the player
		screens = screens,
		window = {size = str(window.size), full = arena.hud.is_full(), rhythm = {DisplayServer.VSYNC_DISABLED: "off", DisplayServer.VSYNC_ENABLED: "on", DisplayServer.VSYNC_MAILBOX: "fast"}.get(DisplayServer.window_get_vsync_mode(), "?"), limit = Engine.max_fps, lines = roundi(arena.lines.lines)},
		settings = settings,
		now = {seconds = roundi(Time.get_ticks_msec() / 1000.0), tower = arena.tower_seed, floor = arena.wave, over = arena.over, friends = arena.coop.net.others().size() if arena.coop else 0},
	}
