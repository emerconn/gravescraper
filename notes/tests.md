---
paths:
  - "test/test_*.gd"
  - "test/coop.sh"
  - "test/unused.sh"
  - "test/check_notes.mjs"
  - "test/check_words.mjs"
  - "scripts/test.sh"
  - "scripts/try.sh"
  - "scripts/report.mjs"
  - "scripts/note_hint.mjs"
  - ".claude/settings.json"
  - ".github/workflows/check.yml"
---

# Tests: run the right suites fast, and write new suites

Which suite checks what is in [suites](suites.md). Pictures and frame rates are in [measuring](measuring.md), the scenes for listening in [sound-tests](sound-tests.md).

## Run suites

- **A few suites here** (six at most): `SUITES="guns aims fits" scripts/test.sh 2>&1 | grep -E "^FAIL|ONCE|TOOK|ERROR|PASSED"`, 10 to 60 seconds together.
- **One test alone:** `docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_edge.gd -- ledge <function>`. The first lines of each test script explain `--`.
- **Everything on GitHub:** commit, then `scripts/try.sh`: all suites, the apps, and real apps that play together, in about five minutes. The command says at once what breaks.
- **Read a run:** `node scripts/report.mjs` shows the newest run on `main`: what is broken and why, what failed only by chance, and the longest suites. `node scripts/report.mjs <run> chaos` shows what `chaos` said wherever `chaos` failed.
- **How rare is a failure?** `TIMES=10 scripts/try.sh hangs` runs the suite on ten machines, and `node scripts/report.mjs flaky` lists the weakest suites of 20 runs.
- **At most five games at once** (`GAMES` in `scripts/test.sh`), for all agents together, because the user plays on this computer. The co-op suites run in real time and fail on a busy machine, so `test.sh` gives the co-op suites more of the processor (`--cpu-shares`).
- **Never edit files while a suite runs:** a second try reads the files again.

## What the output means

- **`ONCE, so X runs again`:** zombies are random, so only a second failure counts. Make the named test less strict, or fix what the test found.
- **Why suites turned red by chance** (all red runs of two days, 2027-01-01): one body shot in four that would kill only takes the legs (`CLING`), so an enemy that has to die of a shot in a test gets `crawling = true`. An enemy right beside the player is in the way, gets torn apart by the iron coffin, or is a summoner that attacks instead of casting: put player and enemy back in place right before the check. Enemies of a tide hang at the edge before the tide comes, so count `to_spawn` and `alive` together.
- **Five suites with friends at once on a GitHub machine** (`scripts/test.sh`), never more: with seven the games stood still for moments, and 9 of 20 runs had a chance failure in `loose`, `hosts` or `faces`. With five, 2 of 145 suites had one (2027-01-01).
- **With friends, every machine looks at the same moment:** first `all_at`, then write the number down. What one machine sets (`to_spawn`) the other machine may overwrite with a message that was still on the way, so set the number once more when all clocks stand (`empty_floor`).
- **`SCRIPT ERROR` fails at once:** the tests go on after the error, but the real app may crash there.
- **`FAIL X hangs`:** no end after 300 seconds on GitHub, 900 in Docker. The log also says after which check, and in which line (`GDScript backtrace`).
- **Leak lines at the end:** a node was made and never added to the scene, or a test quit without freeing the game. `free` every such node.
- **"The caller thread can't call `propagate_notification`" and signal 11** (`godot+0x3d49...`) was Godot's mixer, reading volumes the engine had freed. Since `mixer_rests` in `arena.gd` a real fault.

## Write a test

- **A new suite needs two places:** the function in a test script, and `<script>:<suite>` on one line of `test/suites.txt`, the list that `scripts/test.sh` and GitHub both read. Add a row to the table below.
- **No suite takes longer than about a minute** (`TOOK`), because all wait for the longest. The 16 machines are full (four cores each, `test/suites.txt`), so only cheaper suites make a run faster. Cut a long suite in pieces, each with a separate game (`on_the_range`).
- **Suites are deaf** (`_init` in `test_fps.gd`): every sound is a second of silence, which the game plays, stops and counts as ever, because making sounds was two thirds of the cost. `HEARS` lists the suites with real sounds, `makes_real([...])` makes single sounds real in a deaf suite (all 1,500 take minutes on a busy machine), and a script that isn't called `test_…gd` always has real sounds.
- **On a busy machine the game is slower than the clock**, because a frame counts for 67 ms at most, and bodies and fires last longer than a `wait` thinks. Wait by the clock, never by a number of frames. A late friend waits for a file of the first player, never for seconds.
- **Other threads do nothing in suites** except in `threads`, because suites count frames.
- **Ask `is_instance_valid` first** about every enemy that may be gone: calling a freed object kills even the debug engine.
- **Shooting at a zombie on the wall:** `aim` takes a player who leans out back in. Stand right over the zombie and look a little past straight down, as `debts` does. A body that goes over the edge takes along any zombie that hangs there.
- **Go after the enemy** (`goes_after`): a shotgun throws a gargoyle 20 metres away or behind a wall, and from there not one of 60 shots kills.
- **Every loop that waits needs an end.**
- **A jam that comes once in hundreds of passes** is quick to find without the game's steps: call `move_and_slide` in a loop from thousands of random places (`no_jams` in `test_rig.gd`, seconds for 8,000 passes), and count who stands still.
- **Measure free room with the body** (`test_move`), not with rays: rays look over a low ledge, where the bot got stuck.
- **In `carry`** a horizontal scythe cut can take just the legs: check that the crawler still has the warhead before the kill. Clear loose arms before checking F and V on the dropped shell: a club in reach takes F.

## Files

| File | What the file does |
|---|---|
| `test/test_chaos.gd` | `-- chaos 7 5` plays seed 7 for five minutes, `-- pairs 0 4` puts everything in `holds.gd` in the middle of everything else. |
| `test/check_notes.mjs` | Every script has a note, notes and lines are short, every suite has a group. With file names or words of the user: which note to read. |
| `scripts/note_hint.mjs` | The hint for Claude Code after a command: which note belongs to the script. Started by `.claude/settings.json`, once in two hours for each note and helper. |
| `test/check_words.mjs` | Nouns only: fails on every pronoun in a comment, note, test message or text of the game, and on a commit without a word like `feat:` ([releases](releases.md)). Fix the text, never the check. |
| `test/unused.sh` | Nothing unneeded, no name twice in a `match`, no change that only hits a copy. |
