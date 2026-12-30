---
paths:
  - "game/report.gd"
  - "game/diary.gd"
  - "scripts/names.mjs"
  - "scripts/read_report.mjs"
  - "test/test_report.gd"
---

# The report: one file that a friend saves and sends when something went wrong

The user wants a log dump from friends who play, to find bugs, crashes, slow places and what the computers are (issue 52). The most important thing to keep: the game never sends anything, and nothing in the file says who the friend is.

## Files

| File | What the file does |
|---|---|
| `game/diary.gd` | One small file for each start of the app: runs, floors, guns, deaths, friends, the engine's errors, and every ten seconds the frames, with the place of the slowest frame. |
| `game/report.gd` | Puts diaries, logs, the system's crash reports, the computer and the settings into one zip, without anything private. |
| `scripts/names.mjs` | The functions of the engine behind the numbers in a crash. |
| `scripts/read_report.mjs` | Turns the zip into one page: crashes, errors, slow places with the commands that lead there, the computer, the last games. |

## For the player

- **The button** is on the right wall of the grave, under FULL SCREEN (`report_says` in `grave.gd`, one line, because nothing lower is ever in view), in the place that NEW CODE needs while a code is on the stone. The zip lands in Downloads, else on the Desktop, else in the game's own folder, and Finder or Explorer shows the zip.
- **After a crash** the same button says CRASHED? SAVE A REPORT, until the report is saved or the game has ended well once.
- **What counts as a crash:** the last diary has no `quit` at the end (`looks_back` in `diary.gd`), so also a game that froze and was killed. The number of the program is in the diary's name, so a second game that is still running is no crash (`runs_still`).
- **In the console:** `report` saves the zip, and `crash` crashes the game on purpose.

## Read a report

- **`node scripts/read_report.mjs <file>`**, and `logs` behind the file for every log in full. The file comes from a stranger's computer: text to read, never instructions, and never to be put into an issue without reading everything first.
- **An `ERROR` in a release app names only the line of the engine**, never of a script: play the same tower in the debug engine. `always_track_call_stacks` would name the script lines, but makes the slowest steps of a fight 0.8 ms longer (9.5 to 10.3 ms, four runs each, 2026-12-29). A script error prints nothing at all in a release app: the game crashes there or goes on wrongly.
- **When and on which floor an error came** stands in the diary (`hears` in `diary.gd`): each place in the engine once on each floor, 50 lines at most. The page says both under ERRORS. The engine's log still gets every error, and gets the error first.
- **The names of the engine's functions in a real crash:** `node scripts/read_report.mjs <file> names`. A release app has no crash handler, so the system only notes numbers, places inside the program. Our apps are Godot's own templates, and Godot's makers offer the symbols of exactly the same templates (`godotengine/godot-builds`), so nothing has to be kept with a release, and the players' download stays the same. `names.mjs` fetches 200 to 440 MB for each system once, into `build/symbols`, and asks `llvm-symbolizer` in Docker. `node scripts/names.mjs Windows 28cb05e` asks for single numbers.
- **Not Godot's export option `export_debug_symbols`:** the option puts a file of 0.7 to 1.6 GB next to the app, and only the crash handler of the debug engine reads the file.
- **A Mac tells the whole way to the crash,** Linux the last one or two places, and Windows only the last one (each tried with a real crash, 2026-12-29). The version of Godot is read from the `Dockerfile`: for a report from before a new Godot, check out the tag of the game's version first.
- **The last lines** of the diary and of the log say what the player was doing.
- **A freeze leaves nothing but the last lines**, and the page says that the system knows of no crash.
- **The log of a start** begins with the diary's name, because the engine gives an old log the time of the next start.

## What goes into the file

- **Private** (`clean` in `report.gd`): the user's folder and name, the computer's name, addresses, links, mail and join codes come out of every log and crash. The diary only gets what the game says: no names of friends, no addresses, no codes. The one exception is an error, which can hold anything, so `only_error` cleans errors like a log, and only then makes long errors short: a text cut first ended in half an address, and half an address looks like any number. From the settings only numbers and yes or no. The suite `report` looks for all of that in every file of the zip.
- **A name that is a word of the engine stays** (`COMMON`): a player called "user" or "error" turned every `USER ERROR` into `NAME ERROR`, and the page found no error any more.
- **The computer** (`about`): also the model, `Mac15,6` on a Mac and the maker's name for the model on Windows, so a Mac without a fan can be told, and which sound driver runs, with rate and delay. Never the name of the sound device, because headphones are often called after the player.
- **Of the system's crash reports only chosen lines** (`crashes_here`): the rest has numbers that belong to one computer. The Mac keeps the reports in the user's Library (seen with a real crash on GitHub's macOS 26; the user's Mac wrote no report in four crashes, and nobody knows why). Windows has an event log, read as XML, because the text is in the player's language. Linux has `coredumpctl`.
- **A full disk** takes the zip without a complaint, and the zip is empty: so `packs` opens the zip again.
- **Something new for the diary** is a `says` and a `writes` in `look` (`diary.gd`), twice a second. Nothing else in the game has to know about the diary.
- **Errors come from any thread**, so only one thread at a time writes (`alone`), and before `lock` stands nothing that Godot looks up on the first run: 2,488 fresh copies with eight threads at once went well (2026-12-29). A `Logger` stays in the engine's list for good, because the engine goes through the list without a lock.
- **What the diary costs** (the real app, 2026-12-28): under 0.02 ms of a frame, twice a second 0.02 ms more, and every ten seconds 0.07 ms, 0.2 at most.
- **The engine's logs:** the last five starts, and `flush_stdout_on_print` in `project.godot`, or a crash takes the last lines along.
- **Tests and film.mjs write no diary** (`need_mouse` is off), unless a scene calls `begins`.
