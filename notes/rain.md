---
paths:
  - "game/rain.gd"
---

# Rain: every drop ends where the drop hits

Rain, snow, ash and embers. The user (2026-12-28) wants drops that hit the floor "immersive and realistic" in the look of blocks: falling drops with depth and wind, splashes, rings in puddles, wet things. How strong the rain is comes from the weather in `city.gd` ([outside](outside.md)), the wind from [wind](wind.md).

## Files

| File | What the file does |
|---|---|
| `game/rain.gd` | Everything that falls from the sky, and where the drops land. |
| `game/paint.gd` | Rings in puddles (`rings`), and everything under the sky that gets wet (`soaked`), by the shared numbers `rain`. |

## How the rain works

- **The engine's own particles** (`GPUParticles3D`): one draw for all drops, and nothing on the main thread but some ten numbers in a frame. The shader `FALLS` moves the drops, `DROP` draws a drop as three blocks, and after the hit as seven blocks that fly apart.
- **Where a drop lands** (`field`, a `GPUParticlesCollisionHeightField3D`): the engine draws how high everything lies, seen from above, as the engine draws the shadow of a lamp. Each drop asks that picture, so nobody has to tell the rain about roofs, crates, walls, the next floor or enemies. A drop that is far below the picture's surface has hit the side of something low (an enemy, a crate, a parapet), or was blown in under a roof, and is gone there without a splash.
- **The engine's numbers for a hit have a minus** (`COLLISION_NORMAL`, `COLLISION_DEPTH` from a height field): a flat floor faces down, and the depth is below 0. Taken as written, every drop that hit was moved far under the floor, and no splash was ever seen. The engine doesn't turn the normal along with the field either, so the field stays upright.
- **The picture is drawn every `FRESH` seconds**, because enemies walk. Rarer pictures bring nothing: once a second instead of ten times, at the stairs of a cleared floor, gave 136 frames a second instead of 135 (2026-12-29).
- **Drops begin at heights spread over 8 m** (`high` in `FALLS`): from the same height all drops hit at the same time, and the rain beat like waves for a minute (hits between 113 and 3,123 within two seconds, now between 775 and 1,664). No single picture shows that. Count over some seconds. When the rain starts, the drops are spread over a whole round, the time of the splash too (`RESTART`), or the hits come in waves for some seconds after each change of floor.
- **No two hits are alike** (`what` in `DROP`; the user: "way too perfect, needs variation"): a tick, an uneven crown, a column with a bead that tears off, or now and then a fat one. Size, number, angle, height, thickness and how long all differ from drop to drop, and the wind pushes the splash over.
- **`pours` in `city.gd` says how much rain falls right now**, and everything that falling rain does asks `pours`: drops, rings, drips, the gun, the glass of the iron coffin, the sound. The weather (`now.rain`) goes on while the ash of a KABOOM falls instead of the drops, and the rings once went on without any rain (the user). Only what is wet asks the weather.
- **Gusts** (`gusts`): rain, snow and ash take the same gusts as the cloth on the walls (`gusts.gdshaderinc`, [wind](wind.md)), so the rain slants harder where the front has just come by. Each drop keeps the drop's own way in `TRANSFORM[0]`, and `DROP` lays the blocks along that way.
- **An explosion pushes the rain** (`blast`, `blasts` in `FALLS`; the user picked that from issue 86): a front runs out at `FRONT`, throws every drop outwards and up (`THROWS`), and in the fire there is no drop at all. Each drop remembers the drop's own push (`USERDATA1.yzw`), so nothing runs on the main thread but four places.
- **Right before the eyes** (nearer than 3 m) falling drops get thin and pale, and from 1.4 m on there are none: a drop there was a bar as thick as a finger, right across the enemies. Splashes stay.
- **What is in the air falls to the end** (`lingers` in `rain.gd`; the user, 2026-12-31: "all of the snow just disappear"): when the weather changes, nothing new falls, but the last flakes need up to 20 seconds. Before, all flakes in the air were gone at once.
- **Flakes are 4 to 8 cm big.** At half the size nobody noticed the snow. Ash and embers are smaller, because embers also float inside, before letters.
- **What the rain costs** (2026-12-29, storm on an empty floor, all in one app): 0.45 ms of the chip, 0.2 for wet things and rings, 0.25 for the drops. A height picture is some 280 draws.
- **Gaps and glass** (`roof`, the layer `ONLY_RAIN`): grating has gaps, and the picture leaves out everything see-through, so walkways and ceilings get plates that only the rain sees. When a panel of a ceiling goes, `leaks` in `shell.gd` takes the plate away. Everything new with gaps or of glass that should keep the rain off needs such plates.
- **Not in the pictures for the puddles** ([reflections](reflections.md)): the rain is on the layer `SEEN`.

## Wet things (paint.gd)

- **`rain`** (shared numbers): how much falls now, a clock, and how wet everything is. The clock is there because no shader with `discard` may ask for `TIME` ([light](light.md)).
- **Only under the open sky**: `soaked` asks the picture of bounced light how much of the sky a place sees. That picture knows ceilings and walkways, but not the next floor overhead. So `roofed` dries everything below that floor in two and a half seconds, or coffins and the Black Forge come up wet under a roof.
- **Rings** (`rings` in `paint.gd`) all differ in size, speed, strength and shape, and break up on the way out, because perfect double circles looked made by a machine (the user). Rings are made of blocks of 3 cm, only in puddles, and lean the water, so the reflected lamps break up. The rings don't belong to single drops, and nobody can tell. A ring has a little light of the ring's own (`glint`), as the drops have: without that light the rings were dark on dark, and nobody saw the rings.

## Pictures

- **For frames in a row never use `shot`**: each picture freezes the game with very short frames, all drops start anew, and from the second picture on the splashes are missing. Switch `render_loop_enabled` off, call `force_draw(false, 1.0 / 60)` after each `physics_frame`, and save the picture of the viewport.
- **A picture needs rain that has fallen and then stands still** (`freezes` in `film.mjs`): the drops are moved by drawing, so 90 frames go by first. Then `speed_scale` is 0, because the engine starts all particles anew in a frame too short to change the particles' age, and `shot` freezes the game with such frames. For a while every picture showed rain that never hit anything, while the rain in the game was right.
- **The rain goes on in a pause and follows whichever camera looks** (`_process`), or no rain falls into the grave with the menu. `city.gd` only says what the weather is (`step`).

`--fight=rain_blast,rain_deck` checks water on the gun, stone, crates and steel. The sound samples nearby cells and uses the nearest edges from `drips`. At the blast front the patter drops for half a second, then the drops hit together. Ash, a roof and hiding the gun also stop the gun taps.
