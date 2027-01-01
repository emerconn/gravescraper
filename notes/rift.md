---
paths:
  - "game/rift.gd"
  - "game/rift_look.gd"
  - "game/chasm.gd"
  - "game/rift.gdshaderinc"
  - "test/test_rift.gd"
---

# THE CRACK: a floor splits in two, and the halves sway

Idea 43 of issue 84, as one unique floor (the user, 2026-12-30). Once in a run: the first floor from floor 8 on that has no other big moment (`splits` in `floors.gd`), with only one way up. To try: `crack` in the console, and once more for the end.

## Files

| File | What the file does |
|---|---|
| `game/rift.gd` | When the crack comes, the strip that falls, the sway, the player's jump, shots across, enemies who jump, the end. |
| `game/rift_look.gd` | The crack, broken edges, the open storeys below, pipes, cables, and the slabs that jam in the end. |
| `game/rift.gdshaderinc` | Where everything on the other half is drawn. |
| `game/chasm.gd` | FEED THE CRACK, the objective: `WANTS` enemies have to fall into the gap. With hardly an enemy left the floor cracks all the same. |

## The rules here

- **Nothing really moves.** In the game's own places the gap is always `WIDE` metres wide, so ways, walls, blood, holes and friends work as on any floor. Only the shaders draw the other half where the wind has the other half (`by`, `sways`), always against the half with the player's eyes, and what is over the gap on the way between. So each player sees the own half stand still, and friends need no message for the sway: `sways` is worked out from the clock.
- **A new shader for something that stands, lies or flies on a floor** needs one line: `+ riven(where)` from `rift.gdshaderinc`, or the thing stays behind when the half sways.
- **What compares the picture with the game's places** has to ask: shots from the eyes go through `bends` (`trace` in `shots.gd`), lamps through `lights_go`, the player's jump through `leaps` and `flies`. What flies without the player (arrows, acid, bodies) needs nothing: over the gap the way is only drawn longer.
- **Nobody is ever stuck on a half.** An enemy whose prey is on the other half gets a `Leap` (`finds`, in the place of a hole in a wall, `burrow` in `enemy.gd`): walks to the edge, waits for a near moment, and jumps after `waits` seconds all the same. Crawlers use a pipe. One jump in eight is too short.
- **Everybody gets to the stairs.** The player comes up on one half, and the stairs up are on the other. When the floor is cleared `floor_cleared` waits (`lets_go`): the halves swing together, slabs jam in the gap, and the strip is floor again.

## The moment

- **When** (`wants`): after the first tide, while a quarter of the enemies has come and more than three are still to come, and no other big moment has the turn.
- **The warning** lasts `WARNS` seconds: a line of light runs across the floor, dust jumps, the pieces tremble. Then the strip goes down row by row. A player who is still on the strip gets hold of the rim (`catches`).
- **The strip** (`rift` in `floors.gd`) is two cells wide between both stairs, clear of landing and lane, and nothing stands on the strip or beside. Each half is joined up alone (`joins_halves`).
- **The invisible wall over the gap** (`fence`) grows cell by cell with the falling strip. A wall round a player who still stood on the strip pushed that player down through the floor.
- **The parapet over both ends of the strip** goes down with the strip (`Wreck.gap`), and both ends stay open when the halves have come together.
- **The rest of the tower opens as well** (`hollows`): the city's tower gets a gap down to the street, and the storeys stand in the gap (`storeys`). Flats glow in the colour of the lamp, because a lamp for each flat would be far too many.

## Enemies out of the gap

- **Whole enemies climb up out of the storeys** (`mats`, `ways_up`; the user, 2026-12-31: arms "floating in the air, not real at all" looked horrible): steel mesh hangs down from the broken edge in several places on both halves, and only there a tide comes up (`gather` in `rush.gd`, `way_over` in `ways.gd`). Before, the game took the broken edge for the parapet: two arms without a body hung at the height of a wall that isn't there.
- **What hangs within `RIM` metres of an edge sways along whole**, and only the middle of the gap is drawn longer. Before, an enemy at the edge was pulled out of shape and away from the edge. `share`, `bends`, `flies` and the numbers for the shader all go by `RIM`.

## The jump

- **Space near the gap** (`leaps`): over, or up to `SHORT` metres short, and then a hand gets hold of the other rim. Further away the player jumps as anywhere and hangs from the near rim (`edge.gd`).
- **Over the gap the player moves as fast as the player sees** (`flies`), so in the game's own places slower, the wider the gap looks.

## Not on this floor

No heap, no worm, no bell, no job, no free fall, no slab. A floor the player comes back to is whole.

## Sound

One crack, a gap, then the line ticks towards the player. The warning rises for the last 3.6 seconds. A falling whistle means a widening gap. Listen for the edges grinding before the jump. `--fight=divide` checks the jump, the last blow and silence over the sealed strip.
