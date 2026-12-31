---
paths:
  - "test/test_*.gd"
  - "test/suites.txt"
  - "test/groups.mjs"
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

Pictures and frame rates are in [measuring](measuring.md), the scenes for listening in [sound-tests](sound-tests.md).

## Run suites

- **A few suites here** (six at most): `SUITES="guns aims fits" scripts/test.sh 2>&1 | grep -E "^FAIL|ONCE|TOOK|ERROR|PASSED"`, 10 to 60 seconds for all together. 
- **One test alone:** `docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_edge.gd -- ledge <function>`. The first lines of each test script explain `--`.
- **Everything on GitHub:** commit, then `scripts/try.sh`: all suites, the apps, and real apps that play together, in about five minutes. The command says at once what breaks, and shows the page of the run at the end.
- **Read a run:** `node scripts/report.mjs` shows the newest run on `main` on one page: what is broken and why, which systems played together, what failed only by chance, and the longest suites. `node scripts/report.mjs <run> chaos` shows what `chaos` said wherever `chaos` failed, also by chance.
- **How rare is a failure?** `TIMES=10 scripts/try.sh hangs` runs the suite on ten machines, and `node scripts/report.mjs flaky` lists the weakest suites of 20 runs.
- **At most five games at once** (`GAMES` in `scripts/test.sh`), for all agents together, because the user plays on this computer. The co-op suites run in real time and fail on a busy machine, so `test.sh` gives the co-op suites more of the processor (`--cpu-shares`).
- **Never edit files while a suite runs:** a second try reads the files again.

## What the output means

- **`ONCE, so X runs again`:** zombies are random, so only a second failure counts. Make the named test less strict, or fix what the test found.
- **`SCRIPT ERROR` fails at once:** the tests go on after the error, but the real app may crash there.
- **`FAIL X hangs`:** no end after 300 seconds on GitHub, 900 in Docker. The log also says after which check, and in which line (`GDScript backtrace`).
- **Leak lines at the end:** a node was made and never added to the scene, or a test quit without freeing the game. `free` every such node.
- **"The caller thread can't call `propagate_notification`" and signal 11** (`godot+0x3d49...`) was Godot's mixer, reading volumes the engine had freed. Since `mixer_rests` in `arena.gd` a real fault.

## Write a test

- **A new suite needs two places:** the function in a test script, and `<script>:<suite>` on one line of `test/suites.txt`, the list that `scripts/test.sh` and GitHub both read. Add a row to the table below.
- **No suite takes longer than about a minute** (`TOOK`), because all wait for the longest. The 16 machines are full (four cores each, `test/suites.txt`), so only cheaper suites make a run faster. Cut a long suite in pieces, each with a separate game (`on_the_range`).
- **Suites are deaf** (`_init` in `test_fps.gd`): every sound is a second of silence, which the game plays, stops and counts as ever, because making sounds was two thirds of the cost. `HEARS` lists the suites with real sounds, and a script that isn't called `test_…gd` always has real sounds.
- **On a busy machine the game is slower than the clock**, because a frame counts for 67 ms at most, and bodies and fires last longer than a `wait` thinks. Wait by the clock, never by a number of frames, and look for the body you mean instead of counting bodies. A late friend waits for a file of the first player, never for seconds.
- **Other threads do nothing in suites** except in `threads`, because suites count frames.
- **Ask `is_instance_valid` first** about every enemy that may be gone: calling a freed object kills even the debug engine.
- **Shooting at a zombie on the wall:** `aim` takes a player who leans out back in. Stand right over the zombie and look a little past straight down, as `debts` does. A body that goes over the edge takes along any zombie that hangs there.
- **Go after the enemy** (`goes_after`): a shotgun throws a gargoyle 20 metres away or behind a wall, and from there not one of 60 shots kills.
- **Every loop that waits needs an end**, or the test looks like a game that hangs.
- **Measure free room with the body** (`test_move`), not with rays: rays look over a low ledge, where the bot got stuck.
- **In `carry`** a horizontal scythe cut can take just the legs: check that the crawler still has the warhead before the kill. Clear loose arms before checking F and V on the dropped shell: a club in reach takes F.

## Which suite checks what

`coop` means one of `test/test_coop_*.gd`: `test/coop.sh` looks for the function with the name of the suite.

| Suite | Script | What the suite checks |
|---|---|---|
| `notes`, `unused` | `check_notes.mjs`, `check_words.mjs`, `unused.sh` | Notes, pronouns, commit words. No name or line in the game that nobody needs |
| `rules` | `test_rules.gd` | The basic rules, and the edge |
| `inside`, `high`, `floors`, `vaults` | `test_rooms.gd`, `high` in `test_rules.gd` | Ceilings, windows, doors, getting up. Floor 102. 2,400 generated floors |
| `rig`, `rig2`, `railings`, `hoist` | `test_rig.gd`, `test_hoist.gd` | Rigs: nothing flies through walkways. Over railings. The floor that hangs from the crane and leans |
| `goals`, `wages` | `test_goals.gd` | The jobs on a floor, and the current. A job stops paying |
| `edge`, `debt` | `test_over.gd`, `test_debt.gd` | Late dodges, enemies over the edge. Enemies who climb back, leaning out |
| `guns`, `aims`, `fits`, `bow`, `rope` | `test_guns.gd`, `test_fits.gd`, `test_rope.gd` | Every gun at every level. Blades, sights, shots. Attachments. The bow |
| `gore`, `wares`, `noises` | `test_gore.gd`, `test_wares.gd` | Wounds, pickups, stairs, fire, spitters. Reloads, blows, upgrades, console, boss. Every sound, really made |
| `fliers`, `drones`, `mech` | `test_fliers.gd`, `test_mech.gd` | Crows, floaters. Gargoyles, drones, Apache. The iron coffin |
| `kaboom`, `topple` | `test_kaboom.gd` | The KABOOM. The skyscraper falls |
| `freefall` to `freefall5` | `test_freefall.gd` | Free fall |
| `worm`, `throat`, `burst`, `meal`, `mistakes`, `robot` | `test_worm*.gd` | Worm |
| `bot` | `test_rules.gd` | A bot clears and climbs three floors |
| `ledge`, `ledge2`, `hook`, `overboard` | `test_edge.gd`, `test_hook.gd`, `test_overboard.gd` | Edge. Hook. The coffin falls |
| `dying`, `dying2`, `flight` | `test_last.gd`, `test_flight.gd` | Dragged, falling, one floor down and up again. The player is thrown |
| `hand`, `hand2`, `arm`, `staff`, `ride` | `test_hand.gd`, `test_arm.gd`, `test_staff.gd`, `test_ride.gd` | Every pair of holds, one-handed guns, throats. Brute: arm, back |
| `box`, `carry` | `test_box.gd`, `test_carriers.gd` | The mystery box. Zombies that wear what the player wants |
| `crowds` | `test_crowds.gd` | A crowd walks from the graves to a far player, and everybody arrives. `-- crowds narrow 1:2-9` measures narrow passages |
| `bulk` | `test_bulk.gd` | No body walks through another, and nobody is shut in |
| `ram`, `hurler`, `climber`, `wheel` | `test_bosses.gd` | One boss each |
| `rest`, `heap`, `fights`, `hunts`, `hunts2` | `test_heap.gd` | What crawls. What climbs out of the grave, against every gun. The heap finds the player on real floors |
| `rush`, `lies`, `ends`, `turns`, `bell` | `test_rush.gd` | Tides. Feints, and tides of one kind. The last zombie. One big event at a time. The bell, and who waits over the stairs |
| `starts`, `arrives` | `test_start.gd`, `test_arrival.gd` | The first floors for a new player. The helicopter |
| `pieces`, `past`, `dark` | `test_mason.gd` | Floors built bit by bit. Floors that come back. The fight on such a floor |
| `shaft`, `valves`, `job`, `skipped`, `headroom` | `test_derrick.gd` | BLOW THE RIG. No floor reaches the next floor |
| `bridge`, `bridge2`, `bridge3`, `crossing` | `test_bridge.gd` | The fallen skyscraper |
| `slab` to `slab7` | `test_slab.gd` | The next floor crushes the crowd. Mistakes. A bot |
| `clings`, `stands`, `balls` | `test_clings.gd` | No scenery floats (`-- together`). Walls break, and nothing, not even blood, hangs in the air. Mirror balls |
| `holes`, `doorways`, `upstairs`, `dashes`, `blaze`, `horde` | `test_holes.gd`, `test_blaze.gd`, `test_horde.gd` | Walls, doors and windows break. Fire spreads. Thousands on the wall |
| `flush` | `test_flush.gd` | No two faces lie in the same place, in any theme |
| `ring`, `down1`, `down2`, `down3`, `real`, `trouble`, `again` | `test_waydown.gd` | The boss's bell. A bot runs down from floors 5, 10 and 25. Ten real towers. What can come between. Known floors |
| `tower` | `test_tower.gd` | A phone plays against the player |
| `signs`, `threads`, `lost` | `test_signs.gd`, `test_threads.gd`, `test_lost.gd` | No text lies on anything, and blood on the eyes is no bar. Work on other threads. No enemy gets lost |
| `trials` to `trials3` | `test_trials.gd` | Every thing to try starts ([trials](trials.md)) |
| `report`, `settings` | `test_report.gd`, `test_settings.gd` | The report a friend saves. Settings and menu pages |
| `chaos`, `seams`, `snarl` | `test_chaos.gd` | A bot and the console do everything. `snarl`: ropes |
| `climb`, `fight`, `join`, `down`, `stalls` | `coop` | Two climb together. Three do everything at once. A friend joins. A friend goes down. A computer stalls |
| `kinds`, `wings`, `faces`, `chiefs` | `coop` | Special enemies, fliers, parasites and bosses, the same for both players |
| `shows`, `walls`, `bang` | `coop` | Whatever one player does, breaks or blows up, the friend sees |
| `storm`, `amid3`, `amid4` | `coop` | Three break everything. A friend joins amid lightning or the worm |
| `hoisted`, `plunge`, `plunge2`, `crushed` to `crushed5`, `tides`, `called`, `bridges` | `coop` | Crane, falling floor, slab, tides, bell and bridge, the same for all |
| `grip`, `reach`, `raised`, `lifts`, `rides`, `eaten`, `roped` | `coop` | A fist, the box, the staff, a friend in the air, on a brute, in the worm |
| `hangs`, `over`, `owed`, `fallen` | `coop` | A friend's hand at the edge. Pushed off by a friend. Enemies who come back for the right player. A friend one floor down |
| `brings`, `leftovers`, `heirs`, `haunted` | `coop` | One warhead, axe and wonder weapon for both. What crawls. A late friend alone with the heap. A player is the tower |
| `bells`, `late`, `amid`, `amid2`, `unfound` | `coop` | The way down together. A friend who comes in the middle of an event. The last enemy on a friend's machine |
| `flown`, `gathers`, `parts`, `deserted`, `picks`, `restless`, `latecomer` | `coop` | Helicopter. The lobby |
| `alone`, `hosts` | `coop` | Games through a slow line see the same. Strangers, too many players, another version, a host who leaves |
| `routers` | `routers.sh`, `routers.gd` | Two games meet through routers ([meeting](meeting.md)) |

## Files

| File | What the file does |
|---|---|
| `test/test_chaos.gd` | `-- chaos 7 5` plays seed 7 for five minutes, `-- pairs 0 4` puts everything in `holds.gd` in the middle of everything else. |
| `test/check_notes.mjs` | Every script has a note, notes and lines are short, every suite has a group. With file names or words of the user: which note to read. |
| `scripts/note_hint.mjs` | The hint for Claude Code after a command: which note belongs to the script. Started by `.claude/settings.json`, once in two hours for each note and helper. |
| `test/check_words.mjs` | Nouns only: fails on every pronoun in a comment, note, test message or text of the game, and on a commit without a word like `feat:` ([releases](releases.md)). Fix the text, never the check. |
| `test/unused.sh` | Nothing unneeded, no name twice in a `match`, no change that only hits a copy. |
