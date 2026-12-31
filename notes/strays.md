---
paths:
  - "game/rest.gd"
---

# Strays: what the player shoots off crawls to a grave

Nothing the player shoots off is gone (issue #38): arms, legs, heads and halves crawl to the darkest grave nearby, and with enough parts in the grave the [heap](heap.md) climbs out. How the player kills decides what comes of the parts.

## Files

| File | What the file does |
|---|---|
| `game/rest.gd` | What becomes of what the player shoots off (`arena.rest`): arms, legs, heads and halves that crawl to one grave, that grave, how the player stops the crawling parts, and when the heap rises. `Limb` in here also moves the heap's arms and legs. |

## Which parts crawl

- **Where** (`is_open`): on floors from 3 on without a boss, a crane or a job to do, and not on a floor in the dark (`is_dark`).
- **Which parts**: `sever` and `cut_limb` hand each loose part to `keep`, and bodies cut in half or shot down to a chest come apart (`part_ways`). Only what the player cut or shot off moves: what an explosion tore off (`blown`) or a gun burst (`burst`) stays dead.
- **A `Stray` is still the same rigid body**, and only sets the stray's speed: as soon as anything else moves the stray, the stray is a thing that flies (`tumble`) until the stray lies still. So whatever throws loose parts about works on strays without knowing of strays.
- **One lump** (`falls_apart`, `shot_apart` in `wounds.gd`; the user, 2026-12-31): a shot thigh with nothing left at the knee held a shin in the air, with bits beside the shin. Now what hangs on nothing falls alone, and of the piece one lump stays, also when a limb comes off a body (`sever`).
- **What destroys strays has to say so**: `burst`, `burn`, `scorched`, `crushed`, `blasted`, `booted` (V: look ahead to kick, down to stamp, and on the grave the player stamps on what's in the grave).
- **Gaits**: each kind of part has a different way to go, a function named after the part's `gait`, and a hand that holds on stays in place.
- **Green thread** (`fray`) hangs out of parts that move, or the player would take moving parts for the gore on the floor.
- **Doors** (`meets_door`): at a shut door arms and legs squeeze through underneath, and three or more of anything get the door open.
- **Arrows**: the player's arrows ride along and stay when the stray is done for (`be_gone`).

## The grave

- **One grave** (`find_hole`): all strays want the darkest grave nearby, which no zombie climbs out of any more. The wet trails show the player where, and the arrow only for a moment (`pointing`), never while a goal has the arrow.
- **What's in there shows in the earth** (`churn`), never in a number.
- **Arms in the grave turn where the arms leave the earth** (`deep` in `Limb.pose`, the hand with the gift too): the shoulder used to be the pivot, and the torn end hung in the air over the clods.
- **Only the way of the gift arm lags behind** (`gift.way`), never how far up the hand is: with a hand that came late the elbow folded, and the box swung 20 cm aside and sank on the way up.
- **From floor to floor** (`inside`, `come_along`): when a floor is over the strays go down, and up inside the tower with the player. On the next floor the strays are in a grave there after a few seconds.
- **All other loose parts stay on the old floor** (`enter_next` in `arena.gd`): what lay on the steps came up with the steps, and a brute's arm lay on a floor where nobody had died yet (the user, 2026-12-29).
- **Caving in** (`cave_in`, `gift`, `DEEP`): stamp on five or more strays until the grave is empty and the grave caves in for good, everything that still crawls drops, and a dead hand holds something out to the player, ammo or a medkit. Stopping the heap has to be worth more than killing the heap, which pays less than a brute.

## When the heap rises

- **The first time in the player's life** (`is_first`, remembered between runs as `heap` in `hud.learnt`) the heap comes on floor 3, as the end of that floor: only when no other enemy is left, in the quiet (`is_ready`), with the lamps down (`looms`), in front of the player, and with no more than `SMALL` strays in the heap. The first heap needs all of that: weaker alone changed nothing, and later alone made the heap deadlier.
- **In front of the player** (`digs_on`, `in_front`): if the player isn't looking at the grave the strays dig on under the floor to where the player is.
- **Help from the dead** (`is_hungry`): the first time, dead bodies give up the parts the heap is missing. In later runs only on some floors (`LUCK`), so that the heap isn't always on floor 3.
- **From then on** (`needs`, `may_rise`) the heap takes `ENOUGH` parts, all the player's own doing, and at least `AGAIN` floors in between.
- **A turn in the fight** (`rouse`): the heap rises once more than half of the floor is dead (`WELL`), but only when nothing else has the turn (`stage.gd`), and no tide comes on top of the heap (`fights`).
- **The end of a floor** (`unfinished`, `hopeful`): when no enemy is left alive the floor waits for strays that can still get there, never for more than `SILENCE` seconds, and a little longer only while the strays dig on to the player. Nothing may be empty for long after the last enemy.
- **Dives** (`DIVES`): so many seconds after the last enemy the strays no longer crawl. Each stray goes through the floor on the spot and comes up in the grave, so either the heap stands there within some five seconds or the stairs come at once.

## Friends and tests

- **With friends** the leader says which strays wake, where the strays are and what's in the grave. `id` is the same for every player, and each player sees a separate copy with that player's own holes. A friend who joins is told what's in there (`state`), because that friend may lead later.
- **A test that wants a floor to end at once** sets `rest.risen`.

## Sound

- **The grave has two sounds**: the grave breathes while full, then a scrape moves under the floor with the burrow. The little bursts of dirt stay silent during the scrape. Listen with `--fight=burrow,no_skulls` for a rising heap with voices and a heap with only neck stumps.
- `--fight=strays,heel_grave,stray_kick,stray_stamp` checks the claws, teeth, shin, stub, sinking, both directions of V, the cave-in and the gift hand rising. The boot sounds higher on the first stamp than on the last.
