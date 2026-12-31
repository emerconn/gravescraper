---
paths:
  - "game/topple.gd"
---

# The nearest skyscraper falls, once in a run

The skyscraper beside the player's tower breaks, leans, falls past the player's floor into the street, and drowns the city in dust (`topple.gd`, `city.topple`, issue #39; `topple` in the console). Nothing of all that has a body, so the skyscraper can't hurt anybody or block a floor.

## Files

| File | What the file does |
|---|---|
| `game/topple.gd` | The skyscraper beside the player's tower that falls past the floor once in a run. |

## When

- **When the skyscraper falls** (`due`, `wants` in `topple.gd`): from floor 6 to 9 on, by the tower's seed, on an open floor, in the lull between two crowds. After a KABOOM on any floor, too, `DAWNS` seconds later: 20 seconds after the last lamp is back. `wants` lists everything that keeps the skyscraper standing: a new big moment needs a line there. The [other tower that falls](bridge.md) has another floor.
- **An old crane goes first** (`begin`, `looks_ahead` in `mast.gd`): the crane of an earlier floor may still stand where the tower falls, so the crane sinks away during the first seven seconds and doesn't come back on the next floor. While a crane waits for the next floor, the tower stands.
- **The next crowd waits** (`goes`: `lasts` and `rests` of `rush.gd`) and comes out of the dust.
- **With friends** the leader says when, and one message is enough: everything is worked out from the clock (`think_out`, `place`), so all friends see the same fall. A friend who comes later gets the stump (`fell` in the state in `coop.gd`).

- **Sound follows the same clock.** The four jets deepen, the core bends until `loose` and the wall crosses the open side along `way`. The first street hit carries the low wave. `veil` muffles the city after the dust front. A friend catching up skips past sounds.

## Where

- **Where the skyscraper stands** (`skyline` in `city.gd`): always in the block at +x, -z, `TALL` high. The block in the way of the fall stays under 85 m.
- **Which way the fall goes** (`aim`): along the +x side of the player's floor. From there the moon throws the falling skyscraper's shadow over the floor, and nothing falls on the player's grave. `aim` turns the fall as close to this floor and the next floor as `ROOM` allows.
- **Where the skyscraper breaks** (`OVER`): some metres over the player's floor, so that the crack, the dust and the stump are in sight over the parapet, and for the next floors too.
- **Towers in the way** are cut down as far as the parts have come (`crush`), and the street under the wreck is empty (`lies_on` in `street.gd`).

## How the fall is drawn

- **The falling parts are the city's own boxes** (`cut_up`): the skyscraper's boxes are laid anew in `SPARE` boxes at the end of the city's list, cut at the joints, and each box says in the whole number of the style which part the box belongs to. So the windows and the rooms go along.
- **What moves the parts** (`falls`, `doom` in the shader `TOWERS` in `city.gd`): 18 rows of numbers a frame, and the lamps go out with `doom`.
- **Floors and beams in the joints** are there from the first crack on, inside the boxes, and show when the joints open.
- **Shadows** (`shadows`): one box for each part that nobody sees but the moon.
- **Dust, rubble, paper and fires** are copies that one shader moves (`LOOK`), laid out a few in each step (`lay_out`).
- **`veil`** thickens the air of the whole city, but only after the wall of dust, or the fog hides the wall.
- **`opens`** tears the sea of clouds open until the player leaves the floor, or the clouds would hide the gap from floors 6 to 9.
- **Not measured yet** (2026-12-27): frame rates, and the light in a real fight. `test/spikes.gd` has the five parts of the fall.
