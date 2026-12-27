---
paths:
  - "game/light.gdshaderinc"
  - "game/dressing.gd"
  - "game/film.gd"
  - "game/city.gd"
---

# Light: lamps and shadows. Read this before you add a light

How colours come out is in [outside](outside.md), and why every shader ends with `to_light` in [surfaces](surfaces.md).

- **What the user wants** (2026-12-27): lamps, candles, church windows, neon and fire light the room, stop at walls and throw the crowd's shadows. Corners are truly dark, so the player is afraid of dark corners. Glowing eyes stay visible in the dark. The game stays made of hard little blocks, never realistic. A crowded fight stays under 8.3 ms a frame at 1728x1080x2.
- **Every lamp throws shadows without being told**: `stop_at_walls` in `arena.gd` hears of every new light, and `shade` gives shadows to each light that reaches further than 4.5 m. Shadows fade out from 16 m on. What shines from the player's own eyes or gun is in the group `bare` and throws none: the player would never see the shadow (the user: no shadows from the player's own muzzle flash). A light with a separate `light_cull_mask` (`sheen`) throws none either.
- **What glows never throws a shadow** (`mesh_box`), or a lamp would stand in the lamp's own light.
- **What glows in the scenery lights the room** (`shines` in `dressing.gd`): torches, candles, neon, grates, the dance floor. The small lights are in the group `candles`: `rush.gd` lets every small light go down with the lamps, and there are none on a floor the player comes back to in the dark. Of the same colour there is only one light within a few metres, because each light costs wherever the light reaches: 136 window lights took 3.7 ms, 32 take 1. Small lights fade out from 20 m on, and the shadows of small lights from 9 m on.
- **A church window** is a spotlight whose picture is the window's own panes (`picture`), so blocks of colour lie on the floor and slide over every zombie that walks through. There are eight kinds of windows (`stained`).
- **What shadows cost**: 1 to 1.5 ms of the chip and 0.5 ms of the main thread in a crowd. The engine draws a lamp's shadows again whenever anything moves within the lamp's reach, and each piece of a body is a separate draw, so the number of lamps near a crowd decides. Measured: a close fight 219 FPS, the church 166, the rig 253, an explosion 245.

## Files

| File | What the file does |
|---|---|
| `game/light.gdshaderinc` | Colours as on the screen into light, and back. In every shader. |
