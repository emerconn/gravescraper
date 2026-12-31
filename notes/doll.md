---
paths:
  - "game/doll.gd"
  - "game/doll_look.gd"
---

# The summoner's doll: what the player does to the doll happens to an enemy

Idea 1 of issue 84. A doll of straw and bone for the left hand, beside a gun in one hand. In the console: `doll`. Suites `doll`, and `dolls` with a friend.

## Files

| File | What the file does |
|---|---|
| `game/doll.gd` | The doll on the floor and in the player's fist (`me.holds.on.doll`): whose face, tearing, shaking, pins, over the edge, bosses, how the straw wears out. |
| `game/doll_look.gd` | What the doll looks like and how the doll swings: five weights on threads. The same for the summoner, the floor, the player and friends. |

## The rules here

- **Where the doll comes from** (`drops_doll` in `rites.gd`): two summoners in three (by `tag`, so the same for friends) have the doll in the right hand, in plain view, and shake the doll in the ritual. The doll falls with that hand, or when the summoner dies.
- **The face** (`meets`, called by `marks` in `shots.gd`): every shot gives the doll another face, until the player has done something to an enemy. When the shot kills, the doll takes the face of the nearest living enemy (`next_to`; the user, 2026-12-31: with the exploding pistol the doll never got a face), and when that enemy dies as well before the player has done anything, the next. Once the player has done something, the doll stays with that enemy until the enemy is dead. The head is the enemy's own mesh in small, with every hole.
- **Three faces** (`FACES`): a face to which the player has done nothing costs no straw. The straw gets thinner and grows new limbs for the next face, and after the third face the doll falls apart. No number, no bar.
- **One hand can't tear a doll**, so the player tears with the teeth (`TEARS`): the doll comes up to the mouth and away with a jerk. Arms, then legs, then the head, which kills.
- **V kept down shakes** (`shakes` in front of the view in `player.gd`): the mouse moves the fist and not the view, and the trigger drives pins in. The enemy goes limp in the same way as for the gravity gun (`grab`), and `drives` sets the speed of the chest after the enemy's own step (`process_physics_priority`).
- **Walls** (`smacks`): a ray ahead of the chest, because a body so fast is through a thin wall in one step. Each wall costs a share of the health, never a number: the doll is as strong on floor 40 as on floor 7. After a wall the middle of the fist is where the enemy is now, so the next pull goes the other way at once.
- **V up** (`lets_fly`): the enemy flies on with `impact` and `ram`, and `ragdoll.gd` does the rest.
- **At an edge** (`brink`) V lets the doll fall, and `throw_to` brings the enemy past the player, over the edge and down. The doll is gone then, whatever straw was left.
- **Bosses** (`mighty`, `strains`): a boss is stronger than straw. Whatever the player does costs the boss `MIGHTY` of the boss's health and the doll a limb, and with no limb left the doll falls apart. A giant whose head is no model of `bodies.gd` looks out of the sackcloth with two red eyes (`GIANT`).
- **On the floor, for friends** (`LAID` in `coop.gd`; the same for the staff and the wings): each thing has a number (`who`), the same on every machine: the dead enemy's `tag`, or a made-up number when one player lays the thing down (`lays`, message `laid`). `laid` in `state` gives a late friend all that lies there, with place, turn and how worn, and what is not in that list has been taken. When two players take the same thing at once, the player who came first keeps the thing (`takes_away`, `loses`). A new thing of that kind needs `who`, `t`, `worn()`, a group in `LAID` and a line in `hear_laid`.
- **To test a late friend** the friend has to begin after the thing lies there: once both began together, and the suite was green without the list in `state`.
- **Friends** are told two bytes with the hands (`code`, `face`; `LOOSE` in `mate.gd`), and each machine lets the doll swing alone. The enemy needs no message: a limp enemy belongs to the machine of the player with the doll.

The fist rattles at most once per 138 ms. Pins and teeth sound in the glove and at the enemy. On a drop the cry passes the rim and falls. `--fight=straw` checks pins, shaking and teeth.
