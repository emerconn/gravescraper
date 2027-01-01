---
paths:
  - "game/scaffold.gd"
  - "game/boilers.gd"
  - "game/flarestack.gd"
---

# Objectives of steel: the scaffold, the boilers and the flare

Three objectives of floors (`jobs.gd`, `job.gd`). The user, 2026-12-31: every type of level needs an objective that is "unique and immersive", and "i want objectives to be required to move on to the next floor, every floor". The user approved the three ideas. The measure is "real and immersive". To try: `go job` in the console stands the player before the next place of the objective.

## Files

| File | What the file does |
|---|---|
| `game/scaffold.gd` | DROP THE SCAFFOLD, on the building site: three striped supports, and the scaffold falls on the crowd. |
| `game/boilers.gd` | THREE BOILERS, in the boiler house: a valve with F, a needle in the red, five seconds, a burst. |
| `game/flarestack.gd` | LIGHT THE FLARE, in the refinery: two gas wheels, then anything hot at the burner. |

## How an objective hears what hits

- **`shot`** comes from `wears_down` in `arena.gd`: bullets, arrows, lightning, the axe, thrown things. **`shock`** comes from `shakes`: explosions with share 1, blows with 0.1 to 0.3, and the scythe. **`hot`** comes from `heat` in `blaze.gd`: explosions, burning enemies, burning arrows. All three run on the machine of the player who shot, so call `acts`.
- **A solid thing that counts** has a mark in the metadata of the body (`support`, `burner`).
- **The free fall never comes on a floor with an objective** (`fits` in `freefall.gd`). The floor was swapped in the middle of an objective.

## The scaffold

- **Poles stand in the middle of cells, 4 m apart**, so enemies walk through under the planks. `best_spot` looks for the place with the fewest walls where the scaffold falls: two bays found room on 119 of 120 floors, one bay on the last.
- **Two rows of poles fall, not one block.** A scaffold that tips over as one piece would lie 2 m high across the floor. Each storey hangs behind the storey below (`LAGS`), and everything lies flat in the end (`rows`, `settle`). A step of the fall takes 0.15 ms for 114 poles and planks.
- **The display counts enemies below** once one support is left, because the last support is worth waiting for.
- **Enemies below die for certain** (`crushed`): `blasted` left some alive.

## The boilers

- **One number for each boiler** (`heat`): 0 to 1 pressure, 1 to 2 the time until the burst, 2 gone. So friends and a player who falls down need nothing else.
- **Within `KILLS` metres no enemy lives on.** After an explosion a third of all enemies crawl on as half a body (`clings_on`), and the user wants the blast to take all enemies near.
- **The dial** is the dial of the derrick (`gauge` in `derrick.gd`), smaller.

## The flare

- **The stack stands at the outer edge** (`by_edge`) and falls off the tower, because nothing higher than 5 m may be left when the next floor comes down. The frame lets the next floor come 9 seconds after the end at the latest, and the stack is gone after 8.9 (`GONE`). Keep `GONE` under 9.
- **The burner and the pilot at the foot** both light the flare. Without gas nothing happens.
- **The wheels** are the wheels of BLOW THE RIG (`standpipe` in `valves.gd`): the objective needs `rigs` and `light` for that.
- **The light has to reach the far side of the floor** (`omni_attenuation`): with the usual fall of the light only the stack was bright.

## Tests

- `whole` in `test_jobs.gd` needs an empty floor: floor 29 has over 50 enemies, and the heap of limbs comes up first and holds the extra enemies back.
- **The last enemy goes mad and gets 1.6 times the health** (`MAD` in `rush.gd`), also an enemy that a test has put there.
- After a burst the player lies on the floor for more than two seconds, and F does nothing.

## Sound

Borrowed until Codex makes sounds. Scaffold: `hull_hit`, `leg_shear`, `groan_steel`, `yield_iron`, `bent_girder`, `wreck`, `slab_crush`, `flatten`. Boilers: `wheel_cry`, `pipe_anger`, `pipe_warn`, `rig_warn`, `hull_hit`, `blowoff`, `hull_breach`, `steam_line`. Flare: `wheel_cry`, `valve_stop`, `blowoff`, `steam_line`, `pipe_anger`, `hull_hit`, `ignite`, `boom`, `flame`, `leg_shear`, `groan_steel`.
