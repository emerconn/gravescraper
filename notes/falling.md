---
paths:
  - "game/last.gd"
  - "game/facade.gd"
---

# Dying: dragged by the ankle, over the edge, the fall past the windows, and one floor down

Dying is one chain with one price, and in every part of the chain there's something the player can do. The zombies drag the player to an edge or a grave; a player who gets loose fights on, and a player who fell while standing can still get in through a window.

To try: `die` and `fall` in the console. `last.stops()` ends the whole chain at once, for the console and the tests. The dragging and how the player gets loose: [dragged](dragged.md). Hanging from the edge: [edge](edge.md). On the floor below: `vigil.gd` ([memory](memory.md)).

## Files

| File | What the file does |
|---|---|
| `game/last.gd` | How the player dies, in one chain: dragged by the ankle, heaved over the edge or into a grave, the fall past the player's own floors, in through a window, and what the death costs. |
| `game/facade.gd` | The wall the player falls along, with people at home behind the windows, and the hatch the player crawls out of. |

## The rules here

- **Thrown off is the end** (`doomed`; the user, 2026-12-27: game over, "no grabbing onto the ledge again, no sliding down the wall to a lower level"). A player who is alone goes from the zombies' hands straight into the fall, without a window below, for 3 seconds, and into the player's own grave. The hook and the gravity gun save nobody. A boss who hits a downed player over the edge does the same. **Anything new that saves a falling player has to ask `last.doomed`.**
- **Out of the iron coffin** (`cast_off`; the user, 2026-12-29) there is no window either, but the hook saves the player ([mech](mech.md)).
- **What isn't the end:** a grave that the zombies dig, the shaft of a rig, and every fall that the player got into while standing. With friends in the game the player's hand still catches the edge, because a friend can come.
- **The distance left is the clock, and the player sees the distance:** never add a bar or seconds.
- **The start of the fall** (`LOST`): the player is thrown clear of the wall and can do nothing at first, and that has to stay so. When the player could hold on at once there was no fall.
- **Nothing is done or paid twice** (`writes_down`, `owed`, `settled`): a new thing a floor can owe the player, or the player the floor, belongs in `owed` or `settled`.
- **Whatever holds the player on the floor** is a line in `ON_YOUR_BACK` in `holds.gd`.

## The fall past the windows

- **How the fall works** (`falls_from`, called by `lets_go` in `edge.gd`): `edge.how` stays "falls", so the player's eyes, arms and legs still hang from `edge.eyes`, and `me.position` waits on the roof.
- **A zombie that stood over the player** comes along and clings to the player (`bring_along`). As long as the zombie clings the player's hand can't reach the wall: V, or go into the wall with the zombie (`scrapes_off`).
- **The wall** (`facade.gd`, `STOREYS`, `DARK`) is built two storeys a frame: the first storeys dark, then windows with rooms that glow without lamps, because a lamp in each would be far too many. The wall follows the plan of the floor the player fell from, like the tower.
- **Getting in** (`brakes`, `SLOW`, `comes_in`): W goes to the wall, holding F drags the player's glove down the wall (with a zipline hook F is the hook's for the half second in which the claw glints, see [edge](edge.md)). Slow enough beside a window and the player is in, boots first, and the player's eyes shut before the player is really somewhere else.
- **Do nothing,** and the fall goes on without a cut into the player's grave (`plunged` in `grave.gd`).
- **A hole in the middle of a floor** (`is_hole`) has no wall: the player lands on the floor below.

## One floor down

- **Which floor** (`arrives_below`): always the floor under the floor the player fell from, whatever went past. On floor 1 there's nothing below. On floors without walls the player has crawled out of a hatch (`hatch_near`).
- **When the floor is built** (`prepare`, `places`): asked from the mason when the fall begins, or as soon as the zombies have the player if the way leads to a grave, a shaft or the floor below a walkway. Dark and remembered, and only put there when the player can't see the floor any more.
- **The fight there** (`vigil.gd`, `fell`): the first zombie lies before the player's boots with glowing eyes, and the next zombies are between the player and the stairs. Nothing down there can be sold or won.
- **The stairs** (`DARKNESS`, `waits_for_stairs`) only come after a while, or once half of the zombies are down again.
- **The price** (`PRICE`): the player comes to with a third of all health, the second time with a fifth, and the third time there's no window (`no_window`). Dragging the glove down the wall costs a little more. A dead boss sets the price back (`pays_off`).

## The floor above, for when the player comes back

- **What is written down** (`writes_down`): `owed` has which enemies were left, how badly hurt the boss was and how far the goal had got. `settled` has the floors the player has been paid for, with the coffins the player still had to take.
- **The zombies that dragged the player** come first, without what the player shot off (`grudge`, `come_back`).
- **While the player falls no floor is cleared,** also if the last enemy fell with the player.
- **A remembered floor the player can go up to again** needs `open` when the floor is asked for (`above` in `mason.gd`), or there's a lid on the stairs.

## Dying with friends

- **Dragged the same, slower,** and nobody can help the player up until a friend has shot the zombie off the player (`hauled` in `mate.gd` tells the friends). Over the edge a friend can take the player's wrist (`wrist.gd`).
- **The cradle** (`catches_rope`, `sunk`, `CRADLE`): if the player's hand slips the friends don't split up. The player hangs in what's left of a window cleaner's cradle under the edge, and F up there hauls, faster with two. If nobody comes, the player falls into the street and is dead (`gone`), and only then plays on inside an enemy ([soul](soul.md)). Until 2026-12-31 the body lay by the stairs again.
- **Nobody left standing** (`takes_all`, `plunge`): the zombies take all players at once and run the players over the edge, next to each other along the same edge (`side_by_side`) and at the same moment (`SWEEPS`).
- **The friends see each other fall face to face** (`beside_you`), and `mate.gd` shows the friends level with the player, however late the friends' messages are.
- **Everybody comes to the same floor** (`pulled_in`): the floor below as the player who leads remembers the floor, and the first player through a window takes the others in.
- **A player who joins meanwhile** waits until the fall is over, and comes to the same dark floor (`goes_dark` in `arena.gd`).

## Sound

- `room_pass` bends the pitch past each window using the speed of the falling eyes. The player's feet stay on the roof.

- `ankle_lock` and `body_drag` start together. Leave the first tenth of the scrape empty so the player hears the grip. Friends hear both at the body. `over_shoulder` lasts as long as the heave.
- `fall_wind` follows speed and builds for five seconds. `wall_glove` plays only while the player's glove brakes the fall. Stop both on entry, a miss or any interruption (`stop_wind`). `INTO` leaves a quarter second for the glass before the blow cuts even the player's heartbeat.
- `--fight=pair_kick,pair_wall,window` drops a zombie after the player on floor 3. The cry comes first, then the fists in the coat, then the face at the ear. V breaks the hold with a heel. Otherwise the wall takes the spine. The last cry needs a live zombie leaving the grip, and the wind must stop on entry.

`--fight=well_drop,shaft` compares the lethal drill shaft and a shaft with a floor below. Listen for a deep pipe bending under each hit in the well.
