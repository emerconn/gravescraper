---
paths:
  - "game/shell.gd"
---

# Inside: ceilings, windows and doors

`shell.gd` makes a floor the inside of a building. `arena.shell` is the shell the player is in, and null in the open. Throwing zombies off the tower must always stay easy, so whatever flies goes through the glass.

## Files

| File | What the file does |
|---|---|
| `game/shell.gd` | Ceiling panels, windows, doors, lamps, and which enemies come through windows and ceiling. |

## Ceiling

- **Panels** one cell big lie at `WALL_H`, on the layer `ROOF` just for ceilings, because nearly everything that asks about `WORLD` means walls, and looking up must still find the sky. `covered` says which cells still have a panel.
- **What takes a panel down**: shots wear a panel down (`wear`), explosions near the ceiling and whatever flies through open the panel (`shock`, `open_roof`, `burst_through`: drones, rockets, zombies thrown over the walls), and a KABOOM carries the whole roof off (`sweep`). What lies on a wall stays there when the push comes from above.
- **What nothing holds comes down** (`unheld` in `clings.gd`; issue 64): a panel that no way of panels joins to a wall, a door or a window falls after the others. The light of a neon tube goes with the panel.
- **The rain** reads a small picture of what is covered (`shade`, `shade_at`). Whatever rain does to the player asks `dry` ([floors](floors.md)).
- **Nothing that needs the sky** comes to an inside floor: no crows, no bloated, no gargoyles (`given` in `arena.gd`).

## Windows

- **Windows are a list, not physics** (`panes`): whatever moves fast calls `pierce(from, to)` for the way travelled. `pierce` is how the player throws zombies off the tower, so any new flying thing should call `arena.pierce`, and `arena.burst_through` for the ceiling: both also know the floor over the stairs.

- **Frames of windows and doors** break block by block, and take glass and door along ([holes](holes.md)).

## Doors

- **Doors** (`D` in the map, `hang_doors` in `floors.gd`, `work_door`): the player just walks through. A sprinting player slams the door into the enemy that stands behind the door (`open_door`).
- **An open door stays open** (the user). A shut door is always solid.
- **Zombies don't know how to open a door**: zombies whose way leads through hammer until the door breaks (`hammer`, `HOLDS`). Enemies who slam, bosses and thrown bodies go straight through.
- **Broken doors fly in five pieces per leaf** (`broken_leaves`), and `tip_over` lays every piece down. Not in whole halves: the halves jammed upright in the frame and looked like a shut door that the player could walk through.
- **The tower can hold a door shut** (`slam`, `shoulder`; [tower](tower.md)). A walking player is shoved back, a running player breaks the door, the second time at the latest.
- **Friends**: the game that opens or breaks a door, a pane or a panel tells the other games (message `shell`, `hear`), and each game works out alone how the door swings.
- **Light**: a door that opens or breaks sets `bounce.due` to 0, so the lamps behind the door light the room from the first gap on.

## Who comes in

- **Through the ceiling** (`warn`, `way_in`, `let_in`): the next zombie often falls through a panel, after a second of trickling dust (`WARNS`), or comes in by a window.
- **The lobby**: around the stairs is always a lobby with walls and ways out (`wall_in` in `floors.gd`).

## Lamps

- **Three things turn lamps off**: a power cut (`cut_power`, `restore`), a tide (`douse`), and the hand of the player who is the tower (`gripped`). `burn` leaves such lamps alone, so a fourth reason needs a flag there, too.

## Sound

- A shoulder hits the door latch first (`open_door`). Both leaves hit the stops at the limit of the swing (`work_door`), louder with speed. Listen with `--fight=door_walk,door_run,door_charge,axe_door`.
