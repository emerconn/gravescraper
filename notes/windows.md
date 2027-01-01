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

- **In the walls** (`saints` in `shell.gd`, `pierced` and `church_window` in `dressing.gd`; the user, 2026-12-30: one piece in the middle of the wall, mirrored from the other side): walls with free floor on both sides have an arch right through, and one box of glass in the middle (`glass` in `paint.gd` lays the picture on the box once), in a stone frame. Clouds before the moon and lightning change the light. The windows go dark with the lamps (`candles`).
- **On the floor** (`shines`, `light`): a spotlight on each side throws the colours of the picture, blurred (`blurred`), the more the further from the wall, and without lead. The sharp picture on the floor looked like a cartoon (the user, 2026-12-30). The light goes out from 45 m on: with 13 m the user saw the colours go on and off.
- **In the big windows of the outer wall** (`church` in the shader of `shell.gd`): all pictures beside each other (`beside`), 32 blocks each, one narrow window after the other. The city shows through the glass.
- **Not brighter than `GLOWS`**: with 1.5 white glass burnt out, and the angel had no eyes.

## Right through the wall

- **The wall piece stays `#` in the map**, with an opening of four blocks (`has_window` in [holes](holes.md)): solid around the window (`SOLID_ROUND`), blocks that never were there in the opening (`air`). So nobody's way changes, and holes, falling walls and memory work as in every wall.
- **No enemy sees through whole glass** (`hides`, asked by `find_way` in `enemy.gd`): the opening lets every ray through, so a new look at the player has to ask, too. Looks that decide whether the way is free stay below a metre, where the wall is.
- **Whatever flies goes through**: bullets, thrown enemies and explosions break the glass (`pierce`, `shock`, `break_saint`), the colours on the floor go out, and enemies may crawl through (`looks_through`, [holes](holes.md)).
- **Whole glass holds a player who walks** (`holds`, on the layer `FENCE`; the user, 2026-12-31: only a vault or a sprint with some speed breaks the glass): a vault goes through ([player](player.md)), and so does a player at `RUNS` of the full speed of a sprint, or faster than any sprint (`runs_through`).
- **What stays when the glass breaks** (`teeth` in `stained.gd`, `puts_teeth` in `shell.gd`; the user, 2026-12-31: the first shards, flat squares, "dont look realistic or immersive"): pointed teeth of the same picture all around, lead that stands out a little further, and splinters on the sill. What doesn't touch the stone isn't there, and the glass of a side goes with the stone of that side (`teeth_go`).
- **A damaged window stays a window** (`solid` in `holes.gd`): the opening is kept free of the half-metre lumps, or nobody fits through any more. The top of the sill goes with the block below (`marks`).
- **Blades and the axe** break this glass and the panes of the outer wall (`struck`), the thrown scythe too (`pierce` in `smith.gd`).
- **The glass lights the stone around** (`glows_near`, `HALO`): in the opening the player's own body stands before every lamp of the room, and all went black. One lamp is enough, at the glass that the player is close to.
- **Friends** hear of the glass as `shell` with `saint`, and the seventh list of `broken` has the broken windows.
- **No shop stands before a window** (`add_shops` in `builder.gd`).
- **The stone frame ends a little behind the edge of the opening** (`church_window` in `dressing.gd`): with both faces in one plane the edge flickers, and the suite `flush` finds that.
