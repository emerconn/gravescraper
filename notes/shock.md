---
paths:
  - "game/shock.gd"
---

# Current: a generator holds up the crowd

A generator that catches holds up every enemy within `REACH`, and from each enemy the current jumps on to any enemy nearby, so that the player can run (the user). The current isn't a weapon: the current hurts the enemies once (`HURTS`) and pays nothing.

## Files

| File | What the file does |
|---|---|
| `game/shock.gd` | Current that holds up every enemy near a generator that catches. |

Try the current out with `shock` in the console. `goals.gd` calls `arena.shock.discharge`.

## The rules here

- **Every enemy but a boss stands still in the current**, of whatever kind, or the player can't get away: a brute that went on slowly caught up with the player, a gargoyle that only cracked went on hitting, and the heap held the player fast and went on biting. `can` says which enemies the current leaves alone.
- **The current always ends** by the current's own clock, and after `LONGEST` whatever happened: an enemy who stands there for good would keep the next floor away.
- **The light doesn't flash more than twice a second** (`STRIKES`), because more than three flashes a second make some people ill. What flickers in between is only where the light comes from.
- **Never glow blue on an enemy's skin**: blue is ice (`paint.gd`).
- **Leave the enemies' faces visible** (`CRAMPS`): with chest and head bent back more than 1 together, all the player sees from in front is a chin.

## How the current works

- **One node** (`arena.shock`) keeps count of which enemies are in the current (`held`) and draws the arcs, and the bones that shine through for a blink, in one go with the lightning's shader. The enemies' shadows on floor and walls come from two lamps, `glare` and `roams`.
- **`Held`** hangs on each held enemy as `volts`, and `enemy.gd` calls the `step` of the `Held` instead of the enemy's own.
- **An enemy with a separate `step`** (a crow, a parasite, the heap, a gargoyle that isn't on the floor) is in `outside` and `from_outside`. A new kind with a separate `step` needs a line there.
- **With friends** each machine only holds up the enemies that the machine moves (`mine`) and tells the other machines (`SHOCKED` in `coop.gd`), or a friend would see an enemy shaking behind a wall that the enemy never got around on the player's machine.

- **Lightning on the floor** (`strikes_down`, for `antenna.gd`) is a field without a hum that holds only who stands there. An arc alone (`strand`) shows the node for as long as the arc lives (`arcs`).

## What enemies do in the current

- **A brute** fights the current on both feet and then goes down on one knee (`strains`).
- **A stone gargoyle** is a statue again, with light flickering in all of the statue's cracks. A flying gargoyle falls.
- **What the player does to held enemies** is `hit`, `goes_off` and `pushed`: an enemy who is pushed, or in the player's way when the player runs, goes over like a board.

## Sound

- **Hum**: each live generator keeps a hum on `shock.gd` until the generator's field runs out. The hum slows in the last 0.63 s. The short snaps follow the crowd. Only grit and strain come from a gargoyle still in stone.
