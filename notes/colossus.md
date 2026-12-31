---
paths:
  - "game/colossus.gd"
  - "game/colossus_hand.gd"
  - "test/test_colossus.gd"
---

# The giant on the horizon: three visits, a hand, and a fall

A dead giant as tall as a skyscraper, with a cemetery on the back, comes nearer over a whole run (issue 84, number 7). The most important thing to keep: nothing is announced. The strength is the slow build-up, so on floor 3 only a player who looks out sees a shape between the towers, with two dim lights high up. `colossus 1` to `colossus 4` in the console starts a visit.

## Files

| File | What the file does |
|---|---|
| `game/colossus.gd` | The giant in the city: when a visit begins, the walk, the look, what the steps do to the player's floor, the fall. |
| `game/colossus_hand.gd` | The hand on the player's floor: what the hand does next, what the hand takes, how fingers come off. |

## The visits

- **`VISITS`**: from floor 3 behind the city, from floor 6 right through the city, from floor 9 beside the tower, from floor 12 the hand. Each visit takes the first floor from there on that `fits`: no boss, no crane, no TV studio, no slab, no bridge, no floor that falls, no church for a walk (nobody sees through the windows), and no rig for the hand. A player who begins further up misses the first visits. Never two visits on one floor.
- **Everything is worked out from the clock `t`** (`steps_at`, `foot_at`, `place`), so all friends see the same step. The message `giant` is the whole `state`: when a visit begins, and for a friend who comes later.
- **Always on the same side** (`SIDE`): there the city's towers stay low (`view` in `city.gd`), or the towers beside the player's tower hide even the head. The first pictures of floors 3 and 6 showed nothing but towers. On the other sides stand the player's grave and the towers that fall ([bridge](bridge.md)).
- **Far away bigger** (`big` in `VISITS`): behind the city the giant is half as big again as beside the tower. Nobody can compare, and with one size nobody saw anything on floor 3.
- **The row stays flat**: the giant walks along a row of blocks, one block with each step (`PACE`), and what stands there goes down in dust for the rest of the run (`crush`, with `squash` in `topple.gd`).
- **Never together with the falling skyscraper** (`wants` in both scripts).

## How the giant is made

- **Parts of blocks** (`PARTS`, `block`) through `sculpt` in `giants.gd`, made on another thread from floor 2 on (`makes`), some 20 draws, gone after each visit.
- **`figure`** draws the giant `big` times as big around the street. Positions in `place` are the giant's own metres (`inside`), so ask `global_position` from outside.
- **One foot always stands** and the hips hang on that foot. The arms swing against the legs.
- **The eyes shine further through the haze than the shape** (`lamp` in `LOOK`), light up the skull (`face`), and look at the tower all the time (`place_body`): in rain and mist the two lights are all the player sees.
- **The neck is long** (`TALL.neck`), or the shoulders hide the face from the side.
- **The clouds part** before the giant (`parts_clouds`, `wades` in `clouds.gd`), or nobody would see the head from floors 6 to 12.

## What the player's floor feels

- **The blow comes after the step** (`blows`, `SOUND`): 1.7 seconds behind the city, at once beside the tower.
- **`shakes`**: lamps flinch (`dip` in `rush.gd`), cloth and chains swing, dust trickles, panes shiver, bodies jump, and puddles shiver in rings (`quake`, a shared number in `paint.gd`). Nothing of that hurts anybody.

## The hand

- **The body of the hand is no enemy**, so nobody counts the hand and no floor waits. Shots, blasts and blows arrive through `worm.gd` (`shot`, `blasted`, `beaten`), as for the worm's flesh. A new weapon that asks the worm hits the hand, too.
- **What the hand does**: `feels` around with the fingers, `hears` (up and open over the noise, and the floor gets dark there: the warning), snaps shut (`grips`), `takes`. The leader picks (`picks`), every machine moves the hand by the clock.
- **What the hand takes**: enemies in the dark are crushed and pay as any kill, so a player can lure a crowd there. Never a boss, or an enemy who brings something. A player is squeezed in the fist until the fingers have taken `FREE`, or the hand has had enough.
- **Each finger has health** (`FINGER`). With `ENOUGH` fingers off, or in the wave of a KABOOM, the hand draws back for good. Otherwise the hand goes after `STAYS` seconds or when the floor is over, and comes again on a later floor.
- **Tides go on** while the hand is there (`hand` in `stage.gd`).

## The end

- **The giant falls backwards** against the skyscraper five blocks away (`skyline` in `city.gd` always puts one there) and leans there for the rest of the run, over the clouds, with the lamps in the eyes gone out (`topples`, `LEANS`).

## What the giant costs

Measured on 2026-12-31 on an empty open floor at 1728x1080x2: 403 frames a second without the giant, 386 with the giant beside the tower, 346 to 358 with the hand on the floor, 378 with the dead giant outside. Nothing is compiled on the way (`sample` in `warmup.gd`).

`horizon` records the hand and the fall. The three distances have separate steps. The tower at the knees follows the same speed of sound as the feet. The wind starts at the howl and the skyline hit waits for the delayed blow.
