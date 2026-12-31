---
paths:
  - "test/film.mjs"
  - "test/moments.gd"
  - "test/spikes*.gd"
  - "test/tour.gd"
  - "test/flicker.gd"
  - "test/stopwatch.mjs"
  - "test/compare.mjs"
  - "test/sheet.*"
  - "test/drawn.Dockerfile"
---

# Measuring: pictures of a moment, frame rates, and what made a frame slow

The user has a 120 Hz screen and wants 120 always: 8.3 ms a frame, and every other frame also has a physics step. What makes the game fast or slow is in [speed](speed.md). All switches of `film.mjs` are at the top of `film.mjs`.

## Which tool answers which question

| Question | Command |
|---|---|
| How does the change look? | `node test/film.mjs scene.gd`, then read `reference/film.png`. A scene is a few lines: `put("walker", 0.0, 4.0)`, `await shot("name")` |
| Which places in the game are too slow for the player? | `VSYNC=1 ADAPTS=1 PICTURES=0 SIZE=1728x1080x2 TOUR=861501:4,861501:13 node test/film.mjs test/tour.gd`: a tour through whole floors, fight, stands and stairs, with a look all round. Without `TOUR` one floor of each theme |
| Does the picture flicker while the view moves? | `await row("name", 8, func(i: int) -> Vector2: return Vector2(i * 0.006, 0))` in a scene: frames in a row, and a number. Under 0.5 is calm, a door frame that flickered had 1.3 |
| What changed in the picture, and in the frame rate? | `SIZE=1728x1080x2 OUT=/tmp/after node test/film.mjs test/moments.gd`, the same with `AT=<commit before> OUT=/tmp/before`, then `node test/compare.mjs /tmp/before /tmp/after sheet.png` |
| What does the player get? | `VSYNC=1 PICTURES=0 SIZE=1728x1080x2 node test/film.mjs scene.gd`, with a fight that goes on for a while. Only the frames a second count then. Finished builds (`WORK=`) hear the switch too, since 2026-12-29 |
| Which big moment makes one frame slow? | `SIZE=1728x1080x2 node test/film.mjs test/spikes.gd`, `test/spikes_bosses.gd`, `test/spikes_big.gd`, `test/spikes_crane.gd` |
| Which function takes the time? | `node test/stopwatch.mjs scene.gd`, in Docker without a window |
| What costs a little in every step? | `TOTAL=1 node test/stopwatch.mjs scene.gd`, and with `AT=<commit>` the same for an older game |
| What does the chip do all the time? | `PASSES=1 PICTURES=0 SIZE=1728x1080x2 node test/film.mjs test/moments.gd`: shadows, solid things, fog, glow, display |
| How long does the app load? | `LOAD=1 node test/film.mjs scene.gd`, 2.8 seconds with prepared shaders |

- **Windows:** frame rates need a window, and a window needs the user's word. While the file `no-windows` is in the shared `.git` folder, the processor draws the pictures in Docker (Mesa's llvmpipe, `test/drawn.Dockerfile`): the same pictures, 30 to 60 seconds for a moment at `SIZE=800x500x1`, but no frame rates. GitHub's Macs can't draw the game at all.
- **Only one agent measures at a time**, in all worktrees together (a lock in the shared `.git` folder).

## Trust a number only when

- **The Mac has calmed down:** macOS holds every new app at 120 frames a second for two to three seconds, some 10 to 16 seconds after the start, with single frames of 14 to 27 ms, also on an empty floor. So wait 18 seconds first, as `moments.gd` and `spikes.gd` do.
- **Both versions ran in the same hour, in turns:** the same version ran at 310 to 350 frames a second in the morning and at 225 in the evening. `BUILD=folder` and `WORK=folder` build two versions first, `RUNS=3` measures three times.
- **The slow event is slow alone, too:** the long list of `spikes.gd` takes ten minutes and warms the Mac, so everything near the end looks slow (26 ms in the list, 6 ms alone). A single frame of 16 ms with a frame of 9 behind, at another place in each run, comes from macOS.
- **The fight went on for a while:** once the four seconds of `moments.gd` looked fine while a long church fight fell from 120 to 89 frames.
- **A cleared floor counts as much as a fight:** the four fights of `moments.gd` were fine while cleared floors ran at 60 to 80 frames, because stands, coffins and the floor overhead bring many lamps (#58). So run `tour.gd` after every change to lamps, shadows, stands or floors.
- **The tour of 2026-12-29** (15 floors with all 14 themes, 600 views, with fires, blood, bodies and a few steps at every place): 117 frames or more and all 1,200 lines everywhere, the chip at 7.2 ms at most. Before that, every slow view had 3,000 to 5,000 shadow draws a frame, so look at the shadow draws first. When other programs work, the morgue and every other floor look slow.
- **Two rounds that contradict each other:** measure fixed places without the rhythm, three times in turns, and compare the chip's milliseconds. The tour with the rhythm swings by 40 frames when other programs work. A view with 300 shadows and 12 ms on the chip says that another window was drawing at the same time.
- **What keeps the lamps busy?** Compare `global_transform` of everything that throws a shadow, and of every lamp, over 60 frames. In a cleared floor that was the player's breath, a swinging lantern, creeping lamps of a fire, and bodies that sank (#58).
- **Nothing has to reach the screen:** `measure` draws by hand and never shows the picture. When a notification lies over the window, macOS holds every window at 120 frames a second, also in full screen.
- **"busy" is under 100%.** Over 100% the numbers say more about other programs.
- **What you measure really happened.** Count in the scene, and print the count. A `dummy` has 100,000 health, so `hurt(9999)` killed nobody, and two equal numbers compared nothing with nothing (2026-12-30).
- **On a busy computer compare processor time, not the clock:** in Docker the first number in `/proc/self/schedstat` is what the main thread has worked, in nanoseconds. Read the number with `FileAccess.open` and `get_buffer(64)`: `get_file_as_string` takes every file in `/proc` for empty.

## Read the output

- **"late", "step" and the slowest frame** say more than the average. "scripts and physics" is the longest step of each second, not a usual step.
- **`NOT IN THE WARM-UP`** (the engine's counters `PIPELINE_COMPILATIONS_...`): the graphics chip had to compile a program in the middle of the game. 13 ms here, but 0.6 seconds on every player's first evening with a new version. Draw the new thing in `warmup.gd`.
- **"shaders made"** should be 0 while playing.
- **After a slow frame the engine makes up for 4 steps at most** (`max_physics_steps_per_frame`; the engine's usual 8 until 2026-12-30), and the rest of the time is gone. In a fight with 24 enemies the frame after a hitch of 100 ms took 21.5 ms with 8, 15.3 with 4 and 12.5 with 3, so the screen misses one picture instead of two. With 3 the game would already be slower than the clock under 20 frames a second, with 4 only under 15. Friends stay together: a machine with such a hitch every 0.4 s lost 0.9 s in 12, and stood in the right place for the friend all the while, because every message brings the clock along (`newest` in `mate.gd`). Suites with `--fixed-fps` never leave a step out.
- **Usual costs (2026-12-28):** the chip needs 3 to 5 of 8.3 ms, so the chip decides. A physics step in a fight takes 1.6 to 2.3 ms, three quarters of the step scripts. An enemy who walks costs 0.1 ms, the player 0.35 ms. So look for work that is done again although nothing changed.

## Pictures that can be compared (`still`)

- **Two runs of the same version give the same pixels:** every frame is a sixtieth of a second, every step has separate dice, clock and shaders begin at the same place (`again`), nothing runs on other threads, and each moment has a separate app. So every difference comes from the change, but one more die thrown in a fight already moves a zombie a little.
- **The game asks `Steady` for the time** instead of the engine (`film.mjs` puts that file into the copy), and the pictures are drawn by hand (`force_draw`, 60 frames each, until fog and light have settled), because a window that nobody sees is never drawn. The engine still draws a frame unasked as soon as pictures wait to go to the chip, also with `render_loop_enabled` off, so times measured while drawing by hand count double. Blocks that the chip moves (`GPUParticles3D`) don't go on between two pictures: a fire that has just gone out is missing in a `still` picture, although the fire burns down for half a second in the game. For such things take pictures out of a running game (`get_viewport().get_texture().get_image()` every few frames).
- **Two versions of the scripts without a window:** build a scene with `BUILD=folder`, then start the app in there with `--headless --audio-driver Dummy --fixed-fps 60 -- --still=1 --seed=1 --only=2`. Both versions play the same fight, a thousand steps in seconds, and the time between `physics_frame` and `process_frame` differs only by the work. When all body parts end at the same places, nothing moves differently.
- **Ribbons** (`trail.gd`) only move when a picture is drawn, so `film.mjs` tells the ribbons about every frame (`pulls`). Before a picture the ribbons come along to where the arrow is drawn once the game stands still (`draws_up`), or a gap of one step would be in every picture.
- **The noise against stripes** (2026-12-29, [colours](colours.md)) moves nearly every dot by one shade, so pictures from before that day differ everywhere a little.

## After a change

- **A new big moment** gets a line in `spikes.gd`, `spikes_bosses.gd` or `spikes_big.gd`. Run the scenes after changing effects.
- **After changing effects or a fight,** compare before and after. Reference of 2026-12-28 at `SIZE=1728x1080x2`: 220 frames a second in an open fight without a limit, 188 in the church, and 116 to 120 with `VSYNC=1`.

## Files

| File | What the file does |
|---|---|
| `test/film.mjs`, `test/drawn.Dockerfile` | Stages a moment and photographs the moment, in the real Mac app on the real graphics chip, or in Docker without a window. |
| `test/moments.gd` | Nine moments, the same in every run to the last pixel, and what four of the moments cost. |
| `test/tour.gd` | A tour through whole floors as a player plays. Names every place under 120 frames a second, or with fewer lines, with tower, floor, place and view. |
| `test/flicker.gd` | Frames in a row close to doors, walls, crates, ceilings, the iron coffin and the stands. Says FAULT where the picture jumps. |
| `test/spikes.gd`, `test/spikes_bosses.gd`, `test/spikes_big.gd`, `test/spikes_crane.gd` | Everything big in the game, and the slowest frame of each event. |
| `test/stopwatch.mjs` | A stopwatch round every function, and the slowest functions in the slowest step of each event. |
| `test/compare.mjs` | Two folders of pictures side by side, with how much each picture has changed and the numbers of both. |
| `test/sheet.mjs`, `test/sheet.gd` | Lay pictures out on one page with a line of text over each. |
