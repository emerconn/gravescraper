---
paths:
  - "game/disco.gd"
  - "game/disco.gdshaderinc"
---

# Mirror balls: the turning balls of the nightclub, and the squares of light

The user, 2026-12-29: "the disco ball on the ceiling on the neon floor should be lit and rotating and looking immersive". Before, the ball was three grey cubes that hung still. Lamps in general are in [light](light.md), the ceiling in [inside](inside.md).

## Files

| File | What the file does |
|---|---|
| `game/disco.gd` | Where the balls hang, how a ball turns, goes dark, is shot and falls. |
| `game/disco.gdshaderinc` | Which tile throws the light of which lamp where: the squares on walls, floor and enemies, and the flash of a tile. For `paint.gd` and the rays. |

## The light

- **The lamp in the ball never moves**, so no shadow is drawn anew while the ball turns ([light](light.md)). The lamp is an ordinary `OmniLight3D` with shadows, weak for every shader but `paint.gd`. There `light()` knows the ball by `SPECULAR_AMOUNT` (`light_specular` 8, 9 or 10, which no other lamp has) and works out the squares (`thrown`). A turning lamp with a picture (`light_projector`) would draw all shadows in reach in every frame, and the squares would be as blurred as the picture.
- **Enemies throw no shadow in that light** (`shadow_caster_mask`): each enemy who moved made the chip draw all six sides anew, 1,600 draw calls instead of 320.
- **What the ball costs** (2026-12-29, at 1728x1080x2, tower 349161, floor 6 with six walkers): the chip 5.4 ms instead of 4.5, 179 frames a second instead of 217. Nothing on floors without a ball.
- **The squares are true:** the shader looks for the tile that faces half way between lamp and spot, as a real mirror throws light. So squares of the three colours cross each other, move twice as fast as the ball, grow with the distance, and stop with the ball. Tiles that have fallen off throw no light.
- **The same numbers in two files:** `RINGS`, `ROUND`, `LAMPS` and the number of a tile (`id`) stand in both files. Where the numbers differ, rays end beside the squares.
- **No variable in `disco.gdshaderinc` may have the name of a uniform or varying in `paint.gd`**: the uniform wins without a word. With a variable `wide` every square was 1,024 metres wide, and the whole room was pink.
- **`mirrors`** (a global uniform, one matrix) says where each ball is and how far the ball has turned. Set once a frame, and only on the floor where the player is.
- **Black lacquer gives no light back**, so a small part of each square is added without the colour of the wall (`SPECULAR_LIGHT` in `light()`).
- **The haze** knows nothing of the squares, so the rays are thin ribbons in one mesh (`ribbons`), moved in the vertex shader.

## The ball

- **One to three balls on every nightclub floor** (`spots`): over the widest open places, `APART` cells from each other. Neither lamps of the shell nor neon tubes hang beside a ball (`is_near`, `bare` in `dressing.gd`).
- **The current** is that of the lamp of the shell nearest to the ball, and a tide, the bell and a KABOOM count too (`has_power`). The lamps go out at once, and the ball takes six seconds to stop.
- **No solid body:** shots and thrown bodies ask `pierced`, as with window panes. On a solid ball blood would hang on an invisible surface while the ball turns.
- **The ball falls** after `HOLDS` hits or with the piece of ceiling, hurts the enemy below, and bursts into eight pieces (`shards`). The meshes are made once while the game loads (`sample`).
- **Friends** hear of every hit (message `shell`, `ball`), and each game works out the rest. A friend who joins late, and the player who comes back to the floor, get the list of fallen balls (`fallen`, the last list in `broken` in `shell.gd`).
- **`go ball`** in the console stands in front of the nearest ball.

## Sound

- `--fight=mirrors` checks the six-second coast and restart, tile chips, the rod and the floor burst. One relay per change of power. Lamp flickers stay quiet. The motor belongs to the ball and stops on release or when the floor changes.
