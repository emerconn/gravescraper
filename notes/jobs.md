---
paths:
  - "game/jobs.gd"
  - "game/job.gd"
  - "game/altars.gd"
  - "test/test_jobs.gd"
---

# Objectives: what every floor wants besides dead enemies

The user, 2026-12-31: every type of floor has an objective that only fits there, and "i want objectives to be required to move on to the next floor, every floor. on the boss floor, the boss is the objective". The older goals, with enemies who never stop coming, are in [goals](goals.md).

## Files

| File | What the file does |
|---|---|
| `game/jobs.gd` | Which floor has which objective. |
| `game/job.gd` | What all objectives share: when an objective runs, how friends hear of each step, helpers for places and F. |
| `game/altars.gd` | THREE ALTARS, the cathedral. |

## The rules here

- **Every floor from the second on** has the objective of the floor's type (`ALL`, by the name of the theme, and THE NIGHT TRAIN by the plan). None: floor 1, bosses, floors with an old goal (`Goals.of`), and the big one-time floors (`OWN`, free fall, the slab on chains), which already want something else. On a boss floor the bar of the boss says what to do: KILL and the name (`paint_boss` in `hud.gd`).
- **An objective leaves the fight alone**: tides, bell, worm and enemies who climb back come as ever. Only the way up waits (`lets_go`, asked beside `goal.lets_go` in both places of `arena.gd` that clear a floor). Ask `arena.job`, never `arena.goal`, for an objective.
- **All enemies dead first**: after `LONELY` seconds `MORE` enemies come, and again and again, and the late enemies pay nothing (`worthless`), or waiting would make a player rich.
- **The machine that leads decides**: `acts` sends what a player did, `does` checks and does that, `about` goes to all friends, `catch_up` reads the list there. The same list brings the objective back for a player who falls down and climbs up again (`owed` in `last.gd`).
- **No floor breaks away under an objective** (`fits` in `freefall.gd`) until the objective is done.
- **A new objective** is one script that extends `job.gd`, a line in `ALL`, and a `plays_` function for the suite `jobs`. The functions to write stand at the top of `job.gd`.
- **Tests of other things** run with `Jobs.off`, or no floor would be over when every enemy is dead.

## Three altars

- **Dim, not black** (`DIM`, `left` in `cut_power`): with all lamps off the player saw nothing at all and found no altar. A red glass hangs over each altar until the candles burn.
- **Each altar brings the lamps around back** (`restore` in `shell.gd`, as the generators do).
- **Enemies put candles out** (`DIES`): so the player clears the ground first, and looks back at the other altars.
