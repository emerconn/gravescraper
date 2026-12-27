# Working on Gravescraper

Browser FPS in Godot 4.8 (GDScript). Live at https://emerconn.com/gravescraper/. See README.md for what it is and how to run it.

**Before you change a file, read the note it belongs to.** This page only has what's always true. Everything else about a part of the game, why it is the way it is, and what the user has said about it, is in its note in `notes/` (list below, or ask `node test/check_notes.mjs game/edge.gd`). Claude Code is given the note when it opens the file with its Read tool, but not when it reads it with `cat` or `sed`. Codex has to open it.

**Write down what you learn in that note, not here**, in the same few plain words, and change what's no longer true. A new file needs its note's `paths` and a line in the note's table. `SUITES=notes ./test.sh` fails when a file belongs to no note, or when this page gets longer than 20 kB.

## Rules

- **No Godot editor.** Edit scripts and scenes as text, build with `./build.sh` (headless Godot in Docker), play in a browser.
- **Ship every thing as soon as it works.** The user playtests the live game while you work and sends feedback as they go. Treat each piece of feedback as one thing: fix it, test it, publish it, say in a line or two what to look for, and start on the next. Split big jobs into stages that each make the game better, and publish each stage. Never save several up for one release, and don't stop to ask about small choices.
- **Codex makes the sounds, Claude Code everything else**, both at the same time. Claude Code can't hear: when a feature borrows a sound or changes an action, comment on [the Codex sound log](https://github.com/emerconn/gravescraper/issues/40) with the file, action, temporary cue and how to trigger it. Report complaints there too. Leave the issue body, `sfx.gd`, `foley.gd`, `shapes.gd` and the sound tests to Codex. Codex touches the rest of the game only where it plays a sound.
- Work on sound in `.worktrees/sound-design` and keep that worktree and its recordings after publishing. Read [SOUND.md](SOUND.md) and [#40](https://github.com/emerconn/gravescraper/issues/40) first. Codex keeps all shipped and outstanding sound work in #40.
- **Codex: each step rereads the whole conversation**, and that's what uses up its limit. While a command runs, wait as long as the tool allows, never a second at a time, and read only the parts of files you need.
- **Work in your own worktree.** Several agents work here at once, so never edit the main checkout. Start each job from a fresh `origin/main`: Claude Code uses `EnterWorktree`. Codex, unless it was started with `--worktree`, runs `git fetch origin`, then `git worktree add .worktrees/<job> -b <job> origin/main`, and works in that folder.
- **Work lands on `main`.** No long-lived branches or PRs. Every push to `main` publishes the live game. Do all of this yourself without asking, and never leave the push to the user:
  1. Commit, `git fetch origin`, `git rebase origin/main`, `./build.sh`, `./test.sh`.
  2. `git push origin HEAD:main`, as a command of its own. If it's refused, another agent was faster: do step 1 again. Never force it. Two workflows start then, and there should never be more than those two (the user wants them clean and simple, with plain names): **Publish the game** checks the basics and puts it live within some two minutes (`gh run watch <id> --interval 10`), and **Run all tests** runs every suite in about six. **Never sit and wait for the tests:** start on the next thing, and look at that run when it's over. If either is red, fix it at once.
  3. When the job is over, leave the worktree, remove it and its branch, and run `git pull --ff-only` in the main checkout. Sessions start there and read these rules from it.
- **Keep web threads on** (`variant/thread_support=true`). The game is expected to get heavier. Fix hosting problems another way.
- **Stay on WebGL 2** (Compatibility renderer). Official Godot 4.8 has no WebGPU export; as of December 2026 only experimental forks do.
- **No backwards compatibility.** This is a brand new game. Break shared seeds, saves and old layouts freely, and never design around keeping them.
- Keep it small: everything is built in code, with no art, sound files or addons.
- Godot's version is set only in `Dockerfile`. The publish workflow caches Godot from that image and runs it without Docker (`GODOT=` in `build.sh`).
- Pin GitHub Actions to their latest release.
- **Say who you mean** (the user dislikes "they", "them", "those", "whoever"): the player, enemies, zombies, the brute, a friend. In replies to the user, issues, commit messages, notes, and every text in the game.
- This repo is public. Keep private details out of code, docs and commits.
- This is a personal project. Use only the tools set up in this repo and the user's personal accounts, never anything connected to work.
- Screenshots the user mentions are the newest `Screenshot*.png` in `~/Desktop`.
- **Never disturb the user's desktop.** They play and work on this computer while you test. When a page captures the mouse, Chrome moves and hides the real cursor for the whole Mac, even when headless. So every browser you start must be headless, silent (`--mute-audio`: a headless one plays the game's sound out loud, and the user heard it) and load `test/pretend_mouse.js` before the game, and must be gone when the test is over or cut off, as `test_web.mjs`, `film.mjs` and `load.mjs` do. Never open windows, take the focus or play sound out loud.
- One bug report usually means a whole class of bug: check every gun, every zombie, every surface.
- Effects should be intense, dramatic and varied: big gore, big explosions. Subtle reads as missing.
- **You only ever see the player's arms and hands, never where an arm ends.** The shoulders hang just behind the eyes, whichever way you look (`socket` in `limbs.gd`).
- **The player's hands have no fingers.** Plain blocks for gloves, on every gun, wall, railing and parasite, and no thumbs either. The user has said this twice, so never try it again.
- Waiting for the user's verdict as of 2026-12-26: everything in [#38](https://github.com/emerconn/gravescraper/issues/38), built in one night while the user slept, and all its numbers are guesses (its table says how to get to each thing). Also the sound overhaul, the difficulty, the 27 attachments with their prices, the new display with the grave as its menu, the floors indoors and on rigs, the goals, the consumables, and all four bosses. Delete what gets settled.

## Build and test

- `./build.sh`, then `./test.sh`. The web test uses whatever is in `build/`, so a stale build gives stale results.
- One suite: `SUITES=rules ./test.sh`, or on the shared folder, slower, `docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- rules`
- Codex's sandbox blocks Docker, Chrome, the network, local ports and `.git`. `.codex/rules/` lets the build, test, film, sound, `wrangler dev` and git commands named here out of it without asking, but only when run plainly, with the worktree as the working directory: redirects, variables and wildcards make it ask.
- Tests and `film.mjs` pick their own ports, so several worktrees can run them at once. Give `wrangler dev` a `--port` if 8000 is taken. Measure frame rates only while no other agent is testing. **Never load this computer while the user plays on it:** pictures are drawn on the graphics chip (`SOFT=1` for a quick look, never swiftshader), and `test.sh` runs five games at once at most (`GAMES`), for all agents together. The co-op suites run in real time, so `test.sh` lets them go before the rest (`--cpu-shares`); without that they fail on a busy machine. `build.sh` and `test.sh` work on a copy of the project inside the container, because reading it through the folder shared with the Mac takes three to five times as long; do the same when you start one yourself. Never edit files while a suite runs: it reads them again when it retries.
- **Up to six suites run here, more on GitHub.** `SUITES="guns aims fits" ./test.sh 2>&1 | grep -E "^FAIL|ONCE|TOOK|ERROR|PASSED"` takes 10 to 60 seconds, for all of them together. GitHub takes two to six minutes: `git push origin HEAD:refs/heads/try/<something new>` starts the same **Run all tests** for that commit. The full run takes 16 of our 20 machines, so **commit the names of the suites you need to `.github/suites` on that branch**, and it takes one for every five. The groups are in `test/groups.mjs`, and a new suite has to be in one of them (`notes` checks that). `RESULT` lines in `gh run view <id> --log` say which suite failed, and what it said stands behind `SAID`. Then delete the branch: `git push origin --delete try/<it>`. Run `web` here.
- Each suite ends with a check that nothing is left behind in memory. A node that was made and never added to the scene stays there for good: take what you need from it and `free` it. Engine lines about leaks at the end mean a test quit without freeing its game.
- Zombies are random, so `test.sh` runs a suite again when it fails, and only a second failure counts. It says which test failed `ONCE`: make that one less strict when you see it, or fix what it found.
- After changing effects or anything that happens in a fight, compare the frame rate before and after with `test/film.mjs`. At `SIZE=1728x1080x2` a crowded fight should stay well over 250 FPS uncapped, with next to no frame over 8.3 ms.
- A steady 30 FPS for a player is their computer saving power (Chrome's Energy Saver, macOS Low Power Mode), not the game.
- Zombies are random even though the floors are seeded, so one bot pass proves little. After changing combat or movement, run the bot several times.
- What each suite does is in [notes/tests.md](notes/tests.md).

## The notes

`game/` and `.gd` are left out.

| Note | What it's about | Files |
|---|---|---|
| [floors](notes/floors.md) | Floors: how they are planned, built, remembered and won | `arena` `floors` `mason` `memory` `vigil` `dressing` `shell` `rig` `vents` `goals` |
| [surfaces](notes/surfaces.md) | What everything solid looks like: the one shader for the world, and what floors and walls are laid out of | `paint` `laid` |
| [crane](notes/crane.md) | The floor that leans, and the one that hangs from a crane | `lean` `crane` `mast` `crane_look` |
| [outside](notes/outside.md) | Everything outside: the city, lightning, the KABOOM and the street. And how all colours come out | `city` `bolt` `kaboom` `street` `film` |
| [edge](notes/edge.md) | The edge of the tower: hanging, leaning out, pushing them over, and those who climb back up | `edge` `tread` `wrist` `ledge` `brink` `peer` `debt` `strewn` |
| [falling](notes/falling.md) | Dying, falling, and flying through the air | `last` `hauler` `facade` `fall` `flight` |
| [zombies](notes/zombies.md) | Zombies: their bodies, how they move, how they die, and what throws them | `enemy` `bodies` `faces` `tint` `gore` `gush` `getup` `sidestep` `headlong` `bulk` `brute` `shock` |
| [kinds](notes/kinds.md) | Parasites, crows, the bloated, gargoyles, spitters, summoners and necromancers | `leech` `stab` `maw` `crow` `flock` `floater` `downpour` `gargoyle` `rites` `revival` `feud` `orb` |
| [heap](notes/heap.md) | What you shoot off crawls to a grave, and what climbs out of it | `rest` `heap` |
| [carriers](notes/carriers.md) | Those who wear what you want: the warhead, the belts, the axe, and what sticks in a boss | `carrier` `gear` `warhead` `belts` `axe` `prize` |
| [bosses](notes/bosses.md) | The four bosses | `boss` `ram` `hurler` `climber` `wheel` `giants` `scars` `wreck` |
| [waydown](notes/waydown.md) | The way down: a dead boss's bell, and the tower coming down after you | `toll` `collapse` `havoc` `ruins` `wayout` |
| [fights](notes/fights.md) | The shape of a fight: tides, the bell, the last one, those upstairs, and how hard it is | `rush` `stage` `bell` `above` `danger` `astray` |
| [player](notes/player.md) | You: how you move, your body, your arms | `player` `limbs` |
| [guns](notes/guns.md) | Guns, aiming, arrows and attachments | `guns` `armory` `forge` `fire` `grime` `brass` `lens` `fits` `smith` `ice` `arrow` `chain` `stake` `lob` `press` |
| [left-hand](notes/left-hand.md) | Your left hand: F, who has hold of you, one-handed guns, throats, arms, the necromancer's staff, and the mystery box | `holds` `grabs` `onehand` `throat` `club` `graft` `staff` `reach` `dark` `hole` |
| [shops](notes/shops.md) | Money, shops, upgrades, and what you carry in your pockets (drones, the Apache, the iron coffin) | `shop` `perks` `soda` `offer` `kit` `quad` `dart` `pit` `judge` `gunship` `flare` `mech` `mech_look` `vise` `pane` |
| [together](notes/together.md) | Playing together | `coop` `net` `mate` `web/worker.js` `test/test_coop.gd` `test/duo.mjs` |
| [tower](notes/tower.md) | Somebody with a phone is the tower | `haunt` `stone_hand` `phone` `qr` `web/tower.html` `web/tower.js` `test/test_tower.gd` `test/tower.mjs` |
| [display](notes/display.md) | What you see that is not the world: the display, tags, the menu in your grave, letters | `hud` `signs` `eyes` `chest` `grave` `letters` `console` |
| [speed](notes/speed.md) | Frame rate, loading and threads. Read this before you add an effect, a shader, or anything there are many of | `quality` `bits` `export_presets.cfg` `project.godot` `test/film.mjs` `test/load.mjs` `test/gl_watch.js` `test/spikes*.gd` |
| [hosting](notes/hosting.md) | Hosting, and the game in a browser | `web/**` `.github/workflows/publish.yml` `test/test_web.mjs` `test/film.mjs` |
| [tests](notes/tests.md) | The tests: what each suite does, and how to run many | `test/**` `test.sh` `.github/workflows/test.yml` |
| [SOUND.md](SOUND.md) | All sound (Codex) | `sfx` `foley` `shapes` |

## What matters everywhere

- **Floor loop:** `start_wave` → zombies die → `floor_cleared` brings `next` down and grows the stairs → `reached_next` → `enter_next` starts the next wave while `seal_hole` raises the steps into the hole and then clears the old floor away. `next` is only set while climbing.
- **One stuck zombie blocks the next floor forever.** That is why a zombie that hasn't seen the player for `LOST` seconds comes back out of a grave, and why `astray.gd` fetches the last two from wherever they are. Keep both.
- **Who counts** (`alive`): add one when you put somebody into `arena.game`, and never take one off yourself. Dying does it (`enemy_died`), and so does leaving `game` in any other way (`uncount`): fallen to the street, freed, gone with a floor. If the count is wrong all the same, `recount` puts it right after `NOBODY` seconds, so no floor waits for somebody who isn't there. Nobody is raised on his way down to the street (`can_rise`).
- **Seeds:** in `floors.gd` use only the passed-in `rng`, never `randf()`, `pick_random()` or `shuffle()`.
- **Collision layers:** whatever flies meets `AIR`: walls, walkways (`GRATE`) and their railings as high as they look (`RAILS`). Ask `gets_through` before it sets off, `rig.covers` whether there's steel over a place, and `rig.way_up` for the way out from under it. `FENCE` is an invisible wall that keeps whoever walks on the tower but lets bullets through. A blow, a jump or a dodge takes you past it (`edge.gd`), and nothing thrown feels it.
- **The view movement slider** in the menu scales everything that moves the view by itself (`hud.movement`): anything new that does must be multiplied by it too. Never the gun, and never what a shot follows.
- **You move 60 times a second, and screens are faster.** `_process` shows your head and gun on their way from one step to the next (`shown`). Set where they go in `_physics_process`, and never read `gun.transform` there as if it were final.
- **Pace** is deliberate, not run and gun: tense, a little more like real life, never hyperrealistic (the user, 2026-12-24). You walk at 5 m/s, slower aside and backwards, walkers shuffle at under 2, runners nearly keep up, acid is slow enough to dodge, and reloading, aiming and swapping cost time. Keep the ratios when changing one of them.
- **Sound** is generated in code on worker threads, and no recordings ship. Everything else about it is in [SOUND.md](SOUND.md). `play` lets the looping sounds (`beam`, `gears`, `firefront`) go round once. Whatever should go on longer uses `play_on`, keeps what it returns and `hush`es it, or it would never stop.
  - `game/sfx.gd` makes every sound on other threads: rebuilt from `shapes.gd`, or layered by hand. Volumes, effects and how many can play at once.
  - `game/shapes.gd` has the measured shapes of real recordings. Written by `test/match_sounds.mjs`; never edit it.

## Traps

- **A script error that the debug engine only prints can crash the web build**, which freezes with no message. The usual one is using something already freed. To see the error, run the same code in the debug engine: `docker run --rm -v "$PWD":/game godot-arm --max-fps 120`.
- **Calling a function on something that has been freed** kills even the debug engine, with `Index p_index = 1 is out of bounds` and a line number after an `await`. Ask `is_instance_valid` first, in tests too.
- **`_exit_tree` also runs when the whole game goes**, or a floor is taken apart (`mason.gd`), and then others, `get_tree()` and even your own parts may be gone before you: stop your sounds there and touch nothing else without asking `is_instance_valid` and `is_inside_tree`.
- **What you keep to look at later may be freed by then**: `is` and a typed loop, `map` or lambda (`e: Enemy`) already break on it, so take it as a `Variant` and ask `is_instance_valid` first. That goes twice for whatever is drawn every frame, which comes before the next step has tidied up.
- **`later` runs things a step or more late**, so in between, the game is in a state it never used to be in. Everyone dead but the floor not yet cleared once started the next wave on the old floor. Check what else looks at what you put off.
- **Body parts** can come off at any time: in the air, half out of a grave, or on a boss. Anything that touches `pieces`, `parts` or `limbs` has to cope with missing ones. A zombie must die, fall or crawl when it loses what it stands on or lives by.
- **Two threads must never run the same line for the first time at once**, or Godot calls a null function and the web build freezes for good: give work to `Gore.later`, and where several threads really have to do the same (`TOGETHER`, the sounds), give everything a type before an operator meets it and never divide whole numbers (`/`, `%`).
- **Quitting while other threads work** hangs the engine. The tests wait for the sounds first. To check that scripts parse, use `--check-only --script game/arena.gd`, never `--quit-after`.
