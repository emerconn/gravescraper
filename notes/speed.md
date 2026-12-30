---
paths:
  - "game/bits.gd"
  - "game/trail.gd"
  - "game/lines.gd"
  - "game/warmup.gd"
  - "export_presets.cfg"
  - "project.godot"
---

# Speed: how the game keeps 120 frames a second. Read this before you add an effect, a shader, or anything there are many of

The user wants 120 frames a second always, and as many as possible on screens with 240 (2026-12-28), without losing any of the look. How to measure is in [measuring](measuring.md).

## New effects and materials

- **Draw everything new once in `warmup.gd`**, behind the loading screen: new effects, materials, text sizes, and the display's materials too. The engine compiles a shader the first time a new combination of features is drawn: 10 to 200 ms, on a player's first evening 0.6 seconds.
- **Start materials from `Arena.plain()`.** Few different shaders keep the loading short.
- **`duplicate()` before changing** a mesh or material from `mesh_box`, `matte` or `glow` (`boxes.gd`): all three hand out shared meshes and materials.
- **Anything made of many boxes goes through `batch`** in `boxes.gd`, which draws thousands at once.
- **A new kind of light is a new shader for everything the light touches.** `warmup.gd` draws everything once under a `SpotLight3D` (the flashlight in `extras.gd` is the only one), with and without lamps. Do the same before adding another kind of light. Never add a second `DirectionalLight3D`: lightning and the KABOOM borrow the moon for that reason.
- **A canvas shader and a fog shader need the code before a material gets the shader:** `shader.code = ...` first, then `material.shader = shader`. Otherwise everything stays white, or the fog is fifty times too thick, without a word.
- **`DEPTH` in a shader is dear:** the shader is worked out in full for everything that stands behind something. Draw only the few points that need `DEPTH` that way.
- **`TIME` together with `discard`, or points moved by `TIME`,** makes the engine draw the shadows of every lamp in reach anew in every frame. Use a uniform that is only set while something moves (`now` in `paint.gd`).
- **What lies on the player's eyes** is drawn over all 7 million dots of the screen, not only the 2 million of the world, so that shader does no work for what isn't there.

## Heavy work in one step

- **Spread the work:** `later` in `arena.gd` gives heavy work a turn in a later step, `hurl` throws a crowd that way, `scatters` in `wounds.gd` tears bodies apart one after another, and `settle_in_turn` works out hit body parts in turns.
- **Never work out a floor's plan on the main thread while playing:** ask `Floors.is_drawn` first, which draws on another thread.
- **Never add to the body that all of a floor's walls share** (`patches` in `wreck.gd` is there for that), and make a new solid body for a wall only when half a lump is gone (`stood` in `holes.gd`).
- **Never make or paint a big picture in one go** (`DrawableTexture2D.setup`): `laid.gd` paints over old pictures, in strips.
- **Never build things from scratch while playing:** guns are built once and copied (`built`).
- **The display is painted in parts:** `paint` on a sheet about 30 times a second, `paint_glass` every frame for what moves with the view, and heart, veins and blood by shaders. At most five new watchers get a place in one frame (`hud.gd`).

## Other threads

- **`Gore.later(work, then)`** works something out on another thread, one job after another, and hands the result back a frame or so later (`deliver`). `redraw`, `shatter_piece` and `add_gib` use `Gore.later`, because one body coming apart needs up to thirty new meshes.
- **In `work`:** read only what nobody changes meanwhile (`snapshot`, `duplicate(true)`), and return plain data. Nodes and meshes are made in `then`.
- **What a piece is** (`cells`, `left`) changes at once, only the look lags.
- **On the main thread** do the same work through `Gore.alone`.
- **The mixer reads what the engine has freed** when the mixer rests for two frames (Godot 4.8; 2026-12-29): with 16 games on four cores 36 of 96 crashed, and none of 96 with the wait of `mixer_rests` (`arena.gd`).
- **Quitting freezes the game for good while work of low priority still waits in line** (Godot 4.8, #126038; 2026-12-29): for example shaders that are drawn for the first time. Two such pieces are enough on four processors. `line_ends` in `gore.gd` waits before `quit` (`arena.gd`), and so does `finish` of the tests. `add_task` without `true` is low priority.
- **The sounds have high priority, and two threads stay free** (`dispatch` in `sfx.gd`, 2026-12-29): low priority gets only a third of the threads. All sounds are there after 11 seconds instead of 21 with 4 threads, and after 6 instead of 11 with 8 (headless, on a busy computer).
- **The last step of the engine can hang as well**, after the game has done everything right (the user, 2026-12-29; the diary said `quit`). So on a Mac `quit` ends the process at once, and elsewhere a second process ends the game after ten seconds.
- **What a job shares with the main thread has a type everywhere** (`make` in `guns.gd`, `loose` in `gore.gd`): the list `BOTH` in `test_threads.gd` says which functions, and the suite `threads` reads each line.
- **Two threads must never run the same new code at once,** or the engine crashes: Godot fills in how to add or compare things the first time a line runs. `TOGETHER` in `gore.gd`, empty now, is for work that has to run on several threads, and the comment there says the rules.

## Lines of the 3D view (`lines.gd`)

- **1,200 lines** also on a sharper screen, unless the player chooses another number (`most`, [settings](settings.md)). When the screen gets fewer frames than the screen can show and the graphics chip is the reason (`BUSY`), the view gets a few lines fewer, down to 60% (`LEAST`), and the lines come back once all is well. So weaker computers run the game without a second, simpler look.
- **Count the frames that arrive, never the time of single frames:** with the screen's rhythm on, a frame with a physics step takes 12 ms and the next one 5, and the screen still gets all 120. The chip's time alone says nothing either: on a quiet screen the chip works slowly to save power.
- **Only while the player sees the game** (`is_seen`): few frames come while the player is in another app, and the picture was blurred afterwards (#55). On coming back all lines are there at once, and the first second doesn't count. Tried with the real focus, in a window and in full screen (2026-12-29): 1,200 lines and 120 frames a second right away.
- **Back up within seconds** (`SOON`, `CLIMBS`) when the chip has time to spare: once each step up waited for up to 20 seconds, and the picture stayed at 736 lines for two minutes after one heavy second, although the game ran at 120 with a chip that was half busy.
- **Never fewer lines for more than 120 frames** (`KEEPS`), or more than the limit the player has set: on a screen with 240 the view would sink to 720 lines in every fight.
- **Tried, and not worth the change** (2026-12-28): stretching 1,000 lines with FSR or Apple's own way saves 5 to 7%, because the stretching costs time as well.
- **`fixed`** keeps 1,200 lines while measuring and taking pictures. `ADAPTS=1 node test/film.mjs` measures as a player plays.

## Bursts and blood (`bits.gd`)

- **`burst` and `spray` are all drawn in one go,** and bits touch nothing. Change what `burst` returns right away, because the burst is thrown at the end of the frame. Never give a hit a particle node: there are dozens at once.
- **What a block is made of shows without being told** (`settle` and the shader): red and green blocks are wet and stretch, small glowing blocks are streaks, grey that rises and `shrinks` is smoke, orange that rises and shrinks `burns` from white through orange to black (`coal`). The coldest colour of the fire has some yellow, or embers look like blood.
- **All bursts share `MOST` places,** and the blood of a crowd pushes out what's older. Anything that has to last while many die is fed bit by bit, like `blaze` in `dart.gd`.
- **The boxes move along with the player** (`stay_near`), because the engine lights a mesh by the eight lamps nearest to the middle of the mesh's box.
- **Smoke has a separate mesh** with `PUFF` blocks to a place, because a thread of smoke is many times one block.
- **Big blocks shrink right before the player's eyes,** or one block is all the player sees of an explosion.
- **Blood and soot on surfaces** (`splat`) are flat, so `fit` makes big stains smaller until the stains stay on the surface underneath. Soot is the colour `SOOT`, which the shader (`MARKS`) crumbles into blocks: in plain black soot looked like boxes on the wall (the user).

## Ribbons (`trail.gd`, issue 86)

- **Behind blades in a swing, arrows, rockets and diving drones** (`Trail3D`, new in Godot 4.8): `Trail.behind` for what flies, `Trail.of_blade` for a blade, which notices by the blade's speed, as the holder sees the blade (`SWINGS`), that there is a swing. One shader for steel, fire and smoke, with the differences in `KINDS`.
- **A ribbon goes after a node, so friends need no message:** `mate.gd` hangs the same ribbons on a friend's axe, scythe, arrow, drone and rocket. Before that the drone and the arrow sent a streak to every friend for each step.
- **What flies gets the ribbon in `arena.game`,** never as a child, or the ribbon is gone with the rocket.
- **The ribbon turns with the way the ribbon goes** (`_process`): the engine makes a ribbon thin that goes where the node's top is, and a drone straight above had a thread behind.
- **A ribbon that stands still costs nothing,** a moving one a mesh of 31 kB each frame, however short the ribbon is (0.002 ms of the main thread, 0.06 ms to make a new one, measured in Docker). So nothing that comes by the dozen gets a ribbon: bullets keep the `tracer`.
- **Blocks vanish whole.** In the first version each block shrank, and the ribbon looked like a net.

## What the chip works on (2026-12-28, open fight, of 4.4 ms)

- **What is solid 1.7 ms, sorting the lamps into parts of the view 0.6, shadows 0.5, a first pass for depth 0.4, the display 0.4, the film's colours 0.35.** `PASSES=1 node test/film.mjs` says so for any scene.
- **Guesses were wrong again and again**, so build the roughest version of an idea first and measure that. Without any gain: a shorter way through `light()` in `paint.gd` for lamps that don't reach the dot (kept, because other chips may gain), a shorter list for lamps (`max_clustered_elements`), no first pass (`depth_prepass`), 1 to 4% for a player who throws no shadow and for a smaller picture of the moon's shadow.
- **Drawing shadows costs the main thread, not the chip**: 0.45 ms of each frame for some 1,100 draws in the open.

## Loading

- **The first start of a new app takes half a minute,** a later start 2.5 seconds, because shaders are prepared once.
- **The Windows app of a release has finished shaders inside** (`scripts/shaders/plugin.gd`, 2026-12-29): the app that starts in the check leaves the shaders behind (`test/windows.ps1`), and the release puts the shaders into `res://.godot/shader_cache`, where the engine looks second. The names come from the engine's version and the text of the shader, not from the chip. Without the files, or after a change, the app prepares the missing shaders as before. On GitHub's Windows (4 cores, no chip) the game was loaded 57 seconds after the first start instead of 70, as fast as after a later start. The app is 11 MB bigger, 8 MB of that in the download.
- **Not on Linux and Mac:** Linux gained 6 of 83 seconds, and would need one more machine in every check. A Mac gained nothing until the scripts start (57 seconds both ways): the files hold only Metal's text, and Apple's own translation takes the time. GitHub's Macs crash while drawing the game.
- **Godot's own shader baker** needs a real renderer while building, so not `--headless`, and never finds the shaders that are texts in our scripts.
- **What keeps loading short:** letters are made before the letters are drawn (`make_letters`), zombies and sounds are made on other threads, and the first floor is dressed before anyone sees the floor.

## Files

| File | What the file does |
|---|---|
| `game/lines.gd` | How many lines the 3D view is drawn with: fewer for a moment when frames come late. |
| `game/bits.gd` | Blood, sparks, earth, fire and smoke: every burst in one mesh, moved by a shader. |
| `game/trail.gd` | The ribbon of blocks behind a blade, an arrow, a rocket or a drone. |
| `game/warmup.gd` | What happens before the first picture: the black cover with the game's name, and everything there is, drawn once behind the cover. |
