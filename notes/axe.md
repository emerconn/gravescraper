---
paths:
  - "game/axe.gd"
  - "game/prize.gd"
---

# What the player pulls out of an enemy: the executioner's axe, and the weapon that sticks in a boss

Both stick in an enemy in plain view, both are taken with F, and the leading player's machine decides who has the axe or the weapon. The executioner is one of the [carriers](carriers.md), and `carrier.gd` keeps what lies about.

To try: `carry axe` in the console.

## Files

| File | What the file does |
|---|---|
| `game/axe.gd` | The executioner's axe: out of the executioner's skull, in the player's left hand, what the axe chops, and how the axe wears down. |
| `game/prize.gd` | The wonder weapon that sticks in a boss, or hides in the Choir and the Climber, until the last change, and the gun the player leaves there in exchange. |

## The axe (`axe.gd`, `me.axe`)

- **Getting the axe** (`pull`, `PULL`): F pulls the axe out of the executioner, who dies of the pull. **The axe always comes out** (`find_axe` in `grabs.gd`; the user), also while the executioner lies on the floor or gets up, and then the head has to be in reach and not the feet. If two players pull at the same axe, the leading player's machine says who has the axe (`wants_skull` in `carrier.gd`).
- **No clock and no bar** (`LASTS`, `notch`, `breaks`): V swings the axe, and each living body takes a piece out of the blade until the blade breaks in the last body. The player sees how much is left. What a bite cuts off from the haft goes along (`Gore.loose` in `steel`): a block once floated under the blade. The club and the brute's arm do the same.
- **Chopping** (`chop`): the axe chops what's in the way, doors off the hinges, crates and windows for nothing, and stone costs a piece. The axe never goes through a wall (`reaches`).
- **The lowest rank in `holds.gd` but the graft:** whatever else needs the player's left hand gets the hand, and the axe waits in the player's belt and comes back without a key. Reloading the gun in the right hand borrows the hand too (`lends_a_hand`).
- **V kept down puts the axe in the belt,** and V kept down again takes the axe out (`stows`, `draws`, and `v` in `blows.gd`; the user).
- **The edge faces away from the player,** like anybody holds an axe (`REST`). Not the broad side to the player: the user found that unreal.
- **Running** (`pose`; the user, 2026-12-30): the left arm pumps with the stride (`pumps` and `PUMPS` in `player.gd`, also for the club and the staff), and the heavy head of the axe follows the fist. Before, the axe lay flat and still, pointing back.
- **Lying about** (`Lying`, `holds`): what stands in a crate or in the roof falls when the crate or roof breaks.

## What a boss wears (`prize.gd`)

- **A wonder weapon nobody has** (`arm` in `carrier.gd`), in plain view from the first second, where the player looks at the weapon the whole fight (`IN`): in the skull or the back.
- **The Choir and the Climber show nothing** (`SURPRISE`; the user, 2026-12-31: "the gun give is a surprise", and the user hated the look of the gun on the Climber): the weapon is inside the eye or the skull, out of sight and without a sound, and bursts out at the last change. On the three smaller bosses the weapon looks good.
- **The same size everywhere** (`LONG`; the user, 2026-12-31): in the boss, in the air and in the floor. Before, the weapon was 4 times as big in the Climber and 5.5 times in the Choir. A gravity gun of 8 metres looked "massive, and stupid", and nobody could tell what the thing was.
- **Only the last change tears the weapon loose** (`tear_loose`), or the boss's death if the boss dies before.
- **One weapon for all players:** the leading player's machine decides who has the weapon (`wants`, `give` in `carrier.gd`).
- **One press may never cost anybody the best gun** (`stands` in `carrier.gd`): if the player's hands are full, the gun the player gives up for the weapon stands there in exchange, as the player left the gun, and F swaps the two back.
- **When a boss tears the roof open under the gun** (`still_stands`), the gun jumps to where there still is a roof.

## Sound

- `--fight=axe` pulls the axe free, stows, draws, cuts with a fresh and a worn blade, breaks the haft and pulls a dropped axe from stone. V opens the buckle (`belt_free`). The hand catches the haft (`haft_catch`) on manual draws and after reloading. The blade rings lower and less with every bite. `--fight=axe_door` checks the door and stone on floor 2.
- `--fight=prize` checks the pulse through a boss, the tear and four sweeps in 1.25 seconds of flight (`FLIES`), stone breaking, taking and swapping back, and the swallowed ammunition. A gun jumping from a broken roof has no second tear.
