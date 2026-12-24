# Working on Gravescraper

Browser FPS in Godot 4.8 (GDScript). Live at https://emerconn.com/gravescraper/. See README.md for what it is and how to run it.

## Rules

- **No Godot editor.** Edit scripts and scenes as text, build with `./build.sh` (headless Godot in Docker), play in a browser.
- **Ship every thing as soon as it works.** The user playtests the live game while you work and sends feedback as they go. Treat each piece of feedback as one thing: fix it, test it, publish it, say in a line or two what to look for, and start on the next. Split big jobs into stages that each make the game better, and publish each stage. Never save several up for one release, and don't stop to ask about small choices.
- **Work in your own worktree.** Several agents work here at once, so never edit the main checkout. Start each job from a fresh `origin/main`: Claude Code uses `EnterWorktree`. Codex, unless it was started with `--worktree`, runs `git fetch origin`, then `git worktree add .worktrees/<job> -b <job> origin/main`, and works in that folder.
- **Work lands on `main`.** No long-lived branches or PRs. Every push to `main` publishes the live game. Do all of this yourself without asking, and never leave the push to the user:
  1. Commit, `git fetch origin`, `git rebase origin/main`, `./build.sh`, `./test.sh`.
  2. `git push origin HEAD:main`, as a command of its own. If it's refused, another agent was faster: do step 1 again. Never force it. The workflow tests it once more and only publishes if that passes, so check that it did (`gh run list`), and if not, fix it at once.
  3. When the job is over, leave the worktree, remove it and its branch, and run `git pull --ff-only` in the main checkout. Sessions start there and read these rules from it.
- **Keep web threads on** (`variant/thread_support=true`). The game is expected to get heavier. Fix hosting problems another way.
- **Stay on WebGL 2** (Compatibility renderer). Official Godot 4.8 has no WebGPU export; as of December 2026 only experimental forks do.
- **No backwards compatibility.** This is a brand new game. Break shared seeds, saves and old layouts freely, and never design around keeping them.
- Keep it small: everything is built in code, with no art, sound files or addons.
- Godot's version is set only in `Dockerfile`. The publish workflow caches Godot from that image and runs it without Docker (`GODOT=` in `build.sh`).
- Pin GitHub Actions to their latest release.
- This repo is public. Keep private details out of code, docs and commits.
- This is a personal project. Use only the tools set up in this repo and the user's personal accounts, never anything connected to work.
- Screenshots the user mentions are the newest `Screenshot*.png` in `~/Desktop`.
- **Never disturb the user's desktop.** They play and work on this computer while you test. When a page captures the mouse, Chrome moves and hides the real cursor for the whole Mac, even when headless. So every browser you start must be headless and load `test/pretend_mouse.js` before the game, as `test_web.mjs`, `film.mjs` and the Playwright setup do. Never open windows, take the focus or play sound out loud.
- One bug report usually means a whole class of bug: check every gun, every zombie, every surface.
- Effects should be intense, dramatic and varied: big gore, big explosions. Subtle reads as missing.
- Waiting for the user's verdict as of 2026-12-24: the sound overhaul and the difficulty. They plan much bigger, more varied maps. Delete what gets settled.

## Build and test

- `./build.sh`, then `./test.sh`. The web test uses whatever is in `build/`, so a stale build gives stale results.
- `test.sh` runs these at once: `test/test_fps.gd` as `rules`, `guns` (every gun at every level, shops, power-ups, the boss), `bot` (clears and climbs three floors) and `floors` (2,400 generated floors), plus `test/test_web.mjs` (menu and hard refresh in headless Chrome).
- One suite: `docker run --rm -v "$PWD":/game godot-arm --fixed-fps 60 --script test/test_fps.gd -- rules`
- Codex's sandbox blocks Docker, Chrome, the network, local ports and `.git`. `.codex/rules/` lets the build, test, film, sound, `wrangler dev` and git commands named here out of it without asking, but only when run plainly, with the worktree as the working directory: redirects, variables and wildcards make it ask.
- For ffmpeg, ffprobe and sox use `test/audio.sh sox reference/a.wav -n stat`, which runs them in Docker. Installed copies may not start. It only sees files inside the worktree.
- **Codex can hear (Astra models), so listen to sounds, don't only measure them.** There is no playback, but the exec tool's `audio()` passes a file straight to the model. Make a small clip with `test/audio.sh ffmpeg -v error -y -i reference/a.wav -t 8 -ac 1 reference/clip.mp3`. Then, in one exec call, read it with `base64 -i reference/clip.mp3` (set `max_output_tokens` high enough that nothing is cut off) and call `audio("data:audio/mpeg;base64," + text)`. Claude Code can't hear and must say so.
- A new worktree has no `reference/`. To match sounds, copy it from the main checkout with `cp -Rc`, which takes no extra space.
- Tests and `film.mjs` pick their own ports, so several worktrees can run them at once. Give `wrangler dev` a `--port` if 8000 is taken. Measure frame rates only while no other agent is testing.
- "ObjectDB instances were leaked at exit" warnings are normal in these runs. A script `ERROR` is not.
- After changing effects or anything that happens in a fight, compare the frame rate before and after with `test/film.mjs`. At `SIZE=1728x1080x2` a crowded fight should stay well over 250 FPS uncapped, with next to no frame over 8.3 ms.
- A steady 30 FPS for a player is their computer saving power (Chrome's Energy Saver, macOS Low Power Mode), not the game.
- Zombies are random even though the floors are seeded, so one bot pass proves little. After changing combat or movement, run the bot several times.

## Code map

| File | What it does |
|---|---|
| `game/arena.gd` | Main script: builds floors and stairs, runs waves, pausing, effects. Root of `arena.tscn`. |
| `game/bits.gd` | Blood, sparks, earth, fire and smoke: every burst in one mesh, moved by a shader. |
| `game/city.gd` | Everything outside: skyscrapers, streets, sky, weather. Shaders do nearly all of it. |
| `game/kaboom.gd` | The KABOOM power-up: its clock, and the shader code that burns the city. |
| `game/floors.gd` | Generates each floor's map from tower seed + floor number. Themes, plans and sizes live here. |
| `game/dressing.gd` | Makes each theme look like somewhere: walls, crates, clutter, landmarks. |
| `game/enemy.gd` | Zombies. `KINDS` has health, speed and points. |
| `game/console.gd` | Cheat console for testing: `` ` `` in the game, or `?cmd=god;give grav 2` in the address. |
| `game/bodies.gd` | Sculpts every zombie from small painted blocks: shapes, clothes, wounds, a few looks for each kind. |
| `game/gore.gd` | Body parts as grids of blocks: carving holes, slicing along planes, dropping what comes loose, redrawing. |
| `game/arrow.gd` | Arrows and bolts: flying, dropping, sticking in things, being picked up again. |
| `game/hurler.gd` | The boss that throws zombies at you. |
| `game/maw.gd` | The parasite's mouth up close: lips, fangs, rings of teeth, throat, tongue, claws and spit, and the blood that sticks to your eyes. |
| `game/crow.gd` | Carrion crows: circling, diving, being shot to pieces, and what they're built from. |
| `game/flock.gd` | Draws all crows at once and decides which one dives, and when. |
| `game/leech.gd` | The parasite that gets out of a dead host, and sits on your face. |
| `game/orb.gd` | Spitter acid. |
| `game/press.gd` | The Pack-a-Punch machine: what it looks like and its 5 seconds of work. |
| `game/revival.gd` | How a body is put back together: the spiral, the pieces slamming into place, the stitches. |
| `game/rites.gd` | Summoners and necromancers: what they wear, their rituals, and the light that shows who they're working on. |
| `game/vents.gd` | The glowing grates of the boilers: steam, shimmering air, and fire that burns anyone standing there. |
| `game/player.gd` | Movement, health, perks, carrying and firing guns, key bindings. |
| `game/armory.gd` | What guns look like: parts, moving groups, hands, and each gun's own reload as keyframes. |
| `game/lens.gd` | The glass of optics: reticles, coating, and the scope's magnified picture, in one shader. |
| `game/guns.gd` | Table of every gun: numbers, specials, looks, sound, Pack-a-Punch changes. Add guns here. |
| `game/perks.gd` | Every upgrade a coffin can hold, which build it belongs to, and how coffins are dealt. Add upgrades here. |
| `game/shop.gd` | Everything you walk up to and use: coffins, the stands by the stairs, the mystery box, ammo, Pack-a-Punch, and their prices. |
| `test/film.mjs` | Stages a moment and photographs it on the real graphics chip. |
| `test/match_sounds.mjs`, `test/check_sounds.mjs`, `test/hear.mjs` | Match sounds to real recordings, check what the game makes, and check you can hear it in play. |
| `game/hud.gd` | Everything on top of the 3D view, hand-drawn in `paint`: gravestone health, tower of zombies left, cartridges, menus, blood at the screen edges. Its theme is graveyard meets skyscraper; never fall back to plain text. Text sizes must be in `SIZES`. |
| `game/sfx.gd` | Makes every sound on other threads: rebuilt from `shapes.gd`, or layered by hand. Volumes, effects and how many can play at once. |
| `game/shapes.gd` | Measured shapes of real recordings. Written by `test/match_sounds.mjs`; never edit it. |
| `web/worker.js` | Serves the compressed `index.wasm`, see below. |

## How it works

- **Floor loop:** `start_wave` → zombies die → `floor_cleared` builds `next` overhead and grows the stairs → `reached_next` → `enter_next` starts the next wave while `seal_hole` raises the steps into the hole and then frees the old floor. `next` is only set while climbing.
- **Maps** are dictionaries from cell to character, 2 m a cell, and a space is no floor at all: `cut_away` and the `islands` plan make gaps you can look down and throw zombies into. Five floors make a block with one theme, its weather and its boss. Every floor follows a plan (`PLANS`: maze, streets, rooms, rings and so on), and none comes back until the rest have been used. `Floors.area` says which cells a floor covers: it grows a little each floor (`START`, `GROW`; the user wants it small at first and growing slowly), reaches out from the stairs in another direction each time, and goes below zero. Never use `COLS`/`ROWS` for a floor's size. No floor may go further than `REACH` from the middle, or it runs into the city. Floor `n` sits at `(n - 1) * FLOOR_H`. Stairs alternate between the two `STAIRS` areas; those and the cells around them must stay clear on every floor, because one floor's stairs are the next floor's hole.
- **A new plan** is a shape in `PLANS` and a function that puts walls and crates in the map. It doesn't need to care about the stairs or closed-off places: `make` clears the first and `join` opens the second. Parapets, lamps, shops and graves find their own places. To look at one, print the map or film it from above.
- **A new theme** is a line in `THEMES` plus a `wall_`, a `crate_`, clutter and a landmark in `dressing.gd`. Those are only for show; `build_floor` makes the collision. `dress` works a few cells each frame, because clearing a floor must not stutter.
- **Pathfinding** uses one grid, for the current floor only (`use_map`). Anything solid that isn't in the map is invisible to it, so zombies will walk into it.
- **Grates:** `dressing.gd` notes where the glowing ones are and `dress` hands them to one `vents.gd` per floor. Each hisses and flickers for a second before it blows, so you can get off it, or lure zombies onto it. Anything see-through that should show in the shimmer must draw after it (`render_priority`).
- **The city** should be New York or Dubai: tall, detailed, far down. Towers are boxes in one multimesh (`building` has the shapes) and `TOWERS` paints their windows, so more of them cost nothing. `WEATHER` lists the kinds; `weather_of` picks one for a floor and `now` slides towards it. Our own tower's `shaft` grows as you climb.
- **The KABOOM** (`kaboom.gd`; `drop nuke` in the console) is a nuke at the edge of the city, without a mushroom cloud, because the user wants the feeling all around. In the first 2.8 seconds (`doomed`) everybody stands still and burns (`burn` in `enemy.gd`), then the wave reaches the roof (`swept` in `arena.gd`) and tears them apart one by one. Anything new that can hurt you must stop while `doomed`, and die in `swept`. Its times are at the top of the file. The ring of fire and the wall of dust aren't objects: `through_air` works out in the shaders of sky, towers and streets where you look past them, so anything else out there must call it too, or it shows through. Everything it does goes back to normal by itself, and what would jump when you pick up a second one changes in the brightest light.
- **Seeds:** in `floors.gd` use only the passed-in `rng`, never `randf()`, `pick_random()` or `shuffle()`.
- **Collision layers:** `FENCE` is an invisible wall that keeps everyone on the tower but lets bullets through.
- **One stuck zombie blocks the next floor forever.** That is why a zombie that hasn't seen the player for `LOST` seconds comes back out of a grave. Keep that.
- **Zombie states** in `enemy.gd`: rising, frozen, held, pinned, thrown. Held, thrown and dead ones are ragdolls (`limp`): each body part is its own `RigidBody3D`, marked with a `zombie` meta, and `position` follows the torso. `stand` puts them back together. Physics is Jolt.
- **Two ways to throw a zombie:** `launch` kicks it flat along the ground and up a bit, for blasts, shotguns and boots. The gravity gun is exact, also downwards (the user asked): `fling` in `player.gd` finds the point you're aiming at and `throw_to` flies each one straight there from where it floats (`fly`), one just after another. They go through everyone on the way, who are hurt once and knocked over (`run_over`), and end in `crash`, with a `crater`. Aiming past the roof, or at the top of a parapet, means over the edge (`way_out`). While it flies it doesn't touch other torsos, or those behind would get stuck.
- **Bodies** have 11 jointed pieces (listed at the top of `enemy.gd`; `ON` says what hangs from what). Joints are posed every frame: `turn` sets an angle, `reach` puts a hand or foot somewhere by bending the elbow or knee. `walk`, `crawl`, `climb` (out of the grave) and `hit_out` (a blow, which lands at `WIND_UP`) are the movements. Plain boxes that slide or wobble were "not doing it anymore": give things weight, hands that hold on, and something different for each zombie.
- **Deaths** (`last_moments`): most shot zombies stay on their feet for a moment (`DEATHS`: to the knees, stumbling back, spinning, walking on without a head) and only then go limp. Until then a dead one has no `parts`; `limp` ends it. Explosions, blades and crawlers skip it.
- **Shots** hit the zombie's capsule first, then `struck` finds the body part and the block. Arms and legs take less damage but come off (`LOSE`); one lost leg means crawling, a lost head or chest means dead. Bosses can lose arms and legs (and then crawl) but keep their head and torso. Deadly headshots differ on purpose (`ruin_head`): a hole, a slab off, the whole head off, or bursting (`pop`) with enough overkill; `OVERKILL` damage within a quarter second blows the body apart. Blood stains are one MultiMesh (`splat`). A thrown zombie ignores `FENCE`, so it can leave the roof. Bosses can't be thrown, held or frozen.
- **The dead aren't done** (`maul`; the user wants gore and physics to go on after death): shots, blasts, nails, boots, the gravity gun and the butt of a gun all work on bodies and on loose heads and limbs. They're on the `DEAD` layer, which shots hit but go through, so a body never shields the living. Any new weapon should do something to them.
- **Blades:** the scythe cuts along the way it moves on screen (`sweep`, `reap`). `slice` halves the dead with a real plane, and each half of a chest or hips is its own piece at the end of `pieces` (11 and up), with `on` telling limbs which half they hang from. The dead can be cut again. Those it doesn't kill get a `gash`.
- **Parasites:** from floor 4 some zombies are hosts. `die` calls `hatch` in `arena.gd` unless an explosion or shattering killed it, and the parasite counts in `alive` right away, or the floor would be cleared without it. It extends `enemy.gd`, so anything that finds zombies finds it, but it has no body parts: a new function in `enemy.gd` that touches `pieces` needs an empty one in `leech.gd`. On your face its `body` hangs on the camera while the node itself stays in the world. `struggle` in `player.gd` is ripping it off. Its mouth (`maw.gd`) is made of blocks as big as those of a zombie's face right in front of you, like everything that fills the view: it was smooth once, and the user hated it. What makes it frightening is movement: `unfold` opens it during the leap, `chew` moves all of it, it comes at your eyes and shuts out the light with each bite (`dim` in `city.gd`, which leaves the F key readable), and its lips come off one by one as you pull (`COMES_OFF`). After that nobody gets at your face for `REST` seconds: the others go round you, out of reach (`waits`), because a nest of them used to be impossible to fight off.
- **Crows** (`crow.gd`) extend `enemy.gd` and, like the parasite, have no body parts. Their `position` is `MID` below the bird, because every gun and effect aims at a zombie's chest; keep that for anything else that flies. They don't use `path`: above the walls nothing is in their way. They warn first (`hover`: down in front of you, screeching), dive only from where you're looking, and at most two or three at once (`flock.gd`), because nothing may hit you from behind without a warning. One you haven't been able to see for `STRAY` seconds comes in from the sky again, or it would block the next floor. They have no nodes to look at: each works out where its parts are (`pose`, into `placed`) and the flock draws them in one call for each kind of part. From further away they're drawn lighter, or they'd be black on black.
- **Rare zombies:** `RARE` in `arena.gd` says from which floor and how many; they're spread over the wave and none are left out. The brute (`temper`, `slam`) feels little of a body shot, can only be thrown by the strongest guns, and its blows push you away.
- **Rituals** (`rites.gd`, both use `casting` for how far along they are): a summoner sets `frenzy` on every living zombie, a necromancer puts bodies that `can_rise` back together piece by piece (`revival.gd`), then calls `rise_again`. Everyone gets some kind of head back (`patch_head`), because the user wants headshots to work on them. Any hit calls `spoil`. The raised keep every hole and stump. A severed limb knows whose it was (`of` and `pieces` in its meta), and flies back on if it still lies about.
- **Crawlers** (`crawl`) prop themselves up and haul: the hand stays planted while the body lurches past it. Lying flat with waving arms looks like swimming. They should be a common sight: legs shot off, some that should have died lose their legs instead (`clings_on`), and some rise without them (`LEGLESS`).
- **Movement** in `player.gd` runs on springs (`Spring`): `neck` and `body` move the head, `wrist` and `arms` the weapon, `torso` your shoulders, `kick` and `shove` are recoil (`KICK` per gun). To react to something, add to a spring's `speed`; never set the pose. `camera` only turns where the player points it; everything else moves `head`, which it sits on. Move the weapon more than the view and turn the view as little as you can, or people get seasick.
- **Weight:** every gun has a `weight` in kilos (`guns.gd`). `heft` comes from it, and decides how long you take to get going and stop (`walk`), how far the gun trails a turn, swings and overshoots, and how late it settles. `jolt` leaves your head and gun behind when you speed up or stop.
- **Steps** are `bob`: a foot lands at every multiple of PI, which is where `plant` plays its sound and lets your weight down, a little different each time (`gait`). Between two steps you rise over the hip. You never stop with a foot in the air, and when you turn on the spot your feet follow. Anything multiplied by `gait` must be zero, or go through a spring, when a foot lands, or it jumps.
- **You move 60 times a second, and screens are faster.** `_process` shows your head and gun on their way from one step to the next (`shown`). Set where they go in `_physics_process`, and never read `gun.transform` there as if it were final.
- **Getting out of trouble:** C dodges (`dodge`: a few steps, and nothing hits you for a moment) and V hits with the gun (`melee`; `strike` moves the gun: pistols whip with the right hand alone, everything longer drives its butt into them, as the user asked). Both cost stamina, like sprinting, because the user wants the game tense, not run and gun. `stagger` in `enemy.gd` knocks a zombie off balance and spoils what it was about to do. In a browser never use Ctrl for anything: Ctrl and W closes the tab.
- **Guns** are made of boxes in named groups (`armory.gd`). `pose` moves the groups through a reload, `work_parts` in `player.gd` moves them while firing, and `events` throw magazines away and jolt your hands. A hand must always hold something you can see: anything it pulls or twists needs a part on the side facing you. Every gun has its own reload and it should look like nothing else: coffin wood, girders, bone, gravestone. New guns need a `reload`, `grip` and `fore`. A gun with a `swap` has its new magazine in your hand before the old one is out; the rifle knocks one out with the other. A gun in each hand has no hand free, so the pair reloads its own way (`pose_pair`): the left one flings its magazine out to the left, the right one to the right, then both are pushed down onto fresh ones.
- **Aiming** (right click): `Guns.add_sight` puts iron sights on every gun (`IRONS`: most have their own kind, and they must stand on the gun), or an optic once Pack-a-Punched (`OPTICS`), and leaves the point to look through as `sight` on the model. `move_weapon` brings that point to the middle of the view. The gun keeps moving with recoil, breath and steps while aimed; the reticle shows where the barrel points (`aim_way`) and shots go there. Never lock it to the middle of the screen. The reticle glows inside the glass (`lens.gd`), at about its real size, never on the HUD: the user found that flat and too big. The scope magnifies only what's in its lens, from a copy of the screen, so anything see-through is missing in it. Sights zoom only a little (`SIGHTS`), because the user wants to see what comes from the sides. The gun is scaled to cancel the zoom.
- **Arrows** fly (`flies` in `guns.gd`), unlike bullets, which hit at once. Both go through `trace` and `deal` in `player.gd`. An arrow makes a small hole and never bursts anyone, or it would have nothing to stick in. `string` in `armory.gd` says where a string runs, and `pull` bends the limbs. A gun without a sound of its own can `borrow` others.
- **Builds** (the user wants to lean into the roguelike side): clearing a floor calls `open_market`. Three coffins come up by the stairs and you take one for free, two after a boss. Money buys the rest: a gun, ammo, healing, other coffins, and Pack-a-Punch after bosses. Only the mystery box and an ammo crate are out during a floor. An upgrade should change what you do and feed others of its build, not only raise a number, and `Perks.deal` leans towards what you've started. Its effect is where it happens; search for its id in quotes. Each has a test under "What the upgrades do". `Floors.landing` is kept clear for the coffins. Planned next: more upgrades that combine, a choice of next floor, then a skill tree that unlocks options more than power.
- **Money:** `earn` adds to both `cash` (spent) and `score` (kept). Clearing a floor also gives back half of each gun's spare ammo.
- **Every fifth floor** (`BOSS_EVERY`) has a boss, and Pack-a-Punch after it. `BOSSES` in `enemy.gd` take turns: the one that charges on 5, the hurler on 10. Ask `e.boss`, never `kind == "boss"`, for anything all of them share. The user wants more of them, each with its own look, attacks and trick to beating it (issue #4). Guns can be Pack-a-Punched twice (`MAX_LEVEL`). The machine keeps your gun for 5 seconds (`hand_over`, `take_back`): it stays in `guns`, marked `away`, so anything new that uses `weapon()` must cope with an empty hand. Leave the floor without it and it comes along. `what` in `guns.gd` and `perks.gd` is what the player reads about each, at the stands and in the pause menu, so a new one needs it, short enough to fit beside the menu (tested).
- **Frame rate:** the user has a 120 Hz screen and wants 120 always: 8.3 ms a frame, and every other frame also has a physics step. Measure real fights with `SIZE=1728x1080x2 node test/film.mjs`, against the version before, and look at "late", "step" and the slowest frame, not only the average. The display is painted in two parts: `paint` on a sheet about 30 times a second, `paint_glass` every frame for what moves with the view. Guns are built once and copied (`built`).
- **Loading:** `node test/load.mjs` says when each step is over. About three seconds from the page to the menu, and one more for the last sounds. What keeps it that short: letters are made before they're drawn (`make_letters`), zombies and sounds are made on ten threads (`export_presets.cfg`), the first floor is dressed before anyone sees it, and there are few different shaders, which each take a while to compile.
- **No frame may take long.** `node test/film.mjs test/spikes.gd` sets off everything big in the game and prints the slowest frame of each; add new big moments to it and run it (with `SIZE`) after changing effects. What made frames late before: building things from scratch while playing, several bodies dying in one step (`later` in `arena.gd` spreads heavy work), and above all shaders. The browser compiles a shader, for 10 to 200 ms, the first time a new combination of features is drawn. So start materials from `Arena.plain()`, draw anything new once in `warm_up`, and never add a second `DirectionalLight3D`: lightning and the Kaboom borrow the moon for that reason.
- **Body parts are rebuilt on other threads:** `Gore.later` works something out elsewhere and hands it back a frame or so later (`deliver`). `redraw`, `shatter_piece` and `add_gib` all use it, because one body coming apart needs up to thirty new meshes. What a piece *is* (`cells`, `left`) changes at once; only how it looks lags. Work on a `snapshot`, never on the piece itself.
- **Speed:** anything made of many boxes should go through `batch` in `arena.gd`, which draws thousands at once, as `dress` does. `mesh_box`, `matte` and `glow` in `arena.gd` hand out shared meshes and materials, so `duplicate()` one before changing it. `warm_up` draws everything once behind the menu, because browsers stall the first time they draw something; add new kinds of effects, materials or text sizes there. `fit_view` limits the 3D resolution (`MAX_LINES`) on sharp screens. The menu has an FPS counter; its slowest frame shows stutters that the average hides.
- **Sound** is generated in code on worker threads. No recordings ship. Match real sounds to CC0 recordings. Keep them in ignored `reference/`, list sources in `test/fetch_references.sh` and takes in `test/match_sounds.json`. Check the attack for clipping before running `node test/match_sounds.mjs <name>`. That writes measured envelopes to `game/shapes.gd`. The pictures show an intermediate reconstruction. Listen to the finished game.
  - Before and after each change, run `node test/check_sounds.mjs [name]`. Listen to `reference/.game/<name>.0.wav`, then its source, then the actual master captures in `reference/fight_*.wav`, `reference/reload_*.wav` and `reference/stairs.wav`. Keep a copy before rerunning. Default fights respect fire rates. Add `--stress` for faster pistol, shotgun and revolver fire. Keep average estimated limiter reduction below 1 dB and compare startup and frame times. Listen full range and check laptop masking with `node test/hear.mjs`. For a mono approximation use `test/audio.sh sox reference/fight_pistol.wav reference/laptop.wav remix - gain -4 highpass 220 highpass 160 lowpass 10500`. Masking estimates are diagnostic. Never auto-level the mix to make every sound cut through.
  - Keep each gun's crack and outdoor reflections distinct. `REPORT` adds brief weight in the mids and bass and the action closing. Give the gun room over other sounds. Preserve gaps between bursts. Keep `default_playback_type.web=0` for the World effects and master limiter. Rooftop sends two stereo returns through World. Keep the approach audible in lulls. `strain` plays as the next floor settles. The console's `sound <name>` uses game gain at full volume, without distance. Tell the user what to listen for with each release. Their ears decide. If they dislike a sound twice, change the approach.
- **Pickups** are kept rare on purpose, because more made the game too easy: one medkit and at most one power-up a floor (`drop_due`). On boss floors only the boss drops one.
- **Pace** is deliberate, not run and gun: tense, a little more like real life, never hyperrealistic (the user, 2026-12-24). You walk at 5 m/s, slower aside and backwards, walkers shuffle at under 2, runners nearly keep up, acid is slow enough to dodge, and reloading, aiming and swapping cost time. Keep the ratios when changing one of them.
- **Difficulty** is in `start_wave` (count), `spawn_enemy` (mix), `KINDS` and `toughness` (stats) and `floors.gd` (graves, pickups). No person had tuned it as of December 2026.

## Traps

- **A script error that the debug engine only prints can crash the web build**, which freezes with no message. The usual one is using something already freed. To see the error, run the same code in the debug engine: `docker run --rm -v "$PWD":/game godot-arm --max-fps 120`.
- **`later` runs things a step or more late**, so in between, the game is in a state it never used to be in. Everyone dead but the floor not yet cleared once started the next wave on the old floor. Check what else looks at what you put off.
- **Bursts** (`burst`, `spray`) are all drawn in one go by `bits.gd`, and only fly by their own rules: they don't touch anything. Change what `burst` returns right away, because it's thrown at the end of the frame. Never give a hit its own particle node, there are dozens at once.
- **Body parts** can come off at any time: in the air, half out of a grave, or on a boss. Anything that touches `pieces`, `parts` or `limbs` has to cope with missing ones. A zombie must die, fall or crawl when it loses what it stands on or lives by.
- **Quitting while other threads work** hangs the engine. The tests wait for the sounds first. To check that scripts parse, use `--check-only --script game/arena.gd`, never `--quit-after`.
- **Browsers don't give the mouse back on Esc**, only on a click or another key. See `_unhandled_input` in `arena.gd`.

## Hosting

One Cloudflare Worker (`web/wrangler.jsonc`) serves `build/` at `emerconn.com/gravescraper`, and `.github/workflows/publish.yml` deploys it. The rest of emerconn.com is a separate site. The API token and account ID are GitHub secrets.

- `web/_headers` sends the COOP/COEP headers threads need.
- Cloudflare takes at most 25 MiB per file and `index.wasm` is 30, so only `index.wasm.br` is uploaded, and `web/worker.js` serves it as `index.wasm`. It's compressed in the `Dockerfile`, because that is slow and the file only changes with Godot's version.
- Browsers check every file for changes on each visit, so a new version shows up right away.
- Local play and the web test run the same Worker with `wrangler dev`. Wrangler's version is in `publish.yml`, `build.sh`, `wrangler.jsonc`, `test_web.mjs`, `film.mjs`, `.codex/rules/` and the docs; change them together.

## Driving it in a browser (Playwright, CDP)

- The Playwright MCP server is set up in `.mcp.json` for Claude Code and `.codex/config.toml` for Codex. It loads when a session starts.
- Build, run `npx wrangler@4.177.0 dev -c web/wrangler.jsonc` in the background, open `http://localhost:8000/gravescraper/?seed=1` so the tower is the same each time.
- The whole game is one `<canvas>`. Accessibility snapshots and selectors see nothing: use screenshots, coordinates and console messages.
- It has loaded when `document.getElementById('status')` is gone.
- The game is paused until you click it, which captures the mouse (only a pretend one, see `test/pretend_mouse.js`). This works with `browser_run_code_unsafe`:

  ```js
  async (page) => {
    await page.waitForFunction(() => !document.getElementById('status'));
    await page.waitForTimeout(500);
    await page.mouse.move(600, 200); // anywhere but the slider at the bottom
    await page.waitForTimeout(80);
    await page.mouse.down();
    await page.waitForTimeout(80);
    await page.mouse.up();
    await page.waitForFunction(() => document.pointerLockElement, null, {timeout: 5000});
  }
  ```

- Once locked, `page.mouse.move` turns the camera, `page.mouse.down` shoots and `page.keyboard.down('w')` walks.
- Leave about 80 ms between mouse events so Godot sees each one in its own frame, and hold keys down instead of tapping them.
- Fighting by remote control is slow and unreliable. To look at a certain moment, or measure the frame rate, write a few lines of GDScript that stage it and run `node test/film.mjs scene.gd`. The file explains how. Look at `reference/film.png` after every visual change; tests don't see ugly.
- Chrome without `--use-angle=metal` (as in `test_web.mjs`) draws in software. Never judge the frame rate from that.
