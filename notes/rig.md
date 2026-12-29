---
paths:
  - "game/rig.gd"
  - "game/vents.gd"
---

# Rigs: walkways over and under the floor, and the glowing grates

`arena.rig` is the oil rig the player is on, and null elsewhere. Two walkers can stand on the same cell, one above the other: never tell from a cell alone how high a walker is.

## Files

| File | What the file does |
|---|---|
| `game/rig.gd` | Walkways a storey above the floor and a storey below the floor in the shafts, ramps, the derrick, and the way through the rig for every walker. |
| `game/vents.gd` | The glowing grates of the boilers and the refinery: steam, shimmering air, and fire that burns anyone standing there. |

## The rules here

- **What is under a walker's feet?** Ask with the layers `SOLID`. **Walls and sight?** Ask with `WORLD`. Grating is on the layer `GRATE`: the player sees, shoots and bleeds through grating.
- **Nothing may stand up through a ramp**, not even an invisible fence: such a fence once kept enemies from coming down.
- **Nobody walks under a ramp** (`/` in the map), but enemies get there all the same, and there are fences on both sides. `ways_out` leads the enemies out by the high end, or the enemies push against the ramp for good.

## Walkways and ramps

- **The map stays the map of the floor**, and `lay` adds walkways `HIGH` metres over and under the floor (`decks`, by cell and level -1 or 1), with ramps three cells long (`LONG`). `lay` runs while `floors.gd` draws the map, so only the passed-in dice.
- **What hangs below the floor** is in `under`, off and out of sight until the player is up there (`let_down`), or the parts would hang into the floor the player is still on.
- **Fences**: the fence at an edge has gaps where a ramp leaves (`gates`), and up there where a walkway or the upper end of a ramp goes over the fence (`goes_over`, asked by `add_edges` in `builder.gd`). A ramp that ended over a shaft once had a fence across the last step, and nobody came up, not even the player (tower 13, floor 3). `rail_off` builds the same railings once more on the layer `RAILS`, only as high as the railings look, for everybody that flies.
- **The medkit** is always on a platform up there, so that the player has something to go up for (`mason.gd`).

## The way

- **`arena.path` still gives cells** on a rig, but goes by ramps and by gaps in the railings, where enemies drop down (`path` in `rig.gd`).
- **Big enemies** (`tall`) are sent round where a ramp hangs too low over a walkway (`low`). The way there is only dear, never shut, because sometimes there is no other way.
- **Something new that blocks or opens a cell** also calls `rig.close` or `rig.open`, as `in_the_way` and `break_crate` do.
- **Nobody walks off a walkway** (`keeps_on`, asked by `drive`): the railings have gaps, and a crowd pushed enemies through the gaps, who then walked all the way round. Only an enemy whose way goes down there goes over the side, and an enemy who is shot, pushed or charges, and everybody while the tower falls.
- **A brute leaves the route only on even floor** (`is_even`, asked by `is_open` in `brute.gd`): rays from the floor up to a walkway pass over a shaft and meet nothing.
- **Half over the side** (`tips_over`, `point_at`): an enemy whose middle is over the side goes all the way over, and the way goes on from the floor below. A crawler is long, and once turned back to the walkway there and began again, for ever.
- **On top of a crate** (`crates`): an enemy who has fallen there gets down on a side without a walkway overhead, or the head stays under the steel for good.
- **For everybody that flies**: `covers` says whether there is steel over a place, `way_up` gives the way out from under the steel, `glances` slides along the steel.

## Glowing grates (vents.gd)

- **One `Vents` node per floor**: `dressing.gd` notes where the grates are (`grates`), and `dress` (`builder.gd`) hands the grates over. There are none on a dark floor.
- **A warning first**: each grate hisses and flickers for a second (`WARNING`) before the fire blows, so that the player can get off the grate, or lure zombies onto the grate.
- **Anything see-through that should show in the shimmer** must draw after the shimmer (`render_priority`), because the shimmer draws the picture behind once more and wipes out what was drawn before.
