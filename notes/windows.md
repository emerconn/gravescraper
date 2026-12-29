---
paths:
  - "game/stained.gd"
---

# Church windows: pictures of coloured glass and lead

The user, 2026-12-29, about the first windows (twelve plain squares each): "just big blocks of varying colors". The most important thing to keep: a window is a picture that a player knows at first sight, with dark lead between small pieces, deep in stone.

## Files

| File | What the file does |
|---|---|
| `game/stained.gd` | The eight pictures, how a picture is drawn out of blocks of 3 cm, and the glass as a material. |

## A picture

- **A list of shapes** (`PICTURES`): from the back to the front, ellipses, corners and lines, x from the middle, y from the foot, in blocks. A colour with "/" is cut into small pieces, a colour with "." is painted on the glass without lead (eyes, teeth, letters). A new picture is one more entry, and nothing else has to know.
- **Lead needs no shape** (`shown`): wherever two pieces meet, one block wide. So thin things need three blocks, or only lead is left.
- **Every piece is as thick and leans as only that piece does** (`shades`): so colours differ from piece to piece, and lamps glint in each piece in another way.
- **Worked out on the other thread** (`Gore.later`, 4 to 5 ms each), once for the whole game. Until then a window is dark.

## Where the pictures show

- **In the walls** (`church_window` in `dressing.gd`): one box of glass with the picture (`glass` in `paint.gd` lays the picture on the box once), in a stone frame with a pointed arch. Clouds before the moon and lightning change the light. The windows go dark with the lamps (`candles`).
- **On the floor** (`shines`, `light`): a spotlight throws the very same picture, and the lead lies there as shadow.
- **In the big windows of the outer wall** (`church` in the shader of `shell.gd`): all pictures beside each other (`beside`), 32 blocks each, one narrow window after the other. The city shows through the glass.
- **Not brighter than `GLOWS`**: with 1.5 white glass burnt out, and the angel had no eyes.
