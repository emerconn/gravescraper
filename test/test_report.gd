extends "res://test/test_fps.gd"
# The report a friend can save (report.gd) and the diary of the last starts (diary.gd): what is in the file, that a crash is noticed, and above all that nothing
# in the file says who the friend is.
# docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_report.gd -- report

const Report := preload("res://game/report.gd")
const Diary := Report.Diary
const AT := "user://of_the_suite"
const SECRETS := ["friedolin", "Friedolin", "GRUFTI-PC", "192.168.7.31", "84.17.9.222", "fe80::1c2b:3aff:fe4d:5e6f", "2a02:908:1:2::17", "abcdefghjk", "some.one@example.com", "Oma", "Platte", "Spiele"]
const NASTY := """Godot Engine v4.8.stable.official
Metal 4.0 - Forward+ - Using Device #0: Apple - Apple M4 Max (Apple9)
ERROR: Can't open file '/Users/friedolin/Gravescraper.app/x.pck' for friedolin on GRUFTI-PC.
ERROR: Can't open file 'C:\\Users\\Friedolin\\AppData\\Local\\x.pck', and C:/Users/friedolin/y, and /home/friedolin
ERROR: no line to 192.168.7.31:27414 or 84.17.9.222, fe80::1c2b:3aff:fe4d:5e6f, 2a02:908:1:2::17
ERROR: Can't load E:\\Omas Spiele\\bin\\d3d12.dll, 'E:/Omas Spiele/x.txt' or /Volumes/Omas Platte/lib.dylib, version: 0.3.0.0
grave-abcdefghjkmnpqrstuvwxyz2345678 http://192.168.7.31:27415/abcdefghjk some.one@example.com
SCRIPT ERROR: Invalid access to property 'health' on a null instance.
   at: hurt (res://game/player.gd:1057) at 22:41:07, driver 32.0.15.6094
"""
const CRASH := """{"app_name":"Gravescraper","timestamp":"2026-12-28 22:41:07.00 +0100","bug_type":"309"}
{"userID":501,"captureTime":"2026-12-28 22:41:07.1234 +0100","crashReporterKey":"SECRETKEY-1","procPath":"/Users/friedolin/Gravescraper.app/Contents/MacOS/Gravescraper","modelCode":"Mac16,1",
"osVersion":{"train":"macOS 27.2"},"exception":{"type":"EXC_BAD_ACCESS","signal":"SIGSEGV"},"faultingThread":0,"threads":[{"triggered":true,"queue":"main","frames":[{"imageOffset":1234,"imageIndex":0,"symbol":"hurt"}]}],
"usedImages":[{"name":"Gravescraper","uuid":"aa-bb","arch":"arm64","path":"/Users/friedolin/Gravescraper.app"}]}"""

const LINUX := """           PID: 4711 (Gravescraper.x8)
           UID: 1000 (friedolin)
        Signal: 11 (SEGV)
     Timestamp: Mon 2026-12-28 22:41:07 CET (3min ago)
  Command Line: /home/friedolin/Gravescraper.x86_64
      Hostname: GRUFTI-PC
       Message: Process 4711 (Gravescraper.x8) of user 1000 dumped core.
                Stack trace of thread 4711:
                #0  0x0000000001c2d3e4 n/a (Gravescraper.x86_64 + 0x182d3e4)
"""

const WINDOWS := """<Event xmlns='http://schemas.microsoft.com/win/2004/08/events/event'><System><Provider Name='Application Error'/><EventID>1000</EventID><TimeCreated SystemTime='2026-12-28T21:41:07.1234567Z'/><Computer>GRUFTI-PC</Computer></System><EventData><Data Name='AppName'>Gravescraper.exe</Data><Data Name='AppVersion'>0.3.0.0</Data><Data Name='AppTimeStamp'>6b1a82c5</Data><Data Name='ModuleName'>nvwgf2umx.dll</Data><Data Name='ModuleVersion'>32.0.15.6094</Data><Data Name='ModuleTimeStamp'>6b1a82c5</Data><Data Name='ExceptionCode'>c0000005</Data><Data Name='FaultingOffset'>00000000028cb05e</Data><Data Name='ProcessId'>0x1f</Data><Data Name='ProcessCreationTime'>0x1</Data><Data Name='AppPath'>C:\\Users\\Friedolin\\Gravescraper.exe</Data></EventData></Event>
<Event><System><EventID Qualifiers='0'>1002</EventID><TimeCreated SystemTime='2026-12-28T20:00:01.0Z'/></System><EventData><Data>Gravescraper.exe</Data><Data>0.3.0.0</Data><Data>1a4</Data></EventData></Event>
<Event><System><EventID>1000</EventID><TimeCreated SystemTime='2026-12-28T19:00:01.0Z'/></System><EventData><Data>Kontoauszug.exe</Data><Data>1</Data><Data>C:\\Gravescraper</Data></EventData></Event>"""

const ODD := [["al", "/Users/al", "Als-Mac"], ["user", "C:\\Users\\user", "PLAYER"], ["Max Mustermann", "C:\\Users\\Max Mustermann", "DESKTOP-A1B2C3"], ["Jörg Müller", "C:\\Users\\Jörg Müller", "JÖRG-PC"], ["jörg", "/var/home/jörg", "jörgs-kiste"],
	["O'Brien", "C:\\Users\\O'Brien", "obrien"], ["error", "/home/error", "bolt"], ["a", "/home/a", "x"], ["a+b(c)", "C:\\Users\\a+b(c)", "PC$1"], ["Tim", "C:\\Users\\timsc", "TIMS-PC"]] # the player, the folder, the computer

func _initialize() -> void:
	for part: String in ["diary", "logs", "crashes", "out"]:
		DirAccess.make_dir_recursive_absolute(AT.path_join(part))
		for f in DirAccess.get_files_at(AT.path_join(part)):
			DirAccess.remove_absolute(AT.path_join(part).path_join(f))
	Diary.folder = AT + "/diary"
	Report.logs = AT + "/logs"
	Report.crash_folder = AT + "/crashes"
	Report.folder = AT + "/out"
	OS.set_environment("USER", "friedolin")
	OS.set_environment("COMPUTERNAME", "GRUFTI-PC")
	put("logs/godot.log", NASTY)
	put("crashes/Gravescraper-2026-12-28-224107.ips", CRASH)
	for i in 6:
		put("diary/2026-12-0%d 10.00.00 99999999.jsonl" % (i + 1), '{"t":1,"what":"start"}\n{"t":9,"what":"floor","floor":4}\n' + ('{"t":10,"what":"quit"}\n' if i < 5 else ""))
	var linux := Report.only(LINUX, Report.LINUX)
	check("SEGV" in linux and "0x182d3e4" in linux and "friedolin" not in linux and "GRUFTI" not in linux and "1000" not in linux, "of a crash on Linux only the signal and the places stay: %s" % linux.replace("\n", " | "))
	var windows := Report.windows_crashes(WINDOWS)
	check("crashed at 2026-12-28T21:41:07" in windows and "exception c0000005 in nvwgf2umx.dll (version: 32.0.15.6094) + 00000000028cb05e" in Report.clean(windows) and "hung at 2026-12-28T20:00:01" in windows and not "Friedolin" in windows and not "Konto" in windows, "and on Windows, whatever language Windows speaks: %s" % windows)
	odd_names()
	log_of_an_evening()
	await plays()
	await finish()

# Names that are short, have spaces or are words of the engine: no name stays, and the errors can still be read.
func odd_names() -> void:
	var kept := {}
	for what: String in ["USER", "USERNAME", "HOME", "USERPROFILE", "COMPUTERNAME"]:
		kept[what] = OS.get_environment(what)
		OS.set_environment(what, "")
	for one: Array in ODD:
		var windows: bool = ":" in one[1]
		OS.set_environment("USERNAME" if windows else "USER", one[0])
		OS.set_environment("USERPROFILE" if windows else "HOME", one[1])
		OS.set_environment("COMPUTERNAME", one[2])
		var text := Report.clean("SCRIPT ERROR: Can't open '%s/x.pck' or %s for (%s) on %s, %s2/y.\n   at: hurt (res://game/player.gd:7), strike (res://game/bolt.gd:3) in all signals" % [one[1], one[1].to_upper(), one[0], one[2], one[1]])
		var told := RegEx.create_from_string("(?i)(?<![\\p{L}\\d])(?<!game/)(?:\\Q%s\\E|\\Q%s\\E)(?![\\p{L}\\d])" % [one[0], one[2]]).search(text.replace("SCRIPT ERROR", ""))
		check((not told or one[0] in ["user", "a", "error"]) and one[1].get_file().to_lower() + "2" not in text.to_lower() and "SCRIPT ERROR: Can't open '~/x.pck' or ~ for" in text and "player.gd:7), strike (res://game/bolt.gd:3) in all signals" in text, "%s on %s: %s" % [one[0], one[2], text.replace("SCRIPT ERROR", "").replace("\n", " | ")])
		for what: String in ["USER", "USERNAME", "HOME", "USERPROFILE"]:
			OS.set_environment(what, "")
	for what: String in kept:
		OS.set_environment(what, kept[what])

# An error in each frame of a long evening: 50 megabytes.
func log_of_an_evening() -> void:
	var file := FileAccess.open(AT + "/evening.log", FileAccess.WRITE)
	file.store_string("the first line\n")
	var many := "ä: the same thing went wrong again, for the sixtieth time in this second\n".repeat(14000)
	for i in 50:
		file.store_string(many)
	file.store_string("the last line\n")
	file.close()
	var from := Time.get_ticks_msec()
	var text := Report.ends_of(AT + "/evening.log")
	check(text.begins_with("the first line\n") and text.ends_with("the last line\n") and text.length() < Report.HEAD + Report.TAIL + 100 and "letters left out" in text and Time.get_ticks_msec() - from < 500, "of a long log the beginning and the end stay: %d letters after %d ms" % [text.length(), Time.get_ticks_msec() - from])
	DirAccess.remove_absolute(AT + "/evening.log")

func put(at: String, text: String) -> void:
	FileAccess.open(AT.path_join(at), FileAccess.WRITE).store_string(text)

func lines(what: String) -> Array:
	return Array(FileAccess.get_file_as_string(Diary.folder.path_join(Diary.name_of_file)).split("\n", false)).map(JSON.parse_string).filter(func(l: Dictionary) -> bool: return l.what == what)

func plays() -> void:
	var a: Node3D = await new_game()
	check(Diary.file == null, "a test writes no diary unasked")
	var diary: Node = a.get_children().filter(func(n: Node) -> bool: return n is Diary)[0]
	a.loaded = true
	a.player.god = true
	diary.begins()
	check(Diary.all().size() == Diary.KEPT, "the diaries of %d starts are kept" % Diary.KEPT)
	check(Diary.crashed.begins_with("2026-12-06"), "the last game never said goodbye, so that game crashed %s" % Diary.crashed)
	Diary.crashed = ""
	var other := "2026-12-07 10.00.00 %d.jsonl" % OS.get_process_id()
	put("diary/" + other, '{"t":1,"what":"start"}\n')
	await diary.looks_back(other)
	check(Diary.crashed == "", "but a second game that is still running has not crashed")
	DirAccess.remove_absolute(Diary.folder.path_join(other))
	Diary.crashed = "2026-12-06 10.00.00 99999999.jsonl"
	a.hud.console.run("floor 3")
	a.hud.console.run("give rifle 1")
	await frames(120)
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 4000: # frames are counted in real time
		await frames(10)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(k: int) -> void: # errors on eight threads at once, and also from the main thread
		push_error("Can't open file '/Users/friedolin/x.pck'\nfriedolin on GRUFTI-PC, 192.168.7.31:27414, try %d" % k), 8, 8, true))
	push_warning("only a warning")
	a.hud.console.run("floor 4")
	await frames(60)
	push_error("the same again%s, from: 192.168.7.31" % " and again".repeat(27)) # letter 300 is in the middle of the address
	a.game_over()
	await frames(60)
	check(lines("run").size() == 1 and lines("run")[0].seed == 1, "a run is in the diary with the tower %s" % [lines("run")])
	check(lines("floor").any(func(l: Dictionary) -> bool: return l.floor == 3 and l.theme), "and the floor %s" % [lines("floor")])
	check(lines("guns").any(func(l: Dictionary) -> bool: return "rifle 1" in l.guns), "and the guns %s" % [lines("guns")])
	check(lines("dead").size() == 1, "and the death %s" % [lines("dead")])
	var errors := lines("error")
	check(errors.map(func(l: Dictionary) -> int: return int(l.floor)) == [3, 4] and errors[0].t > 1 and "x.pck" in errors[0].said and errors[1].said.begins_with("the same again") and ":" in errors[0].at and lines("warning").size() == 1, "and each error once on each floor, with the time %s" % [str(errors).replace("ERROR", "").replace("\n", " ")])
	var told := lines("frames").filter(func(l: Dictionary) -> bool: return l.at == "floor 3")
	check(told.size() > 0 and told[0].slow > 0 and told[0].spot.size() == 5, "and the frames, with the place of the slowest frame %s" % [told])
	saves(a)
	Diary.ends()
	check(Diary.ended(Diary.folder.path_join(Diary.name_of_file)), "a game that the player leaves says goodbye")
	a.queue_free()
	await frames(3)

func saves(a: Node3D) -> void:
	a.hud.config.set_value("sound", "name", "friedolin")
	var file := Report.make(a)
	a.hud.config.erase_section_key("sound", "name")
	var zip := ZIPReader.new()
	check(file != "" and zip.open(file) == OK, "the report is a zip %s" % file)
	var all := {}
	for one in zip.get_files():
		all[one] = zip.read_file(one).get_string_from_utf8()
	zip.close()
	check(all.keys().any(func(f: String) -> bool: return f.begins_with("diary/")) and all.has("logs/godot.log") and all.has("report.json") and all.has("crashes/mac 1.txt"), "with diaries, logs, crashes and the computer %s" % [all.keys()])
	var said := []
	for secret: String in SECRETS + ["SECRETKEY", OS.get_environment("HOME") + "/"]:
		for one: String in all:
			if secret in all[one]:
				said.append([secret, one])
	var number := RegEx.create_from_string("(?i)(uid|user ?id)\\W{0,6}501\\b") # the friend's number on a Mac. 501 alone may be a frame rate or a time
	for one: String in all:
		if number.search(all[one]):
			said.append(["501", one])
	check(said.is_empty(), "nothing in the report says who the friend is %s" % [said])
	var text: String = all["logs/godot.log"]
	check("Apple M4 Max" in text and "res://game/player.gd:1057" in text and "22:41:07" in text and "32.0.15.6094" in text and "/d3d12.dll" in text and "/lib.dylib" in text and "version: 0.3.0.0" in text and "x.pck" in text, "but all that helps is there: %s" % text.replace("SCRIPT ERROR", "").replace("ERROR", "").replace("\n", " | "))
	var errors := "".join(all.keys().filter(func(f: String) -> bool: return f.begins_with("diary/")).map(func(f: String) -> String: return all[f]))
	check('"what":"error"' in errors and "x.pck" in errors and "NAME on NAME, ADDRESS, try" in errors and "the same again" in errors and "192.1" not in errors, "an error in the diary says nothing about the friend either, however long the error is")
	check("EXC_BAD_ACCESS" in str(all.values()) and "Gravescraper + 1234 hurt" in str(all.values()), "also where the game crashed")
	var about: Dictionary = JSON.parse_string(all["report.json"])
	check(about.sound.keys() == ["delay", "driver", "rate"] and about.sound.driver and about.sound.rate > 0 and about.system.model is String, "and the sound driver and the model of the computer, but not what the headphones are called: %s %s" % [about.sound, about.system.model])
	check(about.version and about.system.cores > 0 and about.crashed.begins_with("2026-12-06") and about.now.floor == 4, "and the computer, the version and the floor %s" % [about])
