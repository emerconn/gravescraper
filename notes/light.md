---
paths:
  - "game/bounce.gd"
  - "game/around.gdshaderinc"
  - "game/light.gdshaderinc"
  - "game/dressing.gd"
  - "game/shade.gd"
---

# Light: lamps, shadows and bounce. Read this before you add a light

Lamps light the room, stop at walls and throw the crowd's shadows, and corners stay truly dark. How colours come out is in [colours](colours.md), why every shader ends with `to_light` in [surfaces](surfaces.md), fog in [wind](wind.md), puddles in [mirrors](mirrors.md).

## Files

| File | What the file does |
|---|---|
| `game/bounce.gd` | Light that bounces off floors and walls, corners that no light reaches, and which lamps needn't be drawn. |
| `game/around.gdshaderinc` | The bounced light, for every shader of whatever stands or lies on a floor. |
| `game/light.gdshaderinc` | Colours as on the screen into light, and back. In every shader. |
| `game/shade.gd` | The shadow of a body that stands there and never stands quite still: the player, the dead man with the gun, the enemies in the hole of the stairs. |
| `game/dressing.gd` | What glows in the scenery and lights the room (`shines`, `light`, `picture`). The rest is in [plans](plans.md). |

## What the user wants

- **The user, 2026-12-27**: lamps, candles, church windows, neon and fire light the room, stop at walls and throw the crowd's shadows. Corners are truly dark, so the player is afraid of dark corners. Glowing eyes stay visible in the dark. The game stays made of hard little blocks, never realistic. A crowded fight stays under 8.3 ms a frame at 1728x1080x2.

## The rules here

- **Every shader of whatever stands or lies on a floor** ends with `IRRADIANCE = from_all_sides(...)` (`around.gdshaderinc`). `paint.gd` and `clots.gd` add that light without the engine ([mirrors](mirrors.md)). A shader without that line is too bright in every room: the stains on the walls and the landed blood were, and seemed to float.
- **No shader says both `TIME` and `discard`** in `fragment()`, or moves `VERTEX` by `TIME`: a lamp then draws all shadows again in every frame, even when nothing moves. One bullet hole in a wall did that to every lamp around (2026-12-28). Use a uniform that is only set while something moves (`now` in `paint.gd`), and tell the lamps when something has changed (`shows` in `holes.gd`).
- **A new kind of light** (a first spotlight, say) is a new shader for everything the light touches: see [speed](speed.md).

## Lamps and shadows

- **Every lamp throws shadows without being told**: `stop_at_walls` in `arena.gd` hears of every new light, and `shade` gives shadows to each light that reaches further than 4.5 m. Shadows fade out from 11 m on.
- **What shines from the player's own eyes or gun** is in the group `bare` and throws no shadow: the player would never see the shadow (the user: no shadows from the player's own muzzle flash). A light with a separate `light_cull_mask` (`sheen`) throws none either.
- **What glows never throws a shadow** (`mesh_box` in `boxes.gd`), or a lamp would stand in the lamp's own light.
- **What shadows cost**: 1 to 1.5 ms of the chip and 0.5 ms of the main thread in a crowd. The engine draws a lamp's shadows again whenever anything moves within the lamp's reach, and each piece of a body is a separate draw, so the number of lamps near a crowd decides.
- **All shadows share one picture** with a fixed number of places (`atlas_size`, `atlas_quadrant_..._subdiv` in `project.godot`). When more lamps want a place than there are, the lamps push each other out in every frame and draw all shadows anew, even when nothing moves: 13,000 draws instead of 600 in the cleared club (#58). So the picture has 4,096 dots and 64 places of the same size. With places of different sizes near lamps kept asking for a bigger place, and the club was 10 to 20% slower.
- **Whatever moves all the time and throws a shadow** makes every lamp in reach draw all shadows in every frame. So what only floats, turns or glows throws none (`shadeless` in `boxes.gd`, and `drawn` for what glows), no `CPUParticles3D` does (the sparks of a grate kept four lamps busy, even without a spark), and what stands still never hangs on something that turns (the ground around the kneeling dead man in `offer.gd`). Setting the same place again counts as moving. The same goes for a lamp that moves: the lantern of the dead man and the lamps of a fire go in small steps.
- **The player's own breath was the dearest of all** (2026-12-29): arms and gun sway by millimetres, so all lamps around the player drew 2,400 to 4,500 shadows in every frame of a cleared floor, and up to 7,700 with blood and bodies about. Now twins that nobody sees throw the shadow (`shade.gd`) and only follow once a piece has moved a centimetre, and never more often than the game steps. A body that stands still for long and sways gets a `Shade`, too. An enemy who fights needs none. Bodies that sink into the floor throw none (`rot_away` in `deaths.gd`): some 15 seconds after a fight a whole crowd sinks at once.
- **All that sways or creeps moves the shadow on one beat** (`beats` in `shade.gd`, ten times a second). Bodies in the hole, the bell in the wind, the lantern and a fire each moved at another moment, so the same place ran at 113 frames in one run and at 160 in the next. A new thing that sways gets a `Shade`, a lamp that creeps asks `Shade.beats()`. What moves far (`SOON`) doesn't wait.
- **The lamps of coffins and stands throw no shadow** (`light` in `shop.gd`): eleven lamps round the foot of the stairs cost 1.5 ms of the chip, more than a fire of 22 cells (0.6 ms), and the pictures look the same.
- **`shadow_caster_mask` doesn't help**: a lamp that leaves out the player's shadow draws all other shadows anew all the same when the player moves.
- **To count**: `RenderingServer.viewport_get_render_info(view, VIEWPORT_RENDER_INFO_TYPE_SHADOW, ...DRAW_CALLS_IN_FRAME)`. Some hundred is quiet, thousands mean that something keeps the lamps busy.
- **Tried, and too ugly**: shadows in two halves instead of six sides (`SHADOW_DUAL_PARABOLOID`) save 0.4 ms, but bend the edges of walls, and light leaks into black corners. Shadows that end at 8 m instead of 11 m save only 0.1 to 0.2 ms.

## What glows in the scenery

- **Torches, candles, neon, grates, the dance floor** light the room (`shines` in `dressing.gd`). Of the same colour there is only one light within a few metres, because each light costs wherever the light reaches: 136 window lights took 3.7 ms, 32 take 1.
- **The group `candles`** holds all small lights: `rush.gd` lets every small light go down with the lamps, `clings.gd` takes the light away with the wall or the ceiling, and there are none on a floor the player comes back to in the dark.
- **Small lights fade out** from 20 m on (church windows from 13 m on), and the shadows of small lights from 4 m on (church windows from 7 m on, `shade` in `arena.gd`). Two small lights of different colours stand at least `APART` from each other. Both together gave the cleared club 30 to 50 more frames a second. When two colours meet, the place decides which colour shines (`shines`): while the first colour always won, no orange tube in the club lit the wall, the gun or the ceiling.
- **A church window** is a spotlight whose picture is the window's own panes (`picture`), so blocks of colour lie on the floor and slide over every zombie that walks through. There are eight kinds of windows (`stained`).

## Lamps that light nothing in sight (`hides` in bounce.gd)

- **Indoors such a lamp isn't drawn**: in a church more than half of the lamps, which saves 0.7 ms of the chip and 0.8 ms of a frame in a fight. In the open nothing is saved, because nearly every lamp lights something in sight.
- **How**: another thread works out for each cell with a lamp, and for the cells around the player's eyes, which cells can be seen from there (`looks_from`). A lamp is drawn if one cell is in both. In doubt a lamp is drawn: outdoors, above and below the floor, and once the roof is gone.
- **When walls and doors change** (`due`): every 0.3 s, and at once when a door opens or a wall falls, or the player would look through the open door into a room without light. A wall counts as open once eight blocks of the wall are gone, so in a long fight that breaks half the building the gain gets small.
- **The lamps upstairs** (`hides_upstairs`): the floor that hangs over the player lies between the lamps up there and everything the player sees, so only the lamps beside the hole over the stairs are drawn, and all of the lamps on the way up. The lamps beside the hole fade softly from `LOOKS_UP` metres on. Switched on at 13 m from the hole, the light popped on while the player walked towards the stairs, and from further away the tubes up there glowed and lit nothing. Big lamps count only up to three quarters of the reach from the hole: a lamp at the end of the reach lit next to nothing and cost 9% of the chip over the coffins. What is left costs about 2% of the chip (2026-12-29, both ways in turns in one app). Leaving out the lamps' shadow or fog saves nothing.
- **After a death every lamp is drawn** (`all_shine`), because the player's eyes fly through the building.
- **`hides` uses `layers`**, never `visible`, because light that bounces must still count lamps out of sight.
- **Light without a shadow goes through walls** (candles, small lights far away) and counts wherever the light reaches. Without that rule light on a floor and a ceiling went missing around corners.
- **Known loss**: the glow through the narrow gap between two tanks of the boilers, because for `looks_from` a wall has no gaps. And a big lamp in another room no longer lights a wall from behind when the player is too far away for that lamp's shadows.
- **To check**: the same place with and without `layers`, everything standing still (`Engine.time_scale`), and `compute_image_metrics`. Two pictures of the same place differ by 1 or 2 of 255.

## Light bounces, and corners stay dark (bounce.gd)

- **The picture**: the player's floor from above, a dot for every half metre, says how much light comes from the floor and the walls around that dot, and how much of the sky the dot sees. A room without a lamp is black, and only eyes and lamps can be seen there.
- **Worked out anew in every step** (0.2 ms a frame in a church), from the plan of the floor (walls, shut doors, ceiling) and the 48 nearest lamps, so a door that breaks, a hole in the ceiling, a shot and an explosion light the room at once. Half of the work in each step saves half of that, but the light of a shot comes too late.
- **The picture knows no height**: the light at a dot is the same for the floor, the wall and the ceiling, only the sky counts less for what looks down. A crate stops no light.
- **Numbers**: a shot counts `SHOT` times, or nobody would notice the light. `GIVES` is how much the floor gives back; with 0.55 the church was white. A church window counts only with `PANES` of the window's strength, because the window's picture lets so little through.
- **`picture` is always the same texture**: a new texture for all shaders (`global_shader_parameter_set`) makes the engine go through every material.
- **Not the engine's own bounce**: SDFGI looks right and costs 0.7 to 1.4 ms, but looks at walls again only after the player has walked far, so new floors, broken doors and smashed crates stayed in the light. SSIL did next to nothing.

## What the light costs

- **In the church, the dearest place** (chip, at 1728x1080x2, 5.2 ms in all): lamps 1.1 ms, church windows 1.0, shadows 0.8, fog 0.2, glow 0.2.
- **Edges**: without the smoother edges (`msaa_3d`) the chip needs 0.45 to 0.6 ms less, but the game is made of hard edges. SMAA in place of MSAA saves only 0.2 ms, too little to risk the look (nobody has compared the pictures).
- **Glow and frames**: a smoother glow (`glow/upscale_mode`) costs 0.4 ms and looks the same. `frame_queue_size` 3 lets the chip and the scripts work at the same time.
