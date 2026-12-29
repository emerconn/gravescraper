---
paths:
  - "game/lean.gd"
---

# A floor that leans

The floor never moves. The city, the sky, the moon and the rain turn the other way (`arena.lean`, always there), and so does which way things fall, so walls, paths, aiming and where friends are stay the same. The crane ([crane](crane.md)) and the way down ([waydown](waydown.md)) lean the floor, and any other code may too.

In the console: `tip 14`, on any floor under the sky.

## Files

| File | What the file does |
|---|---|
| `game/lean.gd` | A floor that leans: the city, the moon, the rain and which way is down turn around the floor, and how everybody slides, claws a way up and holds on. |

## The rules here

- **Never turn the camera by the lean**, but for the single look down the slope while the player hangs there (`PEERS`). People get seasick.
- **A new shader for something outside** needs `seen_at`, `out_there` and a place in `inks`, or the painted thing stays behind when the floor leans ([outside](outside.md)). Paint in the city's own places, and only turn the paint where the paint is drawn.
- **What flies** calls `lean.drift` in every step, so the flying thing stays in place among the towers while the player's floor turns away below.
- **What falls by separate code** falls along `lean.down`, not `Vector3.DOWN`.
- **Never wake sleeping bodies all the time** (`pour`): only when the floor leans two degrees further. All the time costs 2 ms a frame.

## Make the floor lean

- **Functions**: `lean.to(way, degrees)` goes there like a ship, with a third number the floor falls, `kick` hits the floor, `reset` puts the whole lean back. A new floor does `reset` automatically (`settle_in` in `arena.gd`).
- **What to read**: `far`, `way` and `pull` are how far, which way is downhill, and how hard. `gone` is where a crane has carried the floor to.
- **Between the floor and the city** (`out_of`, `seen`): `out_of` turns a place on the player's floor into a place in the city, and `seen` the other way round. A zombie or player who falls into the street is in the city from then on.
- **Real things that stand in the city** take `lean.laid` as a transform, as `mast.gd` does.
- **From the player's grave** no lean shows (`shows`).

## What the player sees

- **Level with the floor** (`pose`, `show`): the player's view and the crosshair stay level with the floor, and `ROLL` is all that the player's head goes along. The view movement slider takes the lean out of the city while the slope stays. Keep the lean playable with that slider at nothing.

## What slides

- **From which angle** (list at the top of `lean.gd`): `LOOSE`, `BODIES`, `WALKERS`, `CRATES`, `CRAWLERS`, `RUNNERS`, `BRUTES`. The floor gets slippery for what physics moves (`slick`).
- **Zombies slide standing up** (`carries` takes over the zombie's step, `slip`) and go limp only at the edge, a few at once (`later`), because thirty sliding ragdolls are more than a frame.
- **A zombie who has slid all the way down** comes back up on hands and feet (`fours`).
- **Every enemy has to come again while the floor only leans** (`drops`): the dead may keep the floor leaning until the end of the fight. A brute holds on with both fists only while a corner goes down, and a zombie wedged between two walls has slid as far as possible, however hard the slope pulls (`slip`).
- **Over the edge** (`pours_out`): only while a corner of the crane's floor is down, or on other floors past `BRUTES` degrees.

## Holding on

- **What the player can hold** (`grip`, `take`, `drop_hold` in `lean.gd`, `nearest_grip` in `crane.gd`): posts between the cells, where nobody walks, and every piece of railing. The posts stay when the railing breaks (`slides_to`).
- **When the hand takes hold**: F as soon as a chain groans (`may_grab`), and without F when the player would slide past something (`grab`).
- **In the middle of a drop only jump lets go** (`is_dire`, `lets_go`): people run up to a post with W down and hammer at F, and the hand has to hold. Keys that were down already don't count (`stale`).
- **Nothing that slides may tear the player off**, or holding on is no answer. Only a zombie who gets hold of the player's leg can (`clutch`), after five pulls, and a shot or V gets that zombie off.
- **The fist keeps out of the way of what the player looks at** (`out_of_sight`, `LOW`; the user, 2026-12-29: a shot went through the left arm on the post while looking left). Hanging there the player's eyes are as high as the handhold, so the arm lay right on the crosshair: the fist slides down the post, or to the left along a railing. How the gun gets over the arm is in [player](player.md).
- **Zombies hold on as well** (`clings`) and come up the slope at the player (`hauls`).
- **Where the player hangs** (`hangs_at`) depends on where the player looks. Looking down the slope the player has one arm round the post, and sees that hand, both boots, all the zombies going past, and the street.
