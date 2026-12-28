# Working on Gravescraper

First-person shooter in Godot 4.8 (GDScript), a native app for Mac first, Windows and Linux too, later on Steam. README.md says what the game is and how to run the game.

**Before you change a file, read the file's note.** This page only has what's always true. Everything else about a part of the game, the reasons, and what the user has said, is in the notes in `notes/` (list below, or ask `node test/check_notes.mjs game/edge.gd`). Claude Code is given the note when Claude Code opens a file with the Read tool, but not with `cat` or `sed`. Codex has to open the note.

**Write down what you learn in the note, not here**, in the same few plain words, and change what's no longer true. A new file needs a line in the `paths` and in the table of a note. `SUITES=notes ./test.sh` fails when a file belongs to no note, when this page gets longer than 20 kB, and when a comment, a note or a text has a pronoun.

## NOUNS ONLY

**The user can't tell who or what a pronoun means, has said so three times, and was furious the third time (2026-12-26). Never write `it`, `its`, `they`, `them`, `their`, `he`, `him`, `his`, `she`, `her`, `those`, `whoever`, `somebody` or `one of them`. Write the noun, again and again: the player, the enemy, the zombie, the brute, the boss, a friend, the gun, the floor.** The rule holds for replies to the user, code comments, notes, test messages, commit messages, issues, prompts for other agents, and every text in the game. Read every reply once more before you send the reply, and replace each pronoun. In comments, write "the player" instead of "you". `it hits them when they're down` is bad, `the brute hits enemies that lie on the floor` is good. `node test/check_words.mjs <files>` finds pronouns in comments, notes and texts, and the suite `notes` fails on each pronoun: fix the text, never the check.

## Rules

- **No Godot editor.** Edit scripts and scenes as text, build with `./build.sh` (headless Godot in Docker). The user plays `build/Gravescraper.app` of the main checkout.
- **Ship every change as soon as the change works.** The user playtests while you work and sends feedback all the time. Treat each piece of feedback as one job: fix, test, land, say in a line or two what to look for, and start on the next. Split big jobs into stages that each make the game better, and land each stage. Never save several changes up, and don't stop to ask about small choices.
- **Codex makes the sounds, Claude Code everything else**, both at the same time. Claude Code can't hear: when a feature borrows a sound or changes an action, comment on [the Codex sound log](https://github.com/emerconn/gravescraper/issues/40) with the file, action, temporary cue and how to trigger the sound. Report complaints there too. Leave the issue body, `sfx.gd`, `foley.gd`, `shapes.gd` and the sound tests to Codex. Codex touches the rest of the game only where a sound is played.
- Work on sound in `.worktrees/sound-design` and keep that worktree and the recordings after publishing. Read [SOUND.md](SOUND.md) and [#40](https://github.com/emerconn/gravescraper/issues/40) first. Codex keeps all shipped and outstanding sound work in #40.
- **Codex: each step rereads the whole conversation**, and rereading uses up the limit. While a command runs, wait as long as the tool allows, never a second at a time, and read only the parts of files you need.
- **Work in your own worktree.** Several agents work here at once, so never edit the main checkout. Start each job from a fresh `origin/main`: Claude Code uses `EnterWorktree`. Codex, unless started with `--worktree`, runs `git fetch origin`, then `git worktree add .worktrees/<job> -b <job> origin/main`, and works in that folder.
- **Work lands on `main`.** No long-lived branches or PRs. Do all of this yourself without asking, and never leave the push to the user:
  1. Commit, `git fetch origin`, `git rebase origin/main`, `./build.sh`, `./test.sh`.
  2. `git push origin HEAD:main`, as a separate command. If GitHub refuses, another agent was faster: do step 1 again. Never force a push. Two workflows start then, and never more than two (the user wants the workflows clean and simple, with plain names): **Build the game** builds the apps for Mac, Windows and Linux, keeps the apps as artifacts and starts the Windows app, and **Run all tests** runs every suite in about six minutes. **Never sit and wait for either:** start on the next job, and look at the run when the run is over. If either workflow is red, fix the cause at once.
  3. When the job is over, leave the worktree, remove the worktree and the branch, and run `git pull --ff-only` and `./build.sh` in the main checkout, so that the newest app is there. `build.sh` refuses while the game is running: build later then, and never close the user's game.
- **Native only** (the user, 2026-12-27): the Forward+ renderer, no browser version, no second, simpler renderer, no old computers. The best looking and most fun game, with as little code as possible. Use what Forward+ already has before writing something new.
- **No backwards compatibility.** This is a brand new game. Break shared seeds, saves and old layouts freely, and never design around keeping old saves.
- Keep the game small: everything is built in code, with no art, sound files or addons.
- Godot's version is set only in `Dockerfile`. The workflows cache Godot from that image and run Godot without Docker (`GODOT=` in `build.sh`).
- Pin GitHub Actions to the latest release.
- This repo is public. Keep private details out of code, docs and commits.
- This is a personal project. Use only the tools set up in this repo and the user's personal accounts, never anything connected to work.
- Screenshots the user mentions are the newest `Screenshot*.png` in `~/Desktop`.
- **Never disturb the user's desktop.** The user plays and works on this computer while you test, and an app that starts pulls the user out of the full-screen terminal. So never open the app or a window unless the user has said so: `film.mjs` opens the app, but while the file `no-windows` is in the shared `.git` folder, the processor draws the pictures in Docker, without a window and without frame rates. The app only starts from inside `~/neldevsrc`. Always run the app silent (`--audio-driver Dummy`), never take the real mouse or the clipboard, and close every app you started. The suites run in Docker without a window.
- One bug report usually means a whole class of bug: check every gun, every zombie, every surface.
- Effects should be intense, dramatic and varied: big gore, big explosions. Subtle reads as missing.
- **You only ever see the player's arms and hands, never where an arm ends.** The shoulders hang just behind the eyes, whichever way you look (`socket` in `limbs.gd`).
- **The player's hands have no fingers.** Plain blocks for gloves, on every gun, wall, railing and parasite, and no thumbs either. The user has said so twice, so never try fingers again.
- Waiting for the user's verdict as of 2026-12-26: everything in [#38](https://github.com/emerconn/gravescraper/issues/38), built in one night while the user slept, and all numbers there are guesses (the table there says how to get to each feature). Also the sound overhaul, the difficulty, the 27 attachments with prices, the new display with the grave as the menu, the floors indoors and on rigs, the goals, the consumables, and all four bosses. Delete what gets settled.

## Build and test

- `./test.sh` runs all suites, headless in Docker.
- One suite: `SUITES=rules ./test.sh`, or on the shared folder, slower, `docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- rules`
- Codex's sandbox blocks Docker, the network and `.git`. `.codex/rules/` lets the build, test, film, sound and git commands named here out of the sandbox without asking, but only when run plainly, with the worktree as the working directory: redirects, variables and wildcards make the sandbox ask.
- Several worktrees can build, test and film at once. Only one agent measures frame rates at a time: `film.mjs` keeps a lock in the shared `.git` folder. **Never load this computer while the user plays here:** `test.sh` runs five games at once at most (`GAMES`), for all agents together. The co-op suites run in real time, so `test.sh` lets the co-op suites go before the rest (`--cpu-shares`); without that the co-op suites fail on a busy machine. `build.sh` and `test.sh` work on a copy of the project inside the container, because reading the project through the folder shared with the Mac takes three to five times as long; do the same when you start a container yourself. Never edit files while a suite runs: a retry reads the files again.
- **Up to six suites run here, more on GitHub.** `SUITES="guns aims fits" ./test.sh 2>&1 | grep -E "^FAIL|ONCE|TOOK|ERROR|PASSED"` takes 10 to 60 seconds for all suites together. GitHub takes two to six minutes: `git push origin HEAD:refs/heads/try/<something new>` starts the same **Run all tests** for that commit. A full run takes 16 of our 20 machines (on `main` ten, and the build two), so **commit the names of the suites you need to `.github/suites` on that branch**, and the run takes one machine for every five suites. The groups are in `test/groups.mjs`, and a new suite has to be in a group (`notes` checks that). `RESULT` lines in `gh run view <id> --log` say which suite failed, and the output of that suite stands behind `SAID`. Then delete the branch: `git push origin --delete try/<name>`.
- Each suite ends with a check that nothing is left behind in memory. A node that was made and never added to the scene stays in memory for good: take what you need from the node and `free` the node. Engine lines about leaks at the end mean a test quit without freeing the game.
- Zombies are random, so `test.sh` runs a suite again after a failure, and only a second failure counts. `test.sh` says which test failed `ONCE`: make that test less strict when you see the line, or fix what the test found.
- After changing effects or anything that happens in a fight, compare the frame rate before and after with `test/film.mjs`. At `SIZE=1728x1080x2` a crowded fight should stay well over 250 FPS uncapped, with next to no frame over 8.3 ms.
- Zombies are random even though the floors are seeded, so one bot pass proves little. After changing combat or movement, run the bot several times.
- What each suite does is in [notes/tests.md](notes/tests.md).

## The notes

`game/` and `.gd` are left out.

| Note | What the note is about | Files |
|---|---|---|
| [floors](notes/floors.md) | Floors: how a floor is planned, built, remembered and won | `arena` `floors` `mason` `memory` `vigil` `dressing` `shell` `rig` `vents` `goals` `flutter` `holes` `burrow` `blaze` |
| [surfaces](notes/surfaces.md) | What everything solid looks like: the one shader for the world, and what floors and walls are laid out of | `paint` `laid` `pools` `clots` `bleeds` |
| [light](notes/light.md) | Light: lamps, windows, neon, shadows, bounce and fog. Read this before you add a light | `mist` `bounce` `mirror` `light.gdshaderinc` `around.gdshaderinc` |
| [crane](notes/crane.md) | The floor that leans, and the one that hangs from a crane | `lean` `crane` `mast` `crane_look` |
| [outside](notes/outside.md) | Everything outside: the city, lightning, the KABOOM and the street. And how all colours come out | `city` `clouds` `bolt` `kaboom` `burnt` `street` `topple` `film` |
| [edge](notes/edge.md) | The edge of the tower: hanging, leaning out, pushing enemies over, and enemies who climb back up | `edge` `tread` `wrist` `ledge` `brink` `peer` `debt` `strewn` `hook` |
| [falling](notes/falling.md) | Dying, falling, and flying through the air | `last` `hauler` `facade` `fall` `flight` |
| [zombies](notes/zombies.md) | Zombies: bodies, how zombies move and die, and what throws zombies | `enemy` `bodies` `faces` `tint` `gore` `gush` `innards` `getup` `sidestep` `headlong` `bulk` `brute` `shock` |
| [kinds](notes/kinds.md) | Parasites, crows, the bloated, gargoyles, spitters, summoners and necromancers | `leech` `stab` `maw` `crow` `flock` `floater` `downpour` `gargoyle` `rites` `revival` `feud` `orb` |
| [heap](notes/heap.md) | Limbs you shoot off crawl to a grave, and the heap climbs out of the grave | `rest` `heap` |
| [carriers](notes/carriers.md) | Enemies who wear what you want: the warhead, the belts, the axe, and the weapon stuck in a boss | `carrier` `gear` `warhead` `belts` `axe` `prize` |
| [bosses](notes/bosses.md) | The four bosses | `boss` `ram` `hurler` `climber` `wheel` `giants` `scars` `wreck` `redrain` |
| [waydown](notes/waydown.md) | The way down: a dead boss's bell, and the tower coming down after you | `toll` `collapse` `havoc` `ruins` `wayout` |
| [fights](notes/fights.md) | The shape of a fight: tides, the bell, the last enemy, the enemies upstairs, and how hard a fight is | `rush` `stage` `bell` `above` `danger` `astray` `horde` |
| [player](notes/player.md) | You: how you move, your body, your arms | `player` `limbs` |
| [guns](notes/guns.md) | Guns, aiming, arrows and attachments | `guns` `armory` `forge` `fire` `grime` `brass` `lens` `fits` `sets` `extras` `bench` `smith` `ice` `arrow` `chain` `stake` `lob` `press` |
| [left-hand](notes/left-hand.md) | Your left hand: F, who has hold of you, one-handed guns, throats, arms, the necromancer's staff, and the mystery box | `holds` `grabs` `onehand` `throat` `club` `graft` `staff` `reach` `dark` `hole` |
| [shops](notes/shops.md) | Money, shops, upgrades, and what you carry in your pockets (drones, the Apache, the iron coffin) | `shop` `perks` `soda` `target` `offer` `kit` `quad` `dart` `pit` `judge` `gunship` `flare` `mech` `mech_look` `vise` `pane` |
| [together](notes/together.md) | Playing together | `coop` `net` `mate` `server/worker.js` `test/test_coop.gd` |
| [tower](notes/tower.md) | A friend with a phone is the tower | `haunt` `stone_hand` `phone` `qr` `server/tower.html` `server/tower.js` `test/test_tower.gd` |
| [display](notes/display.md) | What you see that is not the world: the display, tags, the menu in your grave, letters | `hud` `signs` `eyes` `sight` `chest` `grave` `letters` `console` `album` |
| [speed](notes/speed.md) | Frame rate, loading and threads. Read this before you add an effect, a shader, or anything there are many of | `bits` `export_presets.cfg` `project.godot` `test/film.mjs` `test/spikes*.gd` |
| [hosting](notes/hosting.md) | The apps, the workflow that builds the apps, and the server where friends meet | `server/**` `build.sh` `Dockerfile` `.github/workflows/build.yml` |
| [tests](notes/tests.md) | The tests: what each suite does, and how to run many | `test/**` `test.sh` `.github/workflows/test.yml` |
| [SOUND.md](SOUND.md) | All sound (Codex) | `sfx` `foley` `shapes` |

## What matters everywhere

- **Floor loop:** `start_wave` → zombies die → `floor_cleared` brings `next` down and grows the stairs → `reached_next` → `enter_next` starts the next wave while `seal_hole` raises the steps into the hole and then clears the old floor away. `next` is only set while climbing.
- **One stuck zombie blocks the next floor forever.** That is why a zombie that hasn't seen the player for `LOST` seconds comes back out of a grave, and why `astray.gd` fetches the last two zombies from anywhere. Keep both.
- **Who counts** (`alive`): add one when you put an enemy into `arena.game`, and never take one off yourself. Dying does (`enemy_died`), and so does leaving `game` in any other way (`uncount`): fallen to the street, freed, gone with a floor. If the count is wrong all the same, `recount` corrects the count after `NOBODY` seconds, so no floor waits for an enemy who isn't there. No zombie is raised on the way down to the street (`can_rise`).
- **Seeds:** in `floors.gd` use only the passed-in `rng`, never `randf()`, `pick_random()` or `shuffle()`.
- **Collision layers:** everything that flies meets `AIR`: walls, walkways (`GRATE`) and railings as high as the railings look (`RAILS`). Ask `gets_through` before a flight begins, `rig.covers` whether there's steel over a place, and `rig.way_up` for the way out from under the steel. `FENCE` is an invisible wall that keeps everybody who walks on the tower but lets bullets through. A blow, a jump or a dodge takes the player past the fence (`edge.gd`), and nothing thrown feels the fence.
- **The view movement slider** in the menu scales everything that moves the view without the player's doing (`hud.movement`): multiply every new view movement by the slider too. Never the gun, and never what a shot follows.
- **The player moves 60 times a second, and screens are faster.** `_process` shows the player's head and gun on the way from one step to the next (`shown`). Set where head and gun go in `_physics_process`, and never read `gun.transform` there as if the value were final.
- **Pace** is deliberate, not run and gun: tense, a little more like real life, never hyperrealistic (the user, 2026-12-24). The player walks at 5 m/s, slower aside and backwards, walkers shuffle at under 2, runners nearly keep up, acid is slow enough to dodge, and reloading, aiming and swapping cost time. Keep the ratios when changing a speed.
- **Sound** is generated in code on worker threads, and no recordings ship. Everything else about sound is in [SOUND.md](SOUND.md). `play` lets the looping sounds (`beam`, `gears`, `firefront`) go round once. A sound that should go on longer uses `play_on`: keep the returned player and `hush` that player, or the sound never stops.
  - `game/sfx.gd` makes every sound on other threads: rebuilt from `shapes.gd`, or layered by hand. Volumes, effects and how many can play at once.
  - `game/shapes.gd` has the measured shapes of real recordings. Written by `test/match_sounds.mjs`; never edit this file.

## Traps

- **A script error that the debug engine only prints can crash the app**, with no message. The usual one is using something already freed. To see the error, run the same code in the debug engine: `docker run --rm -v "$PWD":/game godot-arm --max-fps 120`.
- **Calling a function on something that has been freed** kills even the debug engine, with `Index p_index = 1 is out of bounds` and a line number after an `await`. Ask `is_instance_valid` first, in tests too.
- **`_exit_tree` also runs when the whole game goes**, or a floor is taken apart (`mason.gd`), and then others, `get_tree()` and even your own parts may be gone before you: stop your sounds there and touch nothing else without asking `is_instance_valid` and `is_inside_tree`.
- **What you keep to look at later may be freed by then**: `is` and a typed loop, `map` or lambda (`e: Enemy`) already break on a freed object, so take a `Variant` and ask `is_instance_valid` first. Twice so for everything drawn every frame, because drawing comes before the next step has tidied up.
- **`later` runs calls a step or more late**, so in between, the game is in a state that never existed before. Everyone dead but the floor not yet cleared once started the next wave on the old floor. Check what else looks at the work you put off.
- **Body parts** can come off at any time: in the air, half out of a grave, or on a boss. Code that touches `pieces`, `parts` or `limbs` has to cope with missing parts. A zombie must die, fall or crawl when the zombie loses the parts to stand on or live by.
- **Two threads must never run the same line for the first time at once**, or Godot calls a null function and the game freezes for good: give work to `Gore.later`, and where several threads really have to do the same work (`TOGETHER`, the sounds), give every value a type before an operator meets the value and never divide whole numbers (`/`, `%`).
- **Quitting while other threads work** hangs the engine. The tests wait for the sounds first. To check that scripts parse, use `--check-only --script game/arena.gd`, never `--quit-after`.
