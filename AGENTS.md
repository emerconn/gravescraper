# Working on Gravescraper

First-person shooter in Godot 4.8 (GDScript), a native app for Mac first, Windows and Linux too, later on Steam. [README.md](README.md) says what the game is, the keys and the rules of the game.

## In every job

1. **Read the note before you change a script.** `node test/check_notes.mjs game/edge.gd "tower sign"` names the notes, and for words of the user also the script. The notes say how a part works, why, what the user said, and what broke before. Claude Code gets a note without asking only when the Read tool opens the script: after `sed`, `grep` or `cat` a hint names the note (`scripts/note_hint.mjs`), and the note still has to be opened. Codex always has to open the note.
2. **Write nouns, never pronouns** (next section).
3. **Work in your own worktree, and land on `main` as soon as the change works** (below).
4. **Write down what you learned in the note**, not here: one fact, one line, in plain words, and change what's no longer true. A new script needs a line in the `paths` and in the table of a note, and in the list at the end of this page. `SUITES=notes scripts/test.sh` checks notes, sizes and pronouns in a second.

## NOUNS ONLY

**The user can't tell who or what a pronoun means, has said so three times, and was furious the third time (2026-12-26). Never write `it`, `its`, `they`, `them`, `their`, `he`, `him`, `his`, `she`, `her`, `those`, `whoever`, `somebody` or `one of them`. Write the noun, again and again: the player, the enemy, the zombie, the brute, the boss, a friend, the gun, the floor.** The rule holds for replies to the user, comments, notes, tests, commits, issues, prompts for other agents, and every text in the game. Read every reply once more before you send the reply, and replace each pronoun. In comments, write "the player" instead of "you". `it hits them when they're down` is bad, `the brute hits enemies that lie on the floor` is good. `node test/check_words.mjs <files>` finds pronouns, also in names. Fix the text, never the check.

## The game the user wants

- **Native only** (the user, 2026-12-27): the Forward+ renderer, no browser version, no server, no second, simpler renderer, no old computers. The best looking and most fun game, with as little code as possible. Use what Forward+ already has before writing something new.
- **Everything is built in code:** no art, sound files or addons.
- **Fast iteration comes first, never old versions** (the user, 2026-12-30: "fast fast fast iteration is main priority, not holding onto past things"). Break seeds, saves, settings, layouts and messages freely. Write no import, no workaround and no test for older versions, and delete such code on sight. The rule only ends when the game is for sale, and only the user says so.
- **Effects are intense, dramatic and varied:** big gore, big explosions. Subtle reads as missing.
- **Pace is deliberate, not run and gun:** tense, a little like real life, never hyperrealistic. The player walks at 5 m/s, walkers shuffle at under 2, runners nearly keep up, acid is slow enough to dodge, and reloading, aiming and swapping cost time. Keep the ratios when changing a speed.
- **The player's hands have no fingers and no thumbs:** plain blocks for gloves, everywhere. The user has said so twice, so never try fingers again.
- **You only ever see the player's arms and hands, never where an arm ends.** The shoulders hang just behind the eyes, whichever way the player looks (`socket` in `limbs.gd`).
- **One bug report usually means a whole class of bug:** check every gun, every zombie, every surface.

## How the work goes

- **Ship every change as soon as the change works.** The user playtests while you work. Each piece of feedback is one job: fix, test, land, say in a line or two what to look for, and start on the next. Split big jobs into stages that each make the game better, and don't stop to ask about small choices.
- **Your own worktree, from a fresh `origin/main`.** Several agents work here at once, so never edit the main checkout. Claude Code uses `EnterWorktree`. Codex, unless started with `--worktree`, runs `git fetch origin`, then `git worktree add .worktrees/<job> -b <job> origin/main`.
- **Every commit begins with a word:** `feat:` (players notice something new), `fix:` (something works again), or `chore:`, `docs:`, `test:`, `ci:`, `refactor:` (players notice nothing), then the plain sentence. The word decides the next version number, and players read the `feat:` and `fix:` lines ([releases](notes/releases.md)).
- **Land on `main` yourself, without asking.** No long-lived branches, and no PRs except the one for the release, which is only the user's to make ready and to merge.
  1. Commit, `git fetch origin`, `git rebase origin/main`, `scripts/build.sh`, and the suites that fit the change.
  2. While the release pull request is ready (`gh pr list --head release-please--branches--main --json isDraft` says `false`), wait: a push makes the pull request a draft again. Only a push that mends a red check may go.
  3. `git push origin HEAD:main`, as a separate command. If GitHub refuses, another agent was faster: begin again at 1. Never force a push.
  4. **Never sit and wait for the runs** (about five minutes): look later, and mend at once what is red.
  5. When the job is over, leave and remove the worktree and the branch, then `git pull --ff-only` and `scripts/build.sh` in the main checkout: the user plays `build/Gravescraper.app` from there. `build.sh` refuses while the game is running: build later, and never close the user's game.
- **Close an issue as soon as the work is done.**
- **Codex makes the sounds, Claude Code everything else.** Claude Code can't hear: when a feature borrows a sound or changes an action, comment on [the Codex sound log](https://github.com/emerconn/gravescraper/issues/40) with the file, the action, the temporary cue and how to trigger the sound. Complaints go there too. Leave the issue body, `sfx.gd`, `foley.gd`, `shapes.gd` and the sound tests to Codex. Codex touches the rest of the game only where a sound is played.
- **For Codex:** read [SOUND.md](SOUND.md) and #40 first, work in `.worktrees/sound-design`, and keep that worktree and the recordings. Each step rereads the whole conversation and uses up the limit: wait as long as the tool allows, and read only the parts you need. `.codex/rules/` lets the commands named here out of the sandbox, but only when run plainly in the worktree, without redirects, variables and wildcards.

## The user's computer, and what is public

- **Never disturb the desktop.** The user plays and works here while you test, and an app that starts pulls the user out of the full-screen terminal. Never open the app or a window unless the user has said so (for store pictures the user has: `WINDOW=1`). The file `no-windows` in the shared `.git` folder keeps `film.mjs` in Docker. Always run the app silent (`--audio-driver Dummy`), never take the real mouse or the clipboard, close every app you started, and never load the computer while the user plays.
- **The app only starts from inside `~/neldevsrc`.**
- **Screenshots** the user mentions are the newest `Screenshot*.png` in `~/Desktop`.
- **This repo is public:** no private details in code, docs, commits or issues.
- **A personal project:** use only the tools set up in this repo and the user's personal accounts, never anything connected to work.
- **No Godot editor.** Edit scripts and scenes as text.
- Godot's version is set only in `Dockerfile`. Pin GitHub Actions to the latest release.

## Build and test

| What | Command |
|---|---|
| Build the Mac app, 8 seconds | `scripts/build.sh` |
| Does every script parse? | `docker run --rm -v "$PWD":/game godot-arm --check-only --script game/arena.gd`, never `--quit-after` |
| Up to six suites, 10 to 60 seconds | `SUITES="guns aims fits" scripts/test.sh 2>&1 \| grep -E "^FAIL\|ONCE\|TOOK\|ERROR\|PASSED"` |
| Everything, 5 minutes on GitHub | commit, then `scripts/try.sh`, or `scripts/try.sh edge carry` for some suites |
| What is broken on `main`? | `node scripts/report.mjs` |
| See the change | `node test/film.mjs scene.gd`, then look at `reference/film.png` |
| Frame rate before and after | `test/moments.gd` with `AT=<commit>` ([measuring](notes/measuring.md)) |
| Try something in the game | the console, `help` lists everything: `-- "--cmd=god;floor 3;give grav 2"` |

- Which suite checks what is a table in [suites](notes/suites.md). After changing combat or movement, run `bot` several times: zombies are random even on seeded floors.
- After changing effects or a fight, compare the frame rate before and after: the user wants 120 frames a second always.

## What matters everywhere

- **Floor loop:** `start_wave` → zombies die → `floor_cleared` brings `next` down and grows the stairs → `reached_next` → `enter_next` starts the next wave while `seal_hole` raises the steps into the hole and then clears the old floor away. `next` is only set while climbing.
- **One stuck zombie blocks the next floor forever.** That is why a zombie that hasn't seen the player for `LOST` seconds comes back out of a grave, and why `astray.gd` fetches the last two zombies from anywhere. Keep both.
- **Who counts** (`alive`): add one when you put an enemy into `arena.game`, and never take one off yourself: dying does (`enemy_died`), and so does leaving `game` in any other way (`uncount`). `recount` mends a wrong count after `NOBODY` seconds. No zombie is raised on the way down to the street (`can_rise`).
- **Seeds:** in `floors.gd` use only the passed-in `rng`, never `randf()`, `pick_random()` or `shuffle()`.
- **Collision layers** (`boxes.gd`): everything that flies meets `AIR`: walls, walkways (`GRATE`) and railings as high as the railings look (`RAILS`). Ask `ways.gets_through` before a flight begins, `rig.covers` whether there's steel over a place, and `rig.way_up` for the way out from under the steel. `FENCE` is an invisible wall that keeps everybody who walks on the tower but lets bullets through. A blow, a jump or a dodge takes the player past the fence (`edge.gd`), and nothing thrown feels the fence.
- **The view movement slider** scales everything that moves the view without the player's doing: multiply every new view movement by `hud.movement`. Never the gun, and never what a shot follows.
- **The player moves 60 times a second, and screens are faster.** `_process` shows the player's head and gun on the way from one step to the next (`shown`). Set where head and gun go in `_physics_process`, and never read `gun.transform` there as if the value were final.
- **Friends see everything:** whatever a player does, breaks or throws needs a message ([together](notes/together.md)).
- **Looping sounds** (`beam`, `gears`, `firefront`) go round once with `play`. For longer use `sounds.play_on`, keep the returned player and `hush` that player, or the sound never stops.

## Traps

- **A script error that the debug engine only prints can crash the app**, with no message. The usual one is using something already freed. To see the error, run the same code in the debug engine: `docker run --rm -v "$PWD":/game godot-arm --max-fps 120`.
- **Calling a function on something that has been freed** kills even the debug engine, with `Index p_index = 1 is out of bounds` and a line number after an `await`. Ask `is_instance_valid` first, in tests too.
- **What you keep to look at later may be freed by then:** `is` and a typed loop, `map` or lambda (`e: Enemy`) already break on a freed object, so take a `Variant` and ask `is_instance_valid` first, above all in what is drawn every frame, because drawing comes before the next step has tidied up.
- **`_exit_tree` also runs when the whole game goes**, or a floor is taken apart (`mason.gd`), and then others, `get_tree()` and even your own parts may be gone: stop your sounds there and touch nothing else without asking `is_instance_valid` and `is_inside_tree`.
- **`arena.later` runs calls a step or more late**, so in between, the game is in a state that never existed before. Everyone dead but the floor not yet cleared once started the next wave on the old floor. Check what else looks at the work you put off.
- **Body parts can come off at any time:** in the air, half out of a grave, or on a boss. Code that touches `pieces`, `parts` or `limbs` has to cope with missing parts. A zombie must die, fall or crawl when the zombie loses the parts to stand on or live by.
- **Two threads must never run the same line for the first time at once**, or Godot calls a null function and the game freezes for good: give work to `Gore.later`. Where several threads really have to do the same work (the sounds), give every value a type before an operator meets the value and never divide whole numbers (`/`, `%`).
- **`/` and `%` by zero with whole numbers** end the app on Windows and Linux. A Mac says 0.
- **Quitting while threads work** hangs the engine: use `quit` in `arena.gd`.
- **Many scripts extend `enemy.gd`:** look for a new name in all of the scripts first. A clash only shows when the scripts are compiled.

## The notes

`notes/<name>.md`, subject, scripts in `game/` (without `.gd`). All sound is in [SOUND.md](SOUND.md) (Codex): `sfx` `sounds` `foley` `shapes`.

**Enemies**
- **zombies**: walking, losing the player, dying, getting up. `enemy` `deaths` `getup`
- **wounds**: lost parts, blood, organs. `wounds` `blades` `gore` `gush` `innards`
- **thrown**: ragdolls, throws, struggling. `ragdoll` `muscles`
- **bodies**: looks. `bodies` `faces` `tint`
- **dodge**: dodged blows, crowds. `sidestep` `headlong` `bulk`
- **brute**: `brute`
- **ride**: `ride` `saddle`
- **sled**: a ride on the dead. `sled`
- **loose**: throwing. `loose` `lug`
- **hose**: `hose` `nozzle`
- **shock**: `shock`
- **kinds**: bloated, gargoyles, spitters. `floater` `downpour` `gargoyle` `orb`
- **parasite**: `leech` `stab` `maw`
- **crows**: `crow` `flock`
- **rituals**: summoners, friendly zombies. `rites` `revival` `feud`
- **soul**: dead friends. `soul`
- **strays**: loose limbs crawl. `rest`
- **heap**: out of the grave. `heap`
- **carriers**: warhead, belts. `carrier` `gear` `warhead` `belts`
- **rodeo**: `rodeo`
- **axe**: the axe, the weapon in a boss. `axe` `prize`
- **bosses**: `boss` `ram` `hurler` `wheel` `giants` `scars` `wreck` `redrain`
- **climber**: `climber` `antenna`
- **tailor**: a tiny player. `tailor` `tiny`

**Fights**
- **fights**: tides, the last enemy, how hard. `rush` `stage` `danger` `astray`
- **bell**: the bell, enemies upstairs. `bell` `above`
- **horde**: `horde`
- **collector**: `collector` `collector_body`
- **goals**: jobs. `goals` `valves`
- **jobs**: an objective on every floor. `jobs` `job` `altars`
- **jobs-flesh**: roots, the plant, cold drawers. `roots` `flytrap` `drawers` `strand`
- **jobs-graves**: graves, skulls, gallows. `graves` `skulls` `nooses`
- **jobs-steel**: objectives: scaffold, boilers, flare. `scaffold` `boilers` `flarestack`
- **jobs-city**: objectives of club, offices, train, hoist. `speakers` `shredder` `railway` `tipper`
- **bridge**: the tower next door falls. `bridge` `bridge_look` `bridge_face` `throng`

**The player**
- **player**: moving, body, arms. `player` `loadout` `blows` `limbs` `hurdle`
- **near**: the gun before a wall. `near`
- **edge**: hanging from the edge, the zipline hook. `edge` `wrist` `hook`
- **tread**: enemies at the edge. `tread`
- **brink**: pushing over, leaning out. `brink` `ledge` `peer`
- **debt**: enemies climb back. `debt` `strewn`
- **falling**: falling, dying. `last` `facade`
- **dragged**: by zombies, by brutes. `last` `hauler` `brute_haul`
- **flight**: thrown through the air. `flight` `fall`
- **left-hand**: holds, F, one-handed guns. `holds` `grabs` `onehand` `glint`
- **throat**: throats, clubs. `throat` `club`
- **graft**: the brute's arm, the staff. `graft` `staff`
- **doll**: the summoner's doll. `doll` `doll_look`
- **bad-hand**: the left hand goes bad. `rot` `lefty`
- **wings**: a gargoyle's wings on the player's back. `wings`
- **box**: mystery box. `reach` `dark` `hole`

**Guns and shops**
- **guns**: looks, reloads, shots, Black Forge. `guns` `shots` `armory` `forge` `fire` `grime` `brass` `lens` `press`
- **glutton**: `glutton`
- **bones**: `bones`
- **bow**: `arrow` `stake` `chain`
- **rope**: enemies tied together. `ropes` `rope` `ballast` `lifeline`
- **attachments**: `fits` `sets` `extras` `torch` `bench` `rack` `smith` `ice` `lob`
- **shops**: money, coffins. `shop` `yard` `perks` `soda` `target` `gunrack`
- **bets**: `bets`
- **tree**: what lasts between runs. `nails` `yew` `knacks`
- **pockets**: drones, Judgement, Apache. `kit` `quad` `dart` `pit` `judge` `gunship` `flare`
- **mech**: `mech` `mech_look` `vise` `pane` `overboard`

**Floors**
- **floors**: the loop, building, `arena`. `arena` `mason` `builder` `ways`
- **plans**: maps, themes. `floors` `dressing`
- **inside**: ceilings, windows, doors. `shell` `threshold`
- **rig**: walkways. `rig` `vents` `derrick`
- **holes**: walls that break. `holes` `breaks` `clings` `burrow`
- **studio**: `studio` `live`
- **blaze**: `blaze`
- **memory**: floors that come back. `memory` `vigil`
- **lean**: `lean`
- **crane**: `crane` `mast` `winch` `links` `crane_look`
- **train**: `train` `train_look`
- **lift**: `lift` `lift_look`
- **worm**: the worm, tunnels. `worm` `worm_look` `tunnel` `gullet`
- **bowels**: made of flesh. `bowels` `bowels_look`
- **rift**: splits in two. `rift` `rift_look`
- **slab**: the next floor on chains. `slab` `slab_look`
- **waydown**: the tower falls. `toll` `collapse` `havoc` `ruins` `wayout`

**Looks**
- **surfaces**: `paint` `laid` `boxes`
- **stains**: blood that stays. `pools` `clots` `bleeds` `stains`
- **light**: lamps. `bounce` `shade` `around.gdshaderinc` `light.gdshaderinc` `dressing`
- **windows**: church windows. `stained`
- **reflections**: `reflections` `seen.gdshaderinc`
- **disco**: `disco` `disco.gdshaderinc`
- **colours**: `film`
- **rain**: `rain`
- **wind**: `flutter` `gusts.gdshaderinc` `drapes` `mist` `city`
- **outside**: `city` `clouds` `street`
- **lightning**: `bolt`
- **kaboom**: `kaboom` `burnt`
- **topple**: `topple`
- **colossus**: a giant. `colossus` `colossus_hand`
- **freefall**: `freefall` `gutted` `adrift` `faller`
- **glide**: smooth between two steps. `glide`
- **speed**: before you add an effect or a shader. `bits` `dice.gdshaderinc` `lines` `turns.gdshaderinc`
- **loading**: the start, finished shaders. `warmup`
- **ribbons**: `trail`

**Display and friends**
- **display**: `hud` `signs` `eyes` `sight` `chest` `letters`
- **grave**: menu, photos. `grave` `gallows` `album` `console` `version` `pointer`
- **settings**: menu pages. `settings` `pages` `keys` `mixer` `glare`
- **arrival**: start, the helicopter. `arrival` `copter` `pilot` `beam` `hemp`
- **trials**: things to try. `trials` `trial_page`
- **lessons**: how to play. `lessons` `move_page` `digger`
- **report**: `report` `diary`
- **together**: what friends must see. `coop` `mate`
- **lobby**: `lobby` `plot` `sitter` `pelt` `tower_sign` `epitaph` `wakers` `clinger` `churchyard`
- **host**: joining. `net` `host` `door`
- **meeting**: `meet` `wire`
- **relay**: `relay`
- **voices**: friends talk, enemies hear. `voices` `noise`
- **tower**: a phone. `haunt` `stone_hand` `phone` `qr` `tower.html`

**Tools**
- **tests**: running and writing suites
- **suites**: which suite checks what
- **measuring**: pictures, speed
- **sound-tests**
- **hosting**: the builds
- **releases**:
- **stores**:
