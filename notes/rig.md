---
paths:
  - "game/rig.gd"
  - "game/vents.gd"
  - "game/derrick.gd"
---

# Rigs: walkways over and under the floor, and the glowing grates

`arena.rig` is the oil rig the player is on, and null elsewhere. Two walkers can stand on the same cell, one above the other: never tell from a cell alone how high a walker is.

## Files

| File | What the file does |
|---|---|
| `game/rig.gd` | Walkways a storey above the floor and a storey below the floor in the shafts, ramps, the drill, and the way through the rig for every walker. |
| `game/derrick.gd` | The derrick over the shaft: the gauges, the trembling, the blowout, the fall off the tower and the stump. |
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
- **Under a ramp** (`ways_out`, `UNDER`, 2027-01-02): a crawler is 97 cm high, and the fences beside the middle of a ramp begin one metre over the floor, so crawlers slip in. The game took such a crawler for a crawler on the ramp, and sent the crawler into the low end for good. The way out is the high end, or the side where the high end hangs over a shaft.
- **In a cell where something stands** (`point_at`): a closed point has no way, and an enemy who had cut a corner into the cell of a stand stood there for good. The way begins at the nearest open point now.
- **On top of a crate** (`crates`): an enemy who has fallen there gets down on a side without a walkway overhead, or the head stays under the steel for good.
- **For everybody that flies**: `covers` says whether there is steel over a place, `way_up` gives the way out from under the steel, `glances` slides along the steel.

## The derrick (derrick.gd)

The drill carries `drill_loose` up the shaft unless the floor was skipped. The moving centre of the steel carries `mast_down` until `is_over`. The street sends the crash back up after the delay for the height.

- **The derrick has a shaft alone** (`own` in `lay`; the user, 2026-12-29: "the pipe of the oil rig is going right through the stairs ... should have no walkways or anything i can walk through"): no walkway, ramp or platform below or above, only the drill, and the frame under the floor that the derrick stands on. Other shafts keep walkways. The suite `shaft` looks at 400 towers.
- **The shaft of the derrick is a well through the whole tower** (`is_well`): nothing below catches a player ([edge](edge.md)). `RINGS` of steel with red lamps hang in the well, and the drill goes down further than a falling player sees.
- **Nothing tall stands under or beside a walkway** (`is_under`, asked by `dress` in `builder.gd`): a floodlight stood up through the grating (the user, 2026-12-29).
- **No banner hangs where a walkway runs along the wall** (`dress` in `builder.gd`; the user).

- **The next floor never comes down through the derrick** (the user, 2026-12-29: "the oil rig phases through the next floor"). `floor_cleared` in `arena.gd` asks `is_down` first. If the derrick still stands, the derrick falls quickly (`blows(true)`), and then calls `floor_cleared` again.
- **Nothing of any floor may reach the next floor**, 5.5 m up. The suite `headroom` measures every box and every solid thing of 120 floors of all plans. On 2026-12-29 only the crane (which flies away first) and the derrick were too high.
- **The fall is worked out before the fall** (`fold`, on another thread, 15 ms): corners of the storeys as points, beams that bend, get shorter for good and break. `show_fall` only plays the pictures, so the fall costs next to nothing and is the same for every friend.
- **Which pieces of the edge go along** (`tears`) is worked out with the fall, too. A friend who came in the middle once had other holes in the edge, and lamps in the air.
- **Which way**: over the nearest edge (`think`). Whatever is not over the edge in time is pulled there, so nothing ever stays on the floor, and nothing has to be waited for.
- **The wreck lies on top of walls and railings** (`over`), never in a wall.
- **The player is hurt and thrown, but never dies of the derrick** (`throws`, `crushes`). Enemies under the steel die.
- **Only the stump stays** (`is_over`): burnt legs under two metres and a fire in the shaft. So on a floor the player comes back to, and on the way down through the tower.
- **What trembles throws no shadow** (`push`), or every lamp would draw all shadows anew in each frame.

## Glowing grates (vents.gd)

- **One `Vents` node per floor**: `dressing.gd` notes where the grates are (`grates`), and `dress` (`builder.gd`) hands the grates over. There are none on a dark floor.
- **Each fire bites by the fire's clock** (`BITES`): with one clock for all grates only one of two fires hurt.
- **A warning first**: each grate hisses and flickers for a second (`WARNING`) before the fire blows, so that the player can get off the grate, or lure zombies onto the grate.
- **Steam is soft vapour, never blocks** (`VAPOUR`; the user, 2026-12-30, about steam made of see-through blocks: "weird translucent white boxes", like light, and not natural). Each puff is a soft cloud that turns to the eyes, curls, gets wide and frays. Lamps light the steam nearly all the way round (`diffuse_lambert_wrap`), only at the corners of each puff, because one puff can cover much of the screen, and the grate only lights the first metre: steam that glows without a lamp looks like light. The Black Forge and the steam out of a joint (`haunt.gd`) have the same look.
- **Fire is splinters and slabs that tumble** (`jet`, `BLOCK`; issue 86, 2026-12-30), moved by the graphics chip (`GPUParticles3D`). Every kind of jet is a line in `JETS` with one `ParticleProcessMaterial` for all jets of the kind, made in `warmup.gd`: a new material costs the main thread 4 ms, and one with other switches 250 ms, which the engine doesn't count (`shaders made` stays 0). What a block looks like goes by the block's age in `BLOCK`. Look at a picture after each change there: at first every splinter was orange up to the ceiling, although the numbers said white to black. The soot only shows because half of each splinter stays.
- **Each jet is a separate job for the chip**: 40 jets of 14 blocks cost 0.23 ms a frame on the chip, and 0.05 ms as `CPUParticles3D` on the main thread. So many small jets, like the drips of an orb (`orb.gd`), stay `CPUParticles3D`, and the sparks of a grate are a burst. One burning grate costs the chip 0.2 ms more than the cubes before (292 to 275 frames a second), six at once 0.35 ms, and steam nothing.
- **Not in `bits.gd`**: a burst comes out of one point all at once, a grate burns for 1.3 seconds over the whole plate, and steam that never ends would keep all places of the smoke in use.
- **The chip only moves particles in sight**, so the box of a fire is huge (`light_up`), or a fire behind the player begins anew when the player turns round. Steam may stand still meanwhile.
- **The shimmer takes no fog** (`fog_disabled` in `HEAT`; the user, 2026-12-31: a "weird white glowing box" over the fire vents): the shimmer draws the picture behind once more, and that picture has fog already. With fog twice a pale box stood over each grate.
- **Anything see-through that should show in the shimmer** must draw after the shimmer (`render_priority`), because the shimmer draws the picture behind once more and wipes out what was drawn before.
