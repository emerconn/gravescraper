---
paths:
  - "game/horde.gd"
---

# The horde: thousands climb up one side of the tower

On open floors from floor 6 on the last tide may be the horde (issue 39). Thousands of zombies climb up one side of the tower, pile up, and spill over the parapet, and real enemies come over the pile. The most important thing to keep: the thousands are only a picture, so the scripts pay nothing for the mass. The rest of the fight is in [fights](fights.md).

## Files

| File | What the file does |
|---|---|
| `game/horde.gd` | Thousands of zombies who climb up one side of the tower, the pile on the parapet, and the fall. |

## The fight

- **When** (`is_due`): the last tide on an open floor without a goal, a twist, walls, a rig or a crane, from floor `FROM` on, at most every `APART` floors, and not always.
- **Never behind the player** (`horde_comes` in `rush.gd`): a floor without a wide wall in sight gets a usual tide. Only the console command takes any side.
- **The climb:** the first hands are on the parapet after `RISES` seconds. The bodies pile up at the `crest` and spill over the parapet.
- **The enemies who come over the pile** are nearly twice as many as in a tide (`COMES`), but slower one after the other (`GAPS`), so that blowing up the pile early pays.
- **The pile on the floor** has a solid ramp (`pave`), so enemies walk down and the player walks up. Shots into the pile or the mass bleed (`shot`), and a body lets go.
- **Blasts** at the crest take a third of the pile each (`blast`, `worth`). When the pile is gone, the enemies who were still to come fall with the pile (`pile_breaks` in `rush.gd`) and count as beaten.
- **The end:** the end of the tide (`exhale` in `rush.gd`), a broken pile or `LONGEST` seconds make the whole side let go. So no floor waits for the horde.
- **With friends:** the game that leads picks the wall (`horde_comes` in `rush.gd`) and tells the friends the cell and the direction. Everything else each game works out alone.

## Trying the horde out

- **`horde` in the console**, twice if the bodies are not made yet. `start_wave` makes the bodies from two floors before `FROM` on (`prepare`).
- **Pictures without a window:** set `horde.t` and `horde.clock` forward instead of waiting, and show the mass only in the last frames of a picture, or a film takes ten minutes.

One moving source follows the crest. The rumble, hands and throats run together. Leaning over the parapet brings the hands forward. After the break the hands stop first and the voices travel down for `FALLS` seconds. `--fight=swarm,swarm_fall` records three blasts and a fall without blasts.

## The picture

- **The bodies** (`bake`): a whole body is one mesh, fine, coarse and very coarse, and each corner says which arm or leg the corner belongs to. 4,400 bodies are 2.3 million triangles. The 3,200 far bodies are only drawn while the player's eyes are near the edge (`tells`).
- **The shader** (`LOOK`) works out from the clock and the number of the body where the body climbs, what arms and legs do, the mountain of bodies under the crest (`thick`), the holes of blasts and the fall. The scripts only set a few numbers a frame.

## Never let the horde stop the game

- **The first drawing** (`sample`): the warm-up has to draw the same shader object and a mesh with the same data for each corner. A sample with another shader or fewer data is no help.
- **Putting the bodies in place** (`row`) happens on another thread, never one body at a time: 4,000 bodies one by one stop the game.
- **The horde is on the enemies' layer** (`SEEN`), or the pictures for the puddles (`reflections.gd`) show the whole horde six times every 3 seconds. On that layer the pile also gets the faint light around the player, so the player sees faces and arms.
