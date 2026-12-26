---
paths:
  - "game/bits.gd"
  - "export_presets.cfg"
  - "project.godot"
  - "test/film.mjs"
  - "test/load.mjs"
  - "test/gl_watch.js"
  - "test/spikes*.gd"
---

# Frame rate, loading and threads. Read this before you add an effect, a shader, or anything there are many of

- **Frame rate:** the user has a 120 Hz screen and wants 120 always: 8.3 ms a frame, and every other frame also has a physics step. Measure real fights with `SIZE=1728x1080x2 node test/film.mjs`, against the version before, and look at "late", "step" and the slowest frame, not only the average. The display is painted in parts: `paint` on a sheet about 30 times a second, `paint_glass` every frame for what moves with the view, and the heart, the veins and the blood by shaders. Guns are built once and copied (`built`).
- **Did it get better, and slower?** `SIZE=1728x1080x2 OUT=/tmp/after node test/film.mjs test/moments.gd`, the same with `AT=<commit before> OUT=/tmp/before`, then `node test/compare.mjs /tmp/before /tmp/after sheet.png`: nine moments side by side, and the frame rate of four fights. `RUNS=3` measures three times, `RUNS=0` takes only the pictures (a minute).
- **Loading:** `node test/load.mjs` says when each step is over. About three seconds from the page to the menu, and one more for the last sounds. What keeps it that short: letters are made before they're drawn (`make_letters`), zombies and sounds are made on ten threads (`export_presets.cfg`), the first floor is dressed before anyone sees it, and there are few different shaders, which each take a while to compile.
- **The browser makes the game wait** whenever it's asked something only the graphics process knows (`getParameter`, `getError`, `readPixels`). The engine asks at the end of every frame whether the scissor test is on; three lines in `export_presets.cfg` answer that without waiting, which is a third of a normal frame.
- **No frame may take long.** `node test/film.mjs test/spikes.gd` sets off everything big in the game and prints the slowest frame of each, and `test/spikes_bosses.gd` everything the bosses do; add new big moments to it and run it (with `SIZE`) after changing effects. What made frames late before: building things from scratch while playing, several bodies dying or going limp in one step (`later` in `arena.gd` spreads heavy work, and `hurl` throws a crowd that way), adding to the body all of a floor's walls share (`patches` in `wreck.gd` is there for that), and above all shaders. A physics step of 10 or 20 ms on the dot isn't ours: another program had the core. The browser compiles a shader, for 10 to 200 ms, the first time a new combination of features is drawn. So start materials from `Arena.plain()`, draw anything new once in `warm_up` (also the display's: it's drawn as long as `loaded` isn't set, or the first blood on your eyes took a whole frame), look with `WATCH=1` in `film.mjs` whether something still isn't ready, and never add a second `DirectionalLight3D`: lightning and the Kaboom borrow the moon for that reason.
- **Body parts are rebuilt on other threads:** `Gore.later` works something out elsewhere and hands it back a frame or so later (`deliver`). `redraw`, `shatter_piece` and `add_gib` all use it, because one body coming apart needs up to thirty new meshes. What a piece *is* (`cells`, `left`) changes at once; only how it looks lags. Work on a `snapshot`, never on the piece itself. It does one thing after another on one thread, so whatever you give it is safe as long as it only reads what nobody changes meanwhile (`duplicate(true)`), and hands back plain data: nodes and meshes are made here, in `then`. Do the same work on the main thread through `Gore.alone`. More threads are slower here, not faster: in the web build they all share one lock for memory, so ten of them at it stopped the game for 25 to 70 ms whenever a blade went through a crowd (`TOGETHER`, empty now, is for what would have to run on several at once).
- **Speed:** anything made of many boxes should go through `batch` in `arena.gd`, which draws thousands at once, as `dress` does. `mesh_box`, `matte` and `glow` in `arena.gd` hand out shared meshes and materials, so `duplicate()` one before changing it. `warm_up` draws everything once behind the menu, because browsers stall the first time they draw something; add new kinds of effects, materials or text sizes there. `fit_view` limits the 3D resolution (`MAX_LINES`) on sharp screens. The menu has an FPS counter; its slowest frame shows stutters that the average hides.
- **Bursts** (`burst`, `spray`) are all drawn in one go by `bits.gd`, and only fly by their own rules: they don't touch anything. Change what `burst` returns right away, because it's thrown at the end of the frame. Never give a hit its own particle node, there are dozens at once. They share 512 places, and the blood of a crowd pushes out what's older: anything that has to last while many die is fed bit by bit, like `blaze` in `dart.gd`. Its shader makes big blocks smaller right before your eyes: a single one used to be all you saw of an explosion.
- **Blood and soot** (`splat`) are flat squares, so `fit` makes the big ones smaller until they stay on what they're on. Soot is the colour `SOOT`, which the shader (`MARKS`) crumbles into blocks: in plain black it looked like boxes on the wall (the user).
- **Two threads in the same new code can crash the engine.** Drawing two maps at once did, 2026-12-25, probably because Godot fills in how to add or compare things the first time a line runs. So only one map is drawn at a time. The rare "null function" in the web build may be the same thing with bodies or sounds, which are made on many threads at the start.

## Files

| File | What it does |
|---|---|
| `game/bits.gd` | Blood, sparks, earth, fire and smoke: every burst in one mesh, moved by a shader. |
| `test/film.mjs` | Stages a moment and photographs it on the real graphics chip. |
