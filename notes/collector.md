---
paths:
  - "game/collector.gd"
  - "game/collector_body.gd"
  - "test/test_afterlife.gd"
---

# THE COLLECTOR: who comes when a player stays too long on a floor

Idea 25 of issue 84: "Stay too long on a floor, and a tall figure in a black coat comes up the stairs, very slowly. Nothing kills the Collector. Lure the Collector over the edge for two quiet minutes, or go up." The most important thing to keep: no floor ever waits for the Collector, and the player can always go up.

To try: `collector` in the console, on any floor.

## Files

| File | What the file does |
|---|---|
| `game/collector.gd` | When the Collector comes, the stones over the old stairs, what a touch takes, frost, friends. `arena.collector`. |
| `game/collector_body.gd` | The body: looks, the walk, the reach, pushes, the fall, the gravity gun, and the coat (`Coat`). |
| `test/test_afterlife.gd` | The suite `collector`. With friends: `collects` in `test/test_coop_after.gd`. |

## The rules here

- **An enemy only for the guns:** the body extends `enemy.gd`, so that every shot, boot and blast can meet the body, but is in the group `collectors` and never in `enemies`. So nobody counts the Collector, and drones, the bell and the last enemy know nothing of the Collector. Whatever should push the Collector needs a separate line: `blast`, `grab` in `shots.gd`, `in_front` in `blows.gd`, `drag` in `pit.gd`.
- **How long is too long** (`begin`, `FIGHT`, `EACH`, `JOB`, `AFTER`): 150 seconds and 6 for each enemy in a fight, 90 more with a job, and two minutes once the floor is cleared. The user's own fights of 2026-12-30 took 40 to 270 seconds, and the user stayed 15 to 240 seconds on a cleared floor. Not below floor 4, where everything is new, never with a boss, on the crane's floor or on a dark floor, and not while the clock stands (`calm`).
- **Never on the stairs** (`goal`): with the player up there the Collector waits beside the first step, and never reaches. When the player goes up, the Collector stays behind (`stops`), with everything taken.
- **Always the same pace and the same footstep** (`PACE`, `STEP`): the steps tell the player where the Collector is. Never make the Collector faster.

## How the Collector works

- **The hole is painted** (`STEPS`): a flat pane whose shader works out steps from where the player's eyes are, as in `pit.gd`, between two real stones. Nobody can fall in, because a fence stands over the hole while the stones are up, and the four cells are shut for the way. The stairs of the floor below are gone by then, and the tower's own top lies right under the floor, so a real hole would show stone.
- **A touch** (`takes`): half of the money, an upgrade, the gun in the hand, the player. The display always says what comes next. Over the edge with the Collector, and everything comes back (`gives_back`).
- **The lure** (`reaches`, `leans`): the hand goes for the place where the player stood when the arm came up. Is there an edge behind that place, and the player not, the Collector hangs over the stone for `LEANS` seconds, and one bullet is enough. Otherwise pushes add up (`pressed`, `HARD`): about three kicks at an edge.
- **The coat** is real cloth, as in `drapes.gd`: 15 strips of 8 points in the world, so the hem drags, the coat swings on after a turn and streams upwards in a fall without another line. The body in the middle pushes the strips out (`ROUND`). The coat throws no shadow, the body inside does.
- **What the Collector costs** (2026-12-31, 1728x1080x2, a crowd of 14): 354 frames a second instead of 375, 0.2 ms of the chip and 0.1 ms of a step.
- **Lamps go down near the Collector** because of a light that takes light away (`dark`, `light_negative`), so no lamp has to be changed and given back. That light is taken out of `bounce.lights`, which only adds up.

## With friends

- **The machine of the player who leads** moves the Collector and says where the Collector is five times a second. Every machine finds out for the player at that machine whether the hand has met the player, and keeps what was taken. A friend's push goes to the leader (`push`, `grab`, `thrown`).

`--fight=ledger` checks the three knocks, the approach and the account. The knocks, heels and lamp use one take at a fixed pitch. The coat follows the body down past the rim.
