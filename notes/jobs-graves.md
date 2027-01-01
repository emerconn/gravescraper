---
paths:
  - "game/graves.gd"
  - "game/skulls.gd"
  - "game/nooses.gd"
  - "game/jobs.gd"
  - "game/job.gd"
  - "game/altars.gd"
---

# Three objectives: graves, skulls and gallows

Objectives of three floor types, on the frame in `job.gd` and `jobs.gd`. The user (2026-12-31): every level type gets an objective that is unique to the level type and immersive, and "i want objectives to be required to move on to the next floor, every floor". The measure is "real and immersive": real holes, real weight, nothing that floats.

To try, each with the tower as seed: tower 11 `floor 11;go 12 6 90`, tower 7 `floor 2;go 10 15 90`, tower 8 `floor 3;go 17 8 -180`.

## Files

| File | Objective | Floor | What the player does |
|---|---|---|---|
| `game/graves.gd` | BURY THE DEAD | THE GRAVEYARD | Throws, kicks or shoves an enemy into each of four open graves, or rolls a dead body in with F. |
| `game/skulls.gd` | THE WALL OF BONES | THE CATACOMBS | Takes three skulls with F, and puts each into a hole of the wall with F, or throws the skull in with V. |
| `game/nooses.gd` | HANG THE ENEMIES | THE GALLOWS, plan `stacks` (the plans with a derrick have BLOW THE RIG) | Gets an enemy onto a trapdoor, and pulls the lever with F or shoots the lever. Five enemies. |
| `game/altars.gd` | THREE ALTARS | THE CATHEDRAL | Lights the candles of three altars with F kept down, and keeps enemies away from the altars. The example for a new objective. |
| `game/jobs.gd`, `game/job.gd` | | | The frame: which floor has which objective, and what all objectives have in common. The list at the top of `job.gd` says what a new objective writes. |

The suite is `jobs`: `test/test_jobs.gd -- graves`, `-- skulls`, `-- nooses`.

## Real holes

- **`opens` in `job.gd`** cuts a hole into the floor: the one slab under the hole goes, and four slabs are laid around the hole. Only in `builds`, before the floor is in the world, and only inside one cell, because a slab ends at a cell.
- **Every hole is 1.3 m deep**, less than the player jumps (1.4 m), so the player can fall in and get out again. No grave and no trapdoor shuts while the player is in there.

## The graves

- **Throwing is easy on purpose:** a limp body that comes within `DRAWS` of a grave loses the speed of the throw and falls in (`rolls`), and an enemy who stumbles (`reeling`, `upset`) within `TRIPS` trips over the rim. An enemy who only walks goes around, because the cell is shut for the way.
- **The burial is the climb out of a grave, backwards** (`goes_down`): `haste` is 0, and `shuts` sets `rising` in every step, so the same arms claw at the rim. `hurt` at the end, while `rising` is above 0, is the death of an enemy who is still in the earth, so no body is left.
- **At the end** the ground takes every enemy within 7 m of a grave in the same way.

## The skulls

- **The skulls are things** (`relic` in `loose.gd`), never break, and can be thrown at enemies. The first two have the numbers 900 and 901 on every machine, because friends tell each other about things by number.
- **The third sits over the head of an enemy** (`wears`). The skull falls when the enemy dies or the head goes. When nobody can wear the skull, the enemies who come to an empty floor bring a walker who can.
- **No skull is ever lost:** the machine that leads counts the skulls in the wall, on the floor and in hands. When one is missing for `GONE` seconds, or lies in a wall or on a sill where nobody can go, a skull lies in an old place again.
- **F with a skull in the hand** belongs to the hole in the wall first (`wanted` in `lug.gd`), and otherwise puts the skull down.
- **The eyes are one multimesh**, sorted by the way to the hole that was filled last (`sorts`), and only `visible_instance_count` changes. All jaws are one node, which goes up and down while the wall laughs.

## The gallows

- **The rope is a rope of the HANGMAN'S ROPE** (`strings` in `ropes.gd`, [rope](rope.md)) from the neck to the beam, so the jerk, the struggle, the friends' picture and the gasps are all there already. Only the blow at the top is small (`slams`), or a weak enemy would be dead at once, and the rope is shorter (`SHORT`): with the usual length the feet swung over the floor beside the trapdoor, and the enemy rowed as if dragged.
- **The beam is 3.35 m high, and 2.7 m under a walkway.** The gallows stand in the open as long as there is room.
- **A trapdoor works again** after some ten seconds: the enemy is dead at `HANGS`, the rope lets go at `DROPS`, the body falls into the pit, and the trapdoor shuts. An enemy who only fell into the pit comes back out of a grave. An empty trapdoor shuts after two seconds.
- **A shot at the lever** comes through `wears_down` in `arena.gd`, which tells every objective what a shot, a blade or a thrown thing has met (`shot` in `job.gd`).
- **An open trapdoor is dear for the way** (`weighs`), so nobody walks in.

## What broke before

- **The free fall broke away a floor with an objective** when the fall came late, and the objective was gone in the middle. `fits` in `freefall.gd` asks for `arena.job` now, as for a goal.
- **Pictures of one moment need names that begin differently:** `film.mjs` calls the file what the name begins with, and six pictures called "7 ..." were one picture six times.

## Sound

Borrowed for now, and waiting for Codex: the mouth of a grave `grave_mouth`, earth `spade_earth` and `dig`, a shut grave `headstone`, `buried_bell` and `grave_seal`. A skull goes in `stone_socket`, `hold_bone`, `eyes_open`, `crowd_gasp`, `car_whispers`, and the wall laughs `tower_laugh`, `stone_scream`, `stone_teeth`. The lever `trap_set`, the trapdoor `hatch`, `door_bolts` and `hatch_shut`, the weight `iron_land` and `weight_creak`, the jerk `rope_taut` and `noose_gasp`, each hanged enemy `toll`. All three ends `reckoning`.
