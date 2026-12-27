---
paths:
  - "game/light.gdshaderinc"
  - "game/mist.gd"
  - "game/bounce.gd"
  - "game/dressing.gd"
  - "game/film.gd"
  - "game/city.gd"
---

# Light: lamps, shadows, bounce and fog. Read this before you add a light

How colours come out is in [outside](outside.md), and why every shader ends with `to_light` in [surfaces](surfaces.md).

- **What the user wants** (2026-12-27): lamps, candles, church windows, neon and fire light the room, stop at walls and throw the crowd's shadows. Corners are truly dark, so the player is afraid of dark corners. Glowing eyes stay visible in the dark. The game stays made of hard little blocks, never realistic. A crowded fight stays under 8.3 ms a frame at 1728x1080x2.
- **Every lamp throws shadows without being told**: `stop_at_walls` in `arena.gd` hears of every new light, and `shade` gives shadows to each light that reaches further than 4.5 m. Shadows fade out from 11 m on. What shines from the player's own eyes or gun is in the group `bare` and throws none: the player would never see the shadow (the user: no shadows from the player's own muzzle flash). A light with a separate `light_cull_mask` (`sheen`) throws none either.
- **What glows never throws a shadow** (`mesh_box`), or a lamp would stand in the lamp's own light.
- **What glows in the scenery lights the room** (`shines` in `dressing.gd`): torches, candles, neon, grates, the dance floor. The small lights are in the group `candles`: `rush.gd` lets every small light go down with the lamps, and there are none on a floor the player comes back to in the dark. Of the same colour there is only one light within a few metres, because each light costs wherever the light reaches: 136 window lights took 3.7 ms, 32 take 1. Small lights fade out from 20 m on (church windows from 13 m on), and the shadows of small lights from 7 m on.
- **A church window** is a spotlight whose picture is the window's own panes (`picture`), so blocks of colour lie on the floor and slide over every zombie that walks through. There are eight kinds of windows (`stained`).
- **What shadows cost**: 1 to 1.5 ms of the chip and 0.5 ms of the main thread in a crowd. The engine draws a lamp's shadows again whenever anything moves within the lamp's reach, and each piece of a body is a separate draw, so the number of lamps near a crowd decides. All shadows share one picture of 2,048 dots (`atlas_size` in `project.godot`): 4,096 costs more and looks the same.
- **What mirrors**: puddles, fresh blood, wet steel and polished floors. Two things together:
  - What the player sees anyway (lamps, zombies, eyes, muzzle flashes) comes from the engine's own mirrors (`ssr_enabled` in `arena.gd`), drawn at half size.
  - The city stands too far away and mostly outside the picture, so `skyline` in `paint.gd` works out towers and lit windows for the direction the player's look bounces off to. The windows are blocks like all other blocks, and low over the horizon there are none, because the parapet stands there. `city.gd` says how much of the city there is to mirror (`mirrored`, a number all shaders share): nothing in a room, nothing after a KABOOM took the city's power, and the red of the fires while the city burns. The gun mirrors the same city.
  - Only what lies flat mirrors well, so in a puddle and in deep blood the stones' slopes go (`slope`). With slopes the mirrored windows were a handful of glitter.
- **What the light costs in the church, the dearest place** (chip, at 1728x1080x2, 5.7 ms in all): lamps 1.1 ms, church windows 1.1, mirrors 0.7, shadows 1.0, fog 0.2, glow 0.2. Turning off the smoother edges saves nothing. A smoother glow (`glow/upscale_mode`) costs 0.4 ms and looks the same. `frame_queue_size` 3 lets the chip and the scripts work at the same time.
- **Light bounces, and corners stay dark** (`bounce.gd`): a picture of the player's floor from above, a dot for every half metre, says how much light comes from the floor and the walls around that dot, and how much of the sky the dot sees. The chip works the picture out anew in every step, from the plan of the floor (walls, shut doors, ceiling) and the 48 nearest lamps, so a door that breaks, a hole in the ceiling, a shot and an explosion light the room at once. `paint.gd` adds the light to everything solid, bodies too (`IRRADIANCE`), and takes away the air's own light where no sky is. So a room without a lamp is black, and only eyes and lamps can be seen there.
  - Tried first, as the engine has bounce already: SDFGI looks right and costs 0.7 to 1.4 ms, but looks at walls again only after the player has walked far. New floors, broken doors and smashed crates stayed in the light, and a fresh look at everything is a hitch. SSIL (bounce from what the player sees) did next to nothing.
  - The picture knows no height: the light at a dot is the same for the floor, the wall and the ceiling, only the sky counts less for what looks down. A crate stops no light.
  - A shot counts `SHOT` times, or nobody would notice the light. `GIVES` is how much the floor gives back. With 0.55 the church was white. A church window counts only with `PANES` of the window's strength, because the window's picture lets so little through.
  - `picture` is always the same texture: a new texture for all shaders (`global_shader_parameter_set`) makes the engine go through every material.
- **Fog is one thing for near and far**, and all of the fog takes the light of every lamp. The haze over the city's first 64 metres is `volumetric_fog_density` and `volumetric_fog_emission` in `city.gd` (`through_air` in `kaboom.gd` goes on from there), so the skyline stands in the same air as the floor. `mist.gd` adds what is on this floor only: thicker air in rooms (`AIRS`, by theme), so a lamp has a glow, a zombie before a lamp is a black shape, and moonlight falls through every hole in shafts, and mist that lies on the floor. Every body pushes the mist aside and leaves a wake, a blast sweeps the mist away for some seconds (`sweep`), rain beats the mist down, and a KABOOM blows all of the mist away.
  - All fog together costs 0.1 to 0.2 ms.
  - Blood in the air has no fog (`fog_disabled` in `bits.gd` and `gush.gd`): with a golden haze in front the film takes blood for rust.
  - Fog knows nothing of a light's picture, so a church window's light counts next to nothing in the fog.
  - The moon counts six times in clear air (`light_volumetric_fog_energy`), and less the thicker the haze is, or the haze is a white wall.
  - A picture run has to draw some 60 frames before each picture (`shot` in `film.mjs`), because the engine smooths fog over many frames.

## Files

| File | What the file does |
|---|---|
| `game/mist.gd` | The air on the player's floor, and the mist that bodies and blasts push aside. |
| `game/bounce.gd` | Light that bounces off floors and walls, and corners that no light reaches. |
| `game/light.gdshaderinc` | Colours as on the screen into light, and back. In every shader. |
