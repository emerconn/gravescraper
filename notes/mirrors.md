---
paths:
  - "game/mirror.gd"
---

# Mirrors: puddles, fresh blood, wet steel and polished floors

Everything mirrored is really there (the user, 2026-12-27: the reflection "isnt even what's really being reflected, just some random graphic"). Never make up what a mirror shows: a few lines in the shader once made up lit windows for wherever the look bounced off to, also under a steel roof.

## Files

| File | What the file does |
|---|---|
| `game/mirror.gd` | The picture that puddles, blood and steel mirror, taken from where the player is. |

## Two things together

- **What the player sees at the same moment** (lamps, candles, zombies, eyes, muzzle flashes) comes from the engine's own mirrors (`ssr_enabled` in `arena.gd`), drawn at half size.
- **Everything outside the picture** (the towers with the real windows, the steel overhead, the walls) comes from `mirror.gd`, one of the engine's reflection probes: a picture in all six directions from where the player is, 256 dots wide (`reflection_size` in `project.godot`), one direction in each frame.
- **A new picture** comes when the player has walked 4 m (`WALKED`) and every 3 seconds (`EVERY`), so lamps that go out and a burning city show up. A probe that hasn't moved takes no new picture, so `step` moves the probe by a centimetre.
- **Enemies and what the player holds are left out** (`cull_mask`), or both would stand still in every puddle. The gun's steel mirrors the same picture.

## Where the world mirrors (paint.gd)

- **Only what lies flat mirrors well**, so in a puddle and in deep blood the slopes of the stones go (`slope`). `mirrors` in `paint.gd` says where.
- **More than water really would**: `SPECULAR` goes up where `mirrors` is 1, or nobody would see the picture on a dark floor.
- **No shine of the lamp on top** (`light()` in `paint.gd`): the lamp is mirrored already, and with the engine's shine each lamp was a white ball on the floor.
- **A white ball with a black dot in the middle** is one dot of the picture that is no number: the glow spreads the dot over everything around. In a shader that comes from `pow` of a number under 0 (`1.0 - dot(...)`, when rounding makes the `dot` a hair more than 1), from `normalize` of nothing, or from dividing by 0. So `clamp` first.

## What mirroring costs (2026-12-28)

- **The engine's own mirrors** take 0.6 to 0.7 ms, and half as many steps (`ssr_max_steps`) save nothing.
- **The picture from `mirror.gd`** costs 0.25 ms in the open and up to 0.5 in the church, all the time and not when a new picture is taken: every dot of the floor, the walls and the bodies asks for the picture, however rough the dot is. A probe without strength costs the same, and only what lies outside the probe's box asks for nothing.
- **What mirrors nothing can leave all of that out**: with `ambient_light_disabled` the shader adds the light from all sides without the engine (`air` in `clots.gd`). That saved a quarter of what landed blood costs, 0.2 ms in a fight.
- **The price of that**: in the shade of a bright room such blood is a little redder than before, because the old grey came from the whole room. The user wants blood to be the strongest red, so the change stayed. A little grey (`GREY`) stands for what even the roughest thing mirrors, or the film takes dried blood for fresh blood.
