---
paths:
  - "game/brute.gd"
---

# The brute: 300 kilos

The brute must look like 300 kilos: slow to start, slow to stop, slow to turn. The ram and the hurler ([bosses](bosses.md)) extend `brute.gd` and share the walk, the turns and the blows.

## Files

| File | What the file does |
|---|---|
| `game/brute.gd` | The brute, and the heavy walk, turn and blows of the ram and the hurler too. |

## Weight

- **Speed** (`going`): how fast the brute means to go, which only changes slowly (`WALKS`, `RUNS`). `surge` lets the brute fall onto each step.
- **Springs** (`trunk`, `sag`, `swings`): the chest, the knees and both arms hang on springs and follow late. To make the brute react, add to the `speed` of the springs.
- **Order in `walk`**: first find the feet, then set the hips no higher than the legs reach, then everything above.

## Stepping aside works

- **The brute only turns so fast**, so when the player steps aside the brute runs into the wall (`bump`), hangs over an edge where any push sends the brute down (`teeter`), or goes after the brute's own fist (`stumble`).
- **A dodge at the last moment** (`headlong`, `ploughs`): the brute goes after the fist at full weight, over every enemy who stands there ([dodge](dodge.md)).

## With a player on the back, or by the leg

- A galloping mount plays one blow per front hand in `foot_down`. Skip the rear feet during the gallop. Keep the usual stride when the arm reaches back.
- **`rider` and `lugs`** in `brute.gd` are asked how the brute holds hips, chest and arms (`bearing`, `uses_arm`, `on_knuckles`): `ride.gd` ([ride](ride.md)) and `brute_haul.gd` ([dragged](dragged.md)). A brute that drags the player walks on two feet, also in a rage.

## Shots and pushes

- **Body shots** (`BRUTE.tough` in `enemy.gd`): the brute feels little of a body shot, and only the strongest guns can throw the brute. The brute's blows push the player away.
- **Outline** (`outline`, `set_layers`): shots meet a roomy box first, and only count when `struck` finds a block, because the brute leans far out of the hull.
- **Guard** (`guard`, `GUARD`): hit in the head the brute holds an arm in front, which really stops shots.
- **Knocked flat by the coffin** (`bowled`, `lies`): on the brute's back, arms and legs in the air, for `FLOORED` seconds before the brute even begins to get up.

## Rage

- **Badly hurt, or short of an arm** (`BRUTE.rage`, `temper`), the brute goes down on one knee, beats the chest and comes on the knuckles (`wild` goes to 1), straight through crates (`breaks_through`, `Arena.smash`) and other zombies (`shoulder`).
- **Pushing enemies off the roof is the player's job** (`shoulder`): a calm brute shoves other zombies to the side that has roof left. A furious brute doesn't care where the zombies stumble, but only sends a zombie flying where there's roof to land on.
