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
		put("diary/2026-12-0%d 10.00.00 1.jsonl" % (i + 1), '{"t":1,"what":"start"}\n{"t":9,"what":"floor","floor":4}\n' + ('{"t":10,"what":"quit"}\n' if i < 5 else ""))
	var linux := Report.only(LINUX, Report.LINUX)
	check("SEGV" in linux and "0x182d3e4" in linux and "friedolin" not in linux and "GRUFTI" not in linux and "1000" not in linux, "of a crash on Linux only the signal and the places stay: %s" % linux.replace("\n", " | "))
	await plays()
	await finish()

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
	check(Diary.crashed == "", "a game that was running a moment ago may still be running")
	a.hud.console.run("floor 3")
	a.hud.console.run("give rifle 1")
	await frames(int((Diary.STILL + 2) * 60))
	check(Diary.crashed.begins_with("2026-12-06"), "the last game never said goodbye, so that game crashed %s" % Diary.crashed)
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 4000: # frames are counted in real time
		await frames(10)
	a.hud.console.run("floor 4")
	await frames(60)
	a.game_over()
	await frames(60)
	check(lines("run").size() == 1 and lines("run")[0].seed == 1, "a run is in the diary with the tower %s" % [lines("run")])
	check(lines("floor").any(func(l: Dictionary) -> bool: return l.floor == 3 and l.theme), "and the floor %s" % [lines("floor")])
	check(lines("guns").any(func(l: Dictionary) -> bool: return "rifle 1" in l.guns), "and the guns %s" % [lines("guns")])
	check(lines("dead").size() == 1, "and the death %s" % [lines("dead")])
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
	check(all.keys().any(func(f: String) -> bool: return f.begins_with("diary/")) and all.has("logs/godot.log") and all.has("report.json") and all.has("crashes/Gravescraper-2026-12-28-224107.txt"), "with diaries, logs, crashes and the computer %s" % [all.keys()])
	var said := []
	for secret: String in SECRETS + ["SECRETKEY", OS.get_environment("HOME") + "/", "501"]:
		for one: String in all:
			if secret in all[one]:
				said.append([secret, one])
	check(said.is_empty(), "nothing in the report says who the friend is %s" % [said])
	var text: String = all["logs/godot.log"]
	check("Apple M4 Max" in text and "res://game/player.gd:1057" in text and "22:41:07" in text and "32.0.15.6094" in text and "/d3d12.dll" in text and "/lib.dylib" in text and "version: 0.3.0.0" in text and "x.pck" in text, "but all that helps is there: %s" % text.replace("SCRIPT ERROR", "").replace("ERROR", "").replace("\n", " | "))
	check("EXC_BAD_ACCESS" in str(all.values()) and "Gravescraper + 1234 hurt" in str(all.values()), "also where the game crashed")
	var about: Dictionary = JSON.parse_string(all["report.json"])
	check(about.version and about.system.cores > 0 and about.crashed.begins_with("2026-12-06") and about.now.floor == 4, "and the computer, the version and the floor %s" % [about])
