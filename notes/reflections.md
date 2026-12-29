---
paths:
  - "game/reflections.gd"
  - "game/seen.gdshaderinc"
---

# Reflections: puddles, fresh blood, wet steel and polished floors

Everything reflected is really there (the user, 2026-12-27: the reflection "isnt even what's really being reflected, just some random graphic"). Never make up what a reflection shows: a few lines in the shader once made up lit windows for wherever the look bounced off to, also under a steel roof.

## Files

| File | What the file does |
|---|---|
| `game/reflections.gd` | The two pictures that puddles, blood and steel reflect, and the small camera that looks all around. |
| `game/seen.gdshaderinc` | How a spot looks into the two pictures, and how much of the light the spot throws back. For every shader of something that shines. |

## Two pictures

- **What the player sees at the same moment** (`seen`: lamps, zombies, eyes, muzzle flashes): a copy of the last frame, 960 by 600 dots, with how far away each dot is. `reflected` follows the line of sight through the copy, step by step.
- **Everything beyond the edge of the view** (`beyond`: the towers with the real windows, the steel overhead, the walls): six pictures from where the player is, one side in each frame, `SIDE` dots wide. New pictures come when the player has walked `WALKED` metres and every `EVERY` seconds, so lamps that go out and a burning city show up.
- **Enemies and what the player holds are left out of the six pictures** (`cull_mask`), or both would stand still in every puddle.
- **The engine's camera numbers are turned already** (`get_cam_projection`): upside down, and the depth goes from 1 to 0. With the numbers from the handbook every distance came out as 0, and no puddle reflected anything, and only a look at the picture showed that.
- **Whatever else works on the finished picture** goes through `works` in `reflections.gd`: the photographs, and last the limit for flashes ([settings](settings.md)). The engine has one list for all.

## Where the world reflects (paint.gd)

- **Only what is smooth looks into the pictures** (`dull` in `seen.gdshaderinc`): floors smoother than 0.7, everything else smoother than 0.4. Whatever is duller gets a grey of the light around (`air`). Dull walls and ceilings used to look into the pictures too, and flickered when the view moved, while the pictures with and without looked the same (#56).
- **On a floor the whole block reflects one thing** (`off_middle`, `leans` in `paint.gd`): the look starts in the middle of the block, with the slope of the block. When each dot looked alone, blocks reflected half a lamp with ragged edges, and on the edge between two blocks, where the slopes mix, ran rows of bright dots.
- **Only what lies flat reflects well**, so in a puddle and in deep blood the slopes of the stones go (`slope`). `reflects` in `paint.gd` says where.
- **Floors take finer steps** (`calm`), so that a small lamp far away glints on a wet floor, and show the slope of every block. On a wall or a ceiling the slopes count little, or the ceiling glitters.
- **What is rather dull reflects softly** (`matt`): less slope, and an average of some dots.
- **More than water really would**: `SPECULAR` goes up where `reflects` is 1, or nobody would see the picture on a dark floor.
- **No shine of the lamp on top** (`light()` in `paint.gd`): the lamp is reflected already, and with the engine's shine each lamp was a white ball on the floor.
- **A white ball with a black dot in the middle** is one dot of the picture that is no number: the glow spreads the dot over everything around. In a shader that comes from `pow` of a number under 0 (`1.0 - dot(...)`, when rounding makes the `dot` a hair more than 1), from `normalize` of nothing, or from dividing by 0. So `clamp` first.

## Why not the engine's own reflections (2026-12-28)

- **The engine works for every dot**, also for dry stone. The engine's reflections in the picture (`ssr_enabled`) took 0.7 ms, and the reflection probe 0.2 ms in the open and 0.4 in the church. Our own cost next to nothing where nothing shines: 6 to 15% more frames in the four fights of `moments.gd`, and lamps glint on wet floors.
- **So `paint.gd` says `ambient_light_disabled`** and adds the light from all sides without the engine (`air_light`, set in `reflections.gd` in every frame). Landed blood (`clots.gd`) does the same.
- **The price of that for blood**: in the shade of a bright room landed blood is a little redder than before, because the old grey came from the whole room. The user wants blood to be the strongest red, so the change stayed. A little grey (`GREY`) stands for what even the roughest thing reflects, or the film takes dried blood for fresh blood.
