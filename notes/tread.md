---
paths:
  - "game/tread.gd"
---

# Enemies who come for the player at the edge: a boot over the hand, claws, acid, the brute's fist

What enemies do to a player who hangs from the edge by one hand ([edge](edge.md)). Most important: the player has to see every zombie that can hurt the player there, and has an answer to each.

## Files

| File | What the file does |
|---|---|
| `game/tread.gd` | A zombie at the edge the player hangs from: bent over the edge face to face with the player, up on the edge with a boot over the player's hand, on the way past the player, or on the player's leg. |

## The rules here

- **A zombie that can hurt the player there has to come over the stone, where the player sees the zombie** (`MOST`, `spot_for`): at most two stand on the stone and two lie over the stone, also zombies without legs.
- **A new way for a zombie to get at the player there** is a `mood` with a function of the same name (`call(mood, delta)` in `step`).
- **How the zombies are moved** (`step`, `place`): `tread.gd` moves the zombies instead of `enemy.gd`, through `clutch`, as with a throat. So `tread.gd` needs all that `clutch` asks for: `catches`, `smarts`, `let_go`. `place` turns the whole zombie around the hips, so friends see the zombie in the right pose.

## What the enemies do

- **The boot** (`looms`, `lifts`, `stamps`, `LIFTS`): a boot is up for three quarters of a second, and in the last half second the boot doesn't follow the player's hand any more.
- **A spitter** (`brews`, `runs`, `ACID`) lets acid run straight down.
- **The brute** (`heaves`, `raises`, `pounds`, `FIST`) shoves the other zombies over, leans across on both fists and raises one fist. If the player's hand is gone when the fist lands, the brute hangs there (`hangs`), and anything brings the brute down.
- **Bosses** only make the stone jump (`takes` in `edge.gd`).
- **On the player's leg** (`GRABS`, `clings`, `takes_your_leg`): one in four of the zombies who go past the player alive get hold of the player's leg, and so do some zombies who climb up the outside while the player hangs there (`from_below` in `edge.gd`).

## What the player can do

- **A shot** makes a zombie lean back (`rocks`). A zombie that is shot down takes along the zombie beside (`goes_over`), and nobody follows for a moment (`quiet`, `RESTS` in `edge.gd`).
- **A and D** take the player's hand away.
- **F pulls a zombie past the player by the ankle** (`pulled`, `can_be_pulled`), or by the arm if the zombie lies over the stone. A standing zombie only comes off one leg or off balance; else F just makes the zombie sway (`tugs`). The player's hand leaves the stone for the pull, and the pull is meant to be frightening. Not F as the answer to everything: then nobody is afraid of the boot.

## Sound

- `--fight=stamp,missed_boot,ankle,hammer,drip,vault` follows a boot, a walker dragged over, a brute who misses, a spitter and a swing up. Keep the warning on Contact. The boot gives 0.74 s to move, the fist 0.9. The cry follows the body past the player's ear.
