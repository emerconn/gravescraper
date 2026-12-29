---
paths:
  - "game/arrow.gd"
  - "game/stake.gd"
  - "game/chain.gd"
---

# Bow and crossbow: arrows, bolts that pin, and the chain

Arrows and bolts fly, drop and stick, unlike bullets. A crossbow bolt pins a living zombie to a wall. At the second Pack-a-Punch the bow shoots a chain between two arrows. The numbers of both weapons are in `guns.gd` ([guns](guns.md)).

## Files

| File | What the file does |
|---|---|
| `game/arrow.gd` | Arrows and bolts: flying, dropping, sticking in things, being picked up again. |
| `game/stake.gd` | A crossbow bolt that pins a living zombie to a wall: the slam, the struggle, breaking the bolt and getting off the bolt. |
| `game/chain.gd` | The chain between two arrows of the bow at the second Pack-a-Punch: a rope that cuts, and hangs there as a trap. |

## Arrows

- **Arrows fly** (`flies` in `guns.gd` is the speed) and go through `trace` and `arrow_hits` in `shots.gd`. An arrow makes a small hole and never bursts a zombie, or the arrow would have nothing to stick in.
- **No arrow is ever gone for good** (`stays_in` in `arrow.gd`): an arrow that meets only the room around the body, or a part that comes off, stays in the nearest part, and flies on when nothing of the enemy is left. Such arrows vanished once, one bolt in thirty.
- **Aiming goes past the left side of the bow** (`move_weapon` in `player.gd`): in the middle of the view the upper limb and the feathers hid whatever the player aimed at (the user). The laser's dot lies on the crosshair also while the bow hangs aslant (`slack` in `extras.gd`).
- **Drawing the bow** (`loosed` in `player.gd`): the bow comes up first, then the string comes back to the player's cheek. `loosed` is how far the bow was drawn when the player let go: the string hand flies open from there, back over the player's shoulder for the next arrow.
- **The string** (`string`, `pull` in `armory.gd`): `string` says where a string runs, and `pull` bends the limbs.

## Bolts that pin

- **A bolt pins living zombies** (`stake.gd`; the user: the zombies were dead before the zombies ever hung there): with a wall within `FAR` behind the zombie, a bolt to the body leaves the zombie at least `KEEPS` of the zombie's health and nails the zombie up. There the zombie struggles, breaks the bolt and gets off with a hole in the body.
- **Who isn't pinned** (`behind`): heads, bosses, brutes, crawlers and zombies with no wall behind just take the damage.
- **Everything that throws the zombie tears the zombie off**, and a zombie killed up there stays hanging.

## The chain (LONG GOODBYE II)

- **Three arrows at once** (`volley` in `guns.gd`), and each arrow costs ammo. The middle arrow flies as before. The outer two are pulled apart until the chain is taut (`steer`).
- **What the chain goes through is cut along the chain** (`cut`; `halve` in `blades.gd`), one body a step through `later`.
- **Along walls the outer arrows scrape for a while before the arrows bite** (`SCRAPES`), further the more the player drew, so in a hall the chain goes from wall to wall and then hangs across the hall (`trap`: walkers trip, runners are cut).
- **A post between the arrows catches the chain** (`snag`), and an arrow still in flight swings around whatever holds the other end (`leash`).
- **The player holds the bow flat** (`bow_roll` in `player.gd`): the chain flies in the plane of the bow's limbs, and leaning tilts both.
- **Nobody can have the chain's arrows** until the chain lets go.
- **Trap: packed arrays are shared, not copied, when assigned.** `duplicate()` to keep the old array.
