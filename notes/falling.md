---
paths:
  - "game/last.gd"
  - "game/hauler.gd"
  - "game/facade.gd"
---

# Dying: dragged by the ankle, over the edge, the fall past the windows, and one floor down

Dying is one chain with one price, and in every part of the chain there's something the player can do. The zombies drag the player to an edge or a grave; a player who gets loose fights on, and a player who fell while standing can still get in through a window.

To try: `die` and `fall` in the console. `last.stops()` ends the whole chain at once, for the console and the tests. Hanging from the edge: [edge](edge.md). On the floor below: `vigil.gd` ([memory](memory.md)).

## Files

| File | What the file does |
|---|---|
| `game/last.gd` | How the player dies, in one chain: dragged by the ankle, heaved over the edge or into a grave, the fall past the player's own floors, in through a window, and what the death costs. |
| `game/hauler.gd` | A zombie that has the player by the ankle, or falls with the player. |
| `game/facade.gd` | The wall the player falls along, with people at home behind the windows, and the hatch the player crawls out of. |

## The rules here

- **Thrown off is the end** (`doomed`; the user, 2026-12-27: game over, "no grabbing onto the ledge again, no sliding down the wall to a lower level"). A player who is alone goes from the zombies' hands straight into the fall, without a window below, for 3 seconds, and into the player's own grave. The hook and the gravity gun save nobody. A boss who hits a downed player over the edge does the same. **Anything new that saves a falling player has to ask `last.doomed`.**
- **Out of the iron coffin** (`cast_off`; the user, 2026-12-29) there is no window either, but the hook saves the player ([mech](mech.md)).
- **What isn't the end:** a grave that the zombies dig, the shaft of a rig, and every fall that the player got into while standing. With friends in the game the player's hand still catches the edge, because a friend can come.
- **The distance left is the clock, and the player sees the distance:** never add a bar or seconds.
- **The start of the fall** (`LOST`): the player is thrown clear of the wall and can do nothing at first, and that has to stay so. When the player could hold on at once there was no fall.
- **Nothing is done or paid twice** (`writes_down`, `owed`, `settled`): a new thing a floor can owe the player, or the player the floor, belongs in `owed` or `settled`.
- **Whatever holds the player on the floor** is a line in `ON_YOUR_BACK` in `holds.gd`.

## Dragged by the ankle

- **How dying begins** (`done_for` in `player.gd`, `begins`): the player is put on the floor (`down`, also when the player is alone), and `choose` picks where the zombies take the player.
- **Where to** (`choose`, `digs`, `NEAR`, `FAR`): an edge or a window at the right distance by the path. Inside, sometimes (`in_a_grave`), a grave the zombies dig for the player, and also wherever no edge is at the right distance. Nobody digs a grave on a rig or on a floor that hangs from a crane.
- **On a rig's walkway** (`along_deck`) the zombies stay on that walkway: over the city, over the railing onto the floor below the walkway, or down the shaft.
- **The first zombie takes time** (`looms`): the player's eyes open on the first zombie standing over the player, the zombie looks at the player's boot, and only then takes the boot. Don't make that quicker.
- **The hand is on the boot all the way** (`TOWED`, `towed`, `lifts`): the player is on the end of the zombie's arm, a jerk with each step. A zombie that walks off with the player has only one arm behind the back, so the zombie stays nearer, turns that shoulder back and holds the boot higher. `hauler_hand` in `test_last.gd` measures the distance.
- **Legs and speed** (`drags`, `jerky`): the player's legs point to the zombie that has the player and not to the zombie that comes next, and no zombie goes faster than the player slides.
- **How many zombies** (`HANDS`, `stage`, `times`): the first time zombies come one at a time and three in all, then two at once, then three. `times` counts until a boss is dead.
- **The other zombies** (`crowd`) walk beside the player and keep off.
- **A boss doesn't drag** (`thrown_over`): the boss hits the player over the edge.

## Getting loose

- **What works on the floor:** shooting the zombie or the zombie's arm off, V in the zombie's face (a bruise, never a hole: `bruise` in [wounds](wounds.md)), F on whatever the player can reach (or the glove over the floor, `reaches`), and the player's pockets.
- **Free** (`FREES`, `is_coming`, `gets_free`, `FREE_WITH`): when no zombie has the player's leg and no zombie is on the way to the leg for a moment, the player is up on one knee with some health, less each time.
- **Room to breathe** (`gives_room`): a zombie that stood over the player is thrown over, a tide is broken and no new zombie comes for a few seconds. Without that the player was dragged off again at once.
- **Off the crane's floor is the end** (`adrift`; the user, 2026-12-29: "theres no tower below me because the crane moved the floor", a "perma death"): from the start of that floor until the floor is back on the tower there's no wall, no window and no floor below. Before, the player slid down a wall of air into the floor below, climbed back up and met no enemies.
- **Never a routine** (`on_this`, `ENOUGH`): after twice on the same floor the zombies make the dragging short, so that the chain goes on with the fall.
- **The boot** (`loses_boot`, `PRINTS`): a zombie that the player gets off the leg keeps the boot, and the player leaves blood behind until a boss is dead (`pays_off`).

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
- **The cradle** (`catches_rope`, `sunk`, `CRADLE`): if the player's hand slips the friends don't split up. The player hangs in what's left of a window cleaner's cradle under the edge, and F up there hauls, faster with two. If nobody comes, the player is down until the next floor (`lies_there`).
- **Nobody left standing** (`takes_all`, `plunge`): the zombies take all players at once and run the players over the edge, next to each other along the same edge (`side_by_side`) and at the same moment (`SWEEPS`).
- **The friends see each other fall face to face** (`beside_you`), and `mate.gd` shows the friends level with the player, however late the friends' messages are.
- **Everybody comes to the same floor** (`pulled_in`): the floor below as the player who leads remembers the floor, and the first player through a window takes the others in.
- **A player who joins meanwhile** waits until the fall is over, and comes to the same dark floor (`goes_dark` in `arena.gd`).

## Sound

- `ankle_lock` and `body_drag` start together. Leave the first tenth of the scrape empty so the player hears the grip. Friends hear both at the body. `over_shoulder` lasts as long as the heave.
- `fall_wind` follows speed and builds for five seconds. `wall_glove` plays only while the player's glove brakes the fall. Stop both on entry, a miss or any interruption (`stop_wind`). `INTO` leaves a quarter second for the glass before the blow cuts even the player's heartbeat.
- `--fight=pair_kick,pair_wall,window` drops a zombie after the player on floor 3. The cry comes first, then the fists in the coat, then the face at the ear. V breaks the hold with a heel. Otherwise the wall takes the spine. The last cry needs a live zombie leaving the grip, and the wind must stop on entry.
