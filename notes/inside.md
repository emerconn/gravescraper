---
paths:
  - "game/shell.gd"
  - "game/threshold.gd"
---

# Inside: ceilings, windows and doors

`shell.gd` makes a floor the inside of a building. `arena.shell` is the shell the player is in, and null in the open. Throwing zombies off the tower must always stay easy, so whatever flies goes through the glass.

## Files

| File | What the file does |
|---|---|
| `game/shell.gd` | Ceiling panels, windows, doors, lamps, and which enemies come through windows and ceiling. |
| `game/threshold.gd` | The player at a shut door (`player.threshold`): the glove or the shoulder on the wood. |

## Ceiling

- **Panels** one cell big lie at `WALL_H`, on the layer `ROOF` just for ceilings, because nearly everything that asks about `WORLD` means walls, and looking up must still find the sky. `covered` says which cells still have a panel.
- **What takes a panel down**: shots wear a panel down (`wear`), explosions near the ceiling and whatever flies through open the panel (`shock`, `open_roof`, `burst_through`: drones, rockets, zombies thrown over the walls), and a KABOOM carries the whole roof off (`sweep`). What lies on a wall stays there when the push comes from above.
- **What nothing holds comes down** (`unheld` in `clings.gd`; issue 64): a panel that no way of panels joins to a wall, a door or a window falls after the others. The light of a neon tube goes with the panel.
- **The rain** stops at plates that only the rain sees, and `leaks` takes the plate away with the panel ([rain](rain.md)). Whatever rain does to the player asks `dry` ([floors](floors.md)).
- **Nothing that needs the sky** comes to an inside floor: no crows, no bloated, no gargoyles (`given` in `arena.gd`).

## Windows

- **Windows are a list, not physics** (`panes`): whatever moves fast calls `pierce(from, to)` for the way travelled. `pierce` is how the player throws zombies off the tower, so any new flying thing should call `arena.pierce`, and `arena.burst_through` for the ceiling: both also know the floor over the stairs.

- **Frames of windows and doors** break block by block, and take glass and door along ([holes](holes.md)).

## Doors

- **Doors** (`D` in the map, `hang_doors` in `floors.gd`, `work_door`): the player just walks through, no key. A sprinting player slams the door into the enemy that stands behind the door (`open_door`).
- **An open door stays open** (the user). A shut door is always solid.
- **Zombies don't know how to open a door**: zombies whose way leads through hammer until the door breaks (`hammer`, `HOLDS`). Enemies who slam, bosses and thrown bodies go straight through.
- **Broken doors fly in five pieces per leaf** (`broken_leaves`), and `tip_over` lays every piece down. Not in whole halves: the halves jammed upright in the frame and looked like a shut door that the player could walk through.
- **A battered door hangs crooked** (`sags`, `SAGS`; issue 86): at 40% of what a door stands, the upper hinge of one leaf tears. The machine that sees the blows tells the others.
- **A torn leaf stays on one hinge** in six of ten broken doors (`left_hanging`, by the tower and the cell, so every machine keeps the same leaf). Only the upper part (`torn_leaves`): a whole leaf that leans would stand 12 cm deep in the floor. The leaf swings out (`dangles`), groans, comes to rest crooked, swings again when a player or an enemy pushes past, and flies off when an explosion is near or the post goes (`tears_off`). At rest nothing moves, or the lamps would draw shadows for ever. On a floor the player comes back to the frame goes without a push (`loses`), and the leaf has to go too: half a leaf once hung in the air there.
- **A torn leaf stops where wood meets stone** (`room_for`, `meets_stone`), and nothing stands on the walls inside a doorway (`sides` in `builder.gd`): the leaf swung through a stone saint (the user, 2026-12-31).
- **Always turn a leaf with `leaf_at`**: one of the leaves is a mirrored picture of the other, and setting `rotation.y` on such a leaf after `transform` turns the leaf inside out.
- **Cloth instead of a door** (`veils`, up to `VEILED` doorways of a floor; issue 86): strips of linen or plastic (`veil` in `flutter.gd`) that everybody walks and shoots through, and a lantern on the floor behind (`lanterns` in `builder.gd`). The lantern's light goes through the cloth (`light` in `flutter.gd`), and only light from low down does: with the lamps on the ceiling behind as well, every shadow drowned. So an enemy between lantern and cloth is a black shadow, the bigger the nearer to the lantern. The lantern stays on in a tide. No enemy sees through (`hides`). Such a doorway isn't in `doors`. An explosion or a broken frame takes the cloth down (`tears_veil`), and `broken` lists torn cloth with the broken doors.
- **The tower can hold a door shut** (`slam`, `shoulder`; [tower](tower.md)). A walking player is shoved back, a running player breaks the door, the second time at the latest.
- **Friends**: the game that opens or breaks a door, a pane or a panel tells the other games (message `shell`, `hear`), and each game works out alone how the door swings.
- **Light**: a door that opens or breaks sets `bounce.due` to 0, so the lamps behind the door light the room from the first gap on.

## The player's hand on a door (`threshold.gd`)

- **The user** (2026-12-29): a player who walks opens the door with the left hand, a player who runs hits the door like a shoulder check, "real and immersive".
- **The door waits for the hand, never the player for the door** (`meets`): `work_door` asks in every step. The arm comes up `RISES` seconds before the door, and the leaf moves in the step in which the glove is on the wood. A player who would touch the leaf first (`BODY`) opens the door anyway.
- **Only a player on the way through** opens a door. Before, walking past a door opened the door too.
- **The glove stays on the wood** (`glove`, a place for `hold_on` in `limbs.gd`): the place is on the leaf, asked before every frame, and moves along the leaf only when the arm is too short. The leaf turns as fast as the glove pushes (`push`, the last value of `open_door`), and only then the spring takes over.
- **The reach is measured with the eyes as last drawn**, a step behind the player. With the arm at full length the glove was 8 cm off the wood as the door began to move, so the arm has to have 3 cm to spare (`too_far`).
- **The shoulder** (`much`, `leads`, `JUTS`): only moves the root of the left arm ahead, and the elbow follows through `fold`. So the shoulder works with every gun and with whatever the left hand holds. A left hand with nothing to do is a fist before the chest (`fist`), or a running player never sees the arm that hits the door. `cape` hides where the arm begins.
- **A minigun hardly moves** in the blow (`heft`): the barrels once filled the whole view.
- **When the shoulder goes first although the player walks** (`hand_free`): a pair, a bow, a minigun, a scythe, reloading, aiming, shooting, and everything in `holds.gd` that has the left hand. Backwards and sideways the player's back opens the door.
- **Thrown, dragged or in the iron coffin** (`walks`) the player goes through as before, without hands.
- **Friends** see arms and gun anyway. `push` and `open` are heard as late as the friend's body is shown (`hear_later` in `coop.gd`), or the door would open before the friend's hand is there.
- **To look at every step:** the scene of the suite `inside` (`through_doors` in `test_rooms.gd`) measures after everything is drawn (`Late`). A number read right after `physics_frame` is one step old.

## Who comes in

- **Through the ceiling** (`warn`, `way_in`, `let_in`): the next zombie often falls through a panel, after a second of trickling dust (`WARNS`), or comes in by a window.
- **The lobby**: around the stairs is always a lobby with walls and ways out (`wall_in` in `floors.gd`).

## Lamps

- **Three things turn lamps off**: a power cut (`cut_power`, `restore`), a tide (`douse`), and the hand of the player who is the tower (`gripped`). `burn` leaves such lamps alone, so a fourth reason needs a flag there, too.

## Sound

- A glove on the door is `glove`, a shoulder is `barge` (borrowed). A shoulder hits the door latch first (`open_door`). Both leaves hit the stops at the limit of the swing (`work_door`), louder with speed. Listen with `--fight=door_walk,door_run,door_charge,axe_door`.

`--fight=hinges,plastic,fixtures` checks the loose hinge, linen and plastic, stained glass, chains and a falling lamp. Swing amplitude drives both the length and volume of the groan.

`--fight=door_hands` compares glove and shoulder on wood. The player moving backwards uses a softer thud. The door latch and the stop still play with the leaf.
